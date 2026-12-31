## North is world -Z. Project the campus, tape, landmarks and people in metres
## through one player-centred circular viewport.
extends Control

const I18n := preload("res://game/main/i18n/i18n.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const Player := preload("res://game/main/player/player.gd")
const Map := preload("res://game/main/ui/navigation/campus_map.gd")
const Journey := preload("res://game/main/ui/navigation/campus_journey.gd")
const GroundGuide := preload("res://game/main/ui/navigation/ground_guide.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const CHARTS := ["res://art/ui/campus-minimap.png", "res://art/regions/minimap-low.res", "res://art/regions/minimap-tiny.res"]
const RANGE := Map.RADIUS
const RADIUS := 72.0
const SCALE := RADIUS / RANGE
const CENTRE := Vector2(83, 83)
const NORTH := CENTRE + Vector2.UP * (RADIUS + 5)
const PLACES := Journey.Paths.PLACES

var player: Player
var chart: Texture2D
var journey: Journey
var ground := GroundGuide.new()
var classmates := PackedVector3Array()
var tracking := false
var goal := Vector3.ZERO
var extent: float:
	get:
		return roundf(position.x + size.x * scale.x)
var _pulse := 0.0
var _last_yaw := INF
var _last_heading := INF
var _last_position := Vector3.INF
var _rim := PackedVector2Array()
var _uv_offsets := PackedVector2Array()
var _facilities: Dictionary


func _ready() -> void:
	name = "Minimap"
	# The launcher mounts the regional resources before the HUD enters the
	# scene tree. A static preload would upload the full map at every tier.
	var chart_path: String = CHARTS[Settings.memory_tier]
	if ResourceLoader.exists(chart_path):
		chart = load(chart_path) as Texture2D
	if not chart:
		push_warning("Missing minimap %s. Showing navigation markers only." % chart_path)
	I18n.events.language_changed.connect(queue_redraw)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	position = Vector2(12, 12)
	size = CENTRE * 2
	for i in 128:
		var ray := Vector2.UP.rotated(TAU * i / 128)
		_rim.append(CENTRE + ray * RADIUS)
		_uv_offsets.append(ray * RANGE / Map.SPAN)
	_facilities = {
		PLACES["Cycle shelter"]: Icons.SPORTS.Cycling,
		PLACES["Reading room"]: Icons.SPORTS.Study,
		PLACES["Dining lodge"]: Icons.mark("dining"),
		PLACES["West 1 dorm"]: Icons.HOME,
		PLACES["Swimming pool"]: Icons.SPORTS.Swimming,
		PLACES["Gym cycles"]: Icons.mark("weight"),
		PLACES["Practice field"]: Icons.SPORTS.Football,
		PLACES["Gate wall"]: Icons.mark("climb"),
		PLACES["100 m start"]: Icons.mark("flag"),
		PLACES["Courtyard bench"]: Icons.mark("chair"),
		Vector3(0, .1, -113): Icons.CREST,
	}
	add_child(ground)
	visibility_changed.connect(_sync_ground)
	get_viewport().size_changed.connect(_resize_map)
	_resize_map()


func _resize_map() -> void:
	# The 1280-wide canvas shrinks to 80% at 1024 x 768. Keep the artwork
	# legible there and let the adjoining badges follow its actual bounds.
	var density := get_viewport_rect().size.x / maxf(1, get_window().size.x)
	scale = Vector2.ONE * clampf(density, 1.0, 1.20)
	get_parent().queue_redraw()


func _sync_ground() -> void:
	if tracking and is_visible_in_tree() and journey:
		ground.display(journey)
	else:
		ground.hide()


func _physics_process(_delta: float) -> void:
	if tracking or ground.visible:
		_sync_ground()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if tracking or _last_yaw != player.orbit.rotation.y or _last_position != player.global_position \
			or _last_heading != player.facing.rotation.y:
		_pulse = fmod(_pulse + delta * 4.2, TAU)
		_last_yaw = player.orbit.rotation.y
		_last_heading = player.facing.rotation.y
		_last_position = player.global_position
		queue_redraw()


func _draw() -> void:
	draw_circle(CENTRE + Vector2.DOWN * 3, RADIUS + 8, Color("73471b61"), true, -1, true)
	draw_circle(CENTRE, RADIUS + 8, Style.WHITE, true, -1, true)
	draw_circle(CENTRE, RADIUS + 5, Style.TURF, true, -1, true)
	draw_circle(CENTRE, RADIUS + 2, Style.WHITE, true, -1, true)
	var at := player.global_position
	var uv := Map.world_to_uv(Vector2(at.x, at.z))
	var crop := PackedVector2Array()
	for offset in _uv_offsets:
		crop.append(uv + offset)
	if chart:
		draw_polygon(_rim, PackedColorArray([Color.WHITE]), crop, chart)
	_fan()
	if tracking and journey:
		_route()
	_landmarks()
	for point in classmates:
		var offset := _offset(point)
		if offset.length() > RADIUS:
			continue
		draw_circle(CENTRE + offset, 3.0, Style.WHITE, true, -1, true)
		draw_circle(CENTRE + offset, 1.95, Color("ec3680"), true, -1, true)
	draw_arc(CENTRE, RADIUS, 0, TAU, 128, Color("5599578a"), 1.5, true)
	var north := NORTH
	if tracking and north.distance_to(CENTRE + _offset(goal).limit_length(RADIUS)) < 24:
		# Keep the target on its true bearing. Move only the label beside
		# the fixed north tick while a marker occupies the top of the rim.
		north.x += 25 if goal.x <= player.global_position.x else -25
		north.y += 2
		draw_line(NORTH, north, Style.WHITE, 3.0, true)
	draw_circle(north, 10.5, Style.WHITE, true, -1, true)
	Style.outlined(self, Vector2(north.x - CENTRE.x, north.y + 5), I18n.t("campus.north"),
			14, Style.WHITE, Style.BROWN, size.x, 3)
	if tracking:
		_destination()
	_arrow(CENTRE, Vector2.DOWN.rotated(-player.facing.rotation.y), 8.2, Color("158df6"))


func _fan() -> void:
	var camera := player.orbit.get_node("Camera") as Camera3D
	var half := atan(tan(deg_to_rad(camera.fov) * .5) * get_viewport_rect().size.aspect())
	var forward := Vector2.UP.rotated(-player.orbit.rotation.y)
	var fan := PackedVector2Array([CENTRE])
	var shades := PackedColorArray([Color("47bcfc70")])
	for i in 31:
		fan.append(CENTRE + forward.rotated(half * (i / 15.0 - 1)) * RADIUS)
		shades.append(Color("d8f9ff17"))
	draw_polygon(fan, shades)
	var edges := PackedVector2Array([fan[1], CENTRE, fan[-1]])
	draw_polyline(edges, Color("3489be75"), 2.0, true)
	draw_polyline(edges, Color("ffffffcc"), 1.0, true)


func _route() -> void:
	var line := PackedVector2Array()
	# Clip each visible run at the rim. A curved route can leave the map and
	# come back, so never connect the two intersections by a chord.
	for i in range(journey.cursor, journey.points.size()):
		var offset := _offset(journey.points[i])
		if offset.length_squared() > (RADIUS - 1.0) * (RADIUS - 1.0):
			if not line.is_empty():
				_trace(line)
				line.clear()
			continue
		var coord := CENTRE + offset
		if line.is_empty() or coord.distance_squared_to(line[-1]) > 1.0 or i == journey.points.size() - 1:
			line.append(coord)
	_trace(line)


func _trace(line: PackedVector2Array) -> void:
	if line.size() < 2:
		return
	draw_polyline(line, Color("39734188"), 6.1, true)
	draw_polyline(line, Color("fffdf1"), 4.3, true)
	draw_polyline(line, Color("f58308"), 2.9, true)
	draw_polyline(line, Color("ffdd4e"), 1.1, true)


func _landmarks() -> void:
	for point: Vector3 in _facilities:
		var offset := _offset(point)
		if offset.length() < 15 or offset.length() > RADIUS - 8 or (CENTRE + offset).distance_to(NORTH) < 20:
			continue
		if tracking and offset.distance_to(_offset(goal)) < 15:
			continue
		var pos := CENTRE + offset
		draw_circle(pos + Vector2.DOWN, 8.7, Color("77563b69"), true, -1, true)
		draw_circle(pos, 8, Color("fffffff5"), true, -1, true)
		draw_texture_rect(_facilities[point], Rect2(pos - Vector2.ONE * 7, Vector2.ONE * 14), false)


func _destination() -> void:
	var offset := _offset(goal)
	var direction := offset.normalized()
	var inside := offset.length() <= RADIUS
	if not inside:
		offset = direction * (RADIUS + 2)
	var at := CENTRE + offset
	var pulse := .5 + .5 * sin(_pulse)
	if inside and journey and journey.remaining < Journey.NEARBY:
		# Leave the heading readable when both positions coincide.
		var radius := 13.0 + 3.0 * pulse
		draw_circle(at, radius, Color("ffdf4d65"), true, -1, true)
		draw_arc(at, radius, 0, TAU, 48, Style.WHITE, 3.5, true)
		draw_arc(at, radius, 0, TAU, 48, Color("ef9711"), 1.8, true)
		return
	draw_circle(at, 9 + 4 * pulse, Color("ffdf4d78"), true, -1, true)
	draw_arc(at, 8 + 4 * pulse, 0, TAU, 48, Color("fffdf3bf"), 1.3, true)
	if not inside:
		_arrow(at, direction, 7.8, Color("f5810c"))
	else:
		draw_circle(at, 6, Style.WHITE, true, -1, true)
		draw_circle(at, 4.5, Color("f68a0c"), true, -1, true)
		draw_circle(at, 1.7, Style.WHITE, true, -1, true)


func _offset(point: Vector3) -> Vector2:
	var offset := point - player.global_position
	return Vector2(offset.x, offset.z) * SCALE


func _arrow(at: Vector2, dir: Vector2, radius: float, tint: Color) -> void:
	var wing := dir.orthogonal() * radius * .78
	var tail := at - dir * radius * .8
	var tip := at + dir * radius
	var shape := PackedVector2Array([tip, tail + wing, at - dir * radius * .44, tail - wing, tip])
	draw_polyline(shape, Color("543a297a"), 5.7, true)
	draw_polyline(shape, Style.WHITE, 4, true)
	draw_colored_polygon(shape.slice(0, 4), tint)
	draw_polyline(shape, tint.darkened(.2), 1, true)
