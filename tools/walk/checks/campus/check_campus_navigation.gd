## --fixed-fps 60. Add -- --walk for continuous travel from spawn to every
## campus destination. An offscreen run also records the map and field HUDs.
## Use -- --tier 1 or -- --tier 2 to check the reduced maps in the regional pack.
extends "res://tools/backend/career/field_driver.gd"

const Book := preload("res://game/main/career/book.gd")
const Map := preload("res://game/main/ui/navigation/campus_map.gd")
const Links := preload("res://game/main/ui/navigation/walk_links.gd")
const Radar := preload("res://game/main/ui/navigation/campus_radar.gd")
const Journey := Radar.Journey
const Paths := Journey.Paths
const OUTPUT := "res://backend/target/navigation/"
const FIXTURES := "res://backend/target/field-drills.json"

var book: Book
var guide: Book.Guide
var radar: Radar
var _visual := DisplayServer.get_name() != "headless"
var _folder: String


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var tier := args.find("--tier")
	if tier >= 0:
		if tier + 1 >= args.size() or args[tier + 1] not in ["0", "1", "2"]:
			printerr("Use --tier 0, 1 or 2")
			quit(1)
			return
		Radar.Settings.memory_tier = int(args[tier + 1])
	var game := _start_game()
	book = game.get_node("Career")
	book.settings_file = "user://navigation-%s.cfg" % OS.get_process_id()
	book.season.save_root = book.settings_file + "-unused"
	guide = book.guide
	radar = guide.get_node("Minimap")
	await _ticks(12)
	_chart()
	_network()
	_training_entries()
	await _switches()
	if _visual:
		_folder = OUTPUT + "%dx%d/" % [root.size.x, root.size.y]
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_folder))
		await _photos()
	if FileAccess.file_exists(FIXTURES):
		await _workout(game)
	else:
		print("No staged drill fixtures. Skipping the optional live workout.")
	if "--walk" in OS.get_cmdline_user_args():
		await _run_routes()
	print("Campus navigation: %d/%d passed (%d local models)." % [checks - failed, checks, player.roster.size()])
	quit(int(failed > 0))


func _chart() -> void:
	var tier := Radar.Settings.memory_tier
	var side := 4096 >> tier
	_check(radar.chart != null and radar.chart.get_size() == Vector2(side, side)
			and radar.chart.resource_path == Radar.CHARTS[tier], "Minimap matches the active memory tier")
	for i in Radar.CHARTS.size():
		_check(ResourceLoader.has_cached(Radar.CHARTS[i]) == (i == tier), "Only load the selected minimap")
	for path: String in [Radar.CHARTS[0], Links.FILE]:
		var uid := ResourceLoader.get_resource_uid(path)
		_check(uid != ResourceUID.INVALID_ID and ResourceUID.get_id_path(uid) == path, "Imported UID " + path)
	if _visual and root.size.x in [1024, 1280]:
		var diameter := 2 * (Radar.RADIUS + 8) * radar.scale.x * root.size.x / root.get_visible_rect().size.x
		_check(diameter >= 140 and diameter <= 161, "Map diameter %.2f px" % diameter)
	_check(Map.world_to_uv(Map.CENTER) == Vector2(.5, .5), "Campus centre")
	var north := Map.world_to_uv(Map.CENTER + Vector2.UP * 54)
	_check(north.x == .5 and north.y < .5, "North points toward -Z")
	var extent := Vector2(254, 304)
	var samples := [Map.CENTER - extent, Map.CENTER + extent]
	for p: Vector3 in guide.PLACES.values():
		samples.append(Vector2(p.x, p.z))
	for point: Vector2 in samples:
		var uv := Map.world_to_uv(point)
		_check(Map.uv_to_world(uv).distance_to(point) < .0001, "Round trip at " + str(point))
		_check(Rect2(0, 0, 1, 1).grow(-Map.RADIUS / Map.SPAN).has_point(uv), "Full disc at " + str(point))
	if not radar.chart:
		return
	var image := radar.chart.get_image()
	_check(image.has_mipmaps(), "Mipmaps available for the HUD")
	for point: Vector2 in [Vector2(0, -84.5), Vector2(145, -57), Vector2(49, -25)]:
		var water := image.get_pixelv(Vector2i(Map.world_to_uv(point) * image.get_width()))
		_check(water.b > water.r + .20, "Water at " + str(point))
	var straight := image.get_pixelv(Vector2i(Map.world_to_uv(Vector2(-35, -246)) * image.get_width()))
	_check(straight.r > straight.g + .15, "Timed straight derived from the actual start")
	var chalk := image.get_pixelv(Vector2i(Map.world_to_uv(Vector2(-127.5, -47)) * image.get_width()))
	# The narrow white line averages with more turf at 1024 px.
	var minimum := .8 if tier == Radar.Settings.MemoryTier.EXPERIMENTAL else .9
	_check(chalk.r > minimum and chalk.b > minimum, "Subpixel halfway line on the football pitch")


func _network() -> void:
	var surface := Journey.Surface.new()
	surface.bind(player)
	var net := Paths.new()
	var links := load(Links.FILE) as Links
	_check(links.road_hash == hash(net.edges) and links.directions.size() == Links.AREA + links.upper.size(),
			"Off-road field matches the current graph")
	_check(Array(net.get_point_ids()).all(func(id: int) -> bool:
		return not net.between(Paths.HOME, net.get_point_position(id)).is_empty()), "No isolated vertices")
	var levels := {}
	for id in net.get_point_ids():
		var p := net.get_point_position(id)
		var path := net.between(Paths.HOME, p)
		var level := player.position.y
		for i in range(1, path.size()):
			level = surface.traverse(path[i - 1], level, path[i])
			if not is_finite(level):
				break
		levels[p] = level
	for edge in net.edges:
		var good := true
		for i in 2:
			var a := edge[i]
			var b := edge[1 - i]
			if not is_finite(levels[a]) or absf(surface.traverse(a, levels[a], b) - levels[b]) > .10:
				good = false
		_check(good, "Bidirectional capsule clearance %s" % [edge])
	var trip := Journey.new()
	trip.bind(player)
	for name: String in guide.PLACES:
		var place: Vector3 = guide.PLACES[name]
		_verify_trip(trip, surface, player.position, place, name)
	for kind: String in Paths.PATHS:
		var end: Vector2 = Paths.PATHS[kind][-1]
		_verify_trip(trip, surface, player.position, Vector3(end.x, levels[end], end.y), kind)
	for at: Vector3 in [Vector3(105, .05, -55), Vector3(-114, .06, 51), Vector3(121, .06, -351),
			Vector3(190, .07, -140), Vector3(130, .07, 51), Vector3(-1.4, 4.65, -119),
			Vector3(-5, 9.2, -119), Vector3(7, 3.2, -205.17), Vector3(-10.127, 2.2, 43.383)]:
		_verify_trip(trip, surface, at, guide.PLACES["Reading room"], str(at))
	var room: Vector3 = guide.PLACES["Reading room"]
	trip.follow(room, Vector2(room.x, room.z))
	_check(trip.remaining < .1, "Reached the ground-floor shelf")
	trip.follow(room + Vector3.UP * 4.55, Vector2(room.x, room.z))
	_check(is_finite(trip.remaining) and trip.remaining > 9, "Walk down to the reading room on the floor below")
	print("Connected ", net.get_point_count(), " vertices, ", net.edges.size(), " bidirectional edges.")


func _verify_trip(trip: Journey, surface: Journey.Surface, origin: Vector3, place: Vector3, label: String) -> void:
	trip.clear()
	var next := trip.follow(origin, Vector2(place.x, place.z))
	_check(next.is_finite() and trip.points.size() > 1, label + " found a route")
	if trip.points.is_empty():
		return
	_check(trip.points[0].distance_to(origin) < .20 and trip.points[-1].distance_to(place) < .20,
			label + " real start and finish")
	var close := 0
	var continuous := true
	for i in trip.points.size():
		var point := trip.points[i]
		var floor_y := surface.height(Vector2(point.x, point.z), point.y - Journey.LIFT)
		var gap := point.y - floor_y
		if absf(gap - Journey.LIFT) < .014:
			close += 1
		# The ribbon steps up at the lip of each real tread.
		if not is_finite(gap) or gap < -.01 or gap > Journey.LIFT + Journey.Surface.RISE + .02:
			continuous = false
		if i and (trip.points[i - 1].distance_to(point) > .44 or trip.metres[i] <= trip.metres[i - 1]):
			continuous = false
	_check(continuous and close >= trip.points.size() * .95, label + " ribbon on actual ground")


func _training_entries() -> void:
	var study := Exercise.Approach.new()
	study.journey.bind(player)
	for y in [4.65, 9.2]:
		var aim := study.next(Vector3(-32, y, -119), "Study")
		_check(aim.is_finite() and study.journey.remaining > 60, "Guide downstairs from height %s" % y)
	_check(not study.next(Vector3(-32, .10, -119), "Study").is_finite() and study.journey.points.is_empty(),
			"Only hand over to the books on the library floor")
	var sprint := Exercise.Approach.new()
	sprint.journey.bind(player)
	_check(not sprint.next(Practice.START, "Sprint").is_finite(), "Use the marker at the start line")
	_check(sprint.next(Vector3(110, .06, -245), "Sprint").is_finite(), "Rejoin from beyond the finish rail")
	_check(sprint.next(Vector3(50, .06, -245), "Sprint").is_finite() and sprint.journey.remaining > 100,
			"Keep the trail from the finish all the way to the start")
	for side in [-1, 1]:
		for i in range(1, Practice.LANE.marks.size() - 1):
			var mark: Dictionary = Practice.LANE.marks[i]
			var run_up := Vector3(mark.x - 6, .077, mark.z + side * Practice.LANE.offsets[i])
			var aim := sprint.next(player.position, "Sprint", run_up)
			_check(aim.is_finite() and sprint.journey.points[-1].distance_to(run_up) < .15,
					"Guide to split %d on side %d" % [i, side])


func _switches() -> void:
	var scene_guide := radar.ground
	_check(not scene_guide.visible and guide.destination == -1, "No navigation on entry")
	_tap(KEY_G)
	await _ticks(3)
	_check(guide.destination == 0 and scene_guide.visible and scene_guide.ribbon.visible, "G starts a trail")
	_check(scene_guide.find_children("*", "CollisionObject3D", true, false).is_empty(), "No camera blockers")
	for part: MeshInstance3D in scene_guide.get_children():
		_check(part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Shadow-free " + part.name)
	var mesh := scene_guide.ribbon.mesh
	_tap(KEY_G)
	await _ticks(3)
	_check(guide.destination == 1 and mesh != scene_guide.ribbon.mesh and
			scene_guide.ring.position.distance_to(guide.PLACES["Reading room"]) < .2, "G replaces the route")
	var trip := guide.journey
	var length := trip.remaining
	var revision := trip.revision
	var strip := scene_guide.ribbon.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = strip[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = strip[Mesh.ARRAY_TEX_UV]
	var paired := vertices.size() == trip.points.size() * 2
	for i in trip.points.size():
		if not paired or vertices[i * 2].lerp(vertices[i * 2 + 1], .5).distance_to(trip.points[i]) > .002 \
				or absf(uv[i * 2].y - trip.metres[i]) > .002:
			paired = false
			break
	_check(paired, "The minimap and ribbon share every centre point and travelled metre")
	player.position = trip.points[11]
	await _ticks(3)
	_check(trip.remaining < length - 1.5 and trip.revision == revision, "Clip without rebuilding")
	player.position = Vector3(6.22, .08, -86)
	await _ticks(3)
	_check(trip.revision > revision and not trip.points.is_empty() and trip.points[0].x > 5.9, "Rejoin east of the fountain")
	_check(Array(trip.points).all(func(p: Vector3) -> bool:
		return Vector2(p.x, p.z).distance_to(Vector2(0, -87)) > 4.6), "No cut across the basin")
	for pair in [[KEY_H, KEY_H], [KEY_F1, KEY_ESCAPE], [KEY_O, KEY_ESCAPE], [KEY_B, KEY_ESCAPE]]:
		_tap(pair[0])
		await _ticks(3)
		_check(not scene_guide.visible, "Hide in " + OS.get_keycode_string(pair[0]))
		_tap(pair[1])
		await _ticks(3)
		_check(scene_guide.visible and guide.destination == 1, "Restore the same route")
	_tap(KEY_V)
	await _ticks(2)
	_check(not scene_guide.visible and trip.points.is_empty(), "V clears both layers")
	_tap(KEY_V)
	await _ticks(2)
	_check(scene_guide.visible and guide.destination == 1, "V recalls the route")
	player.position = guide.PLACES["Reading room"] + Vector3.RIGHT * .32
	await _ticks(4)
	_check(scene_guide.visible and scene_guide.ring.visible and not scene_guide.ribbon.visible, "Arrival leaves a ring")
	_tap(KEY_V)
	_tap(KEY_R)
	await _ticks(8)


func _photos() -> void:
	await _photo("campus", -1, Vector3(-2.1, .06, -68.5), 0, -.16)
	await _photo("courtyard-reading", 1, Vector3(-2.1, .06, -68.5), .025, -.27)
	await _photo("courtyard-cycling", 0, Vector3(-2.1, .06, -68.5), -2.08, -.25)
	await _photo("courtyard-straight", 8, Vector3(-2.1, .06, -68.5), .065, -.19)
	await _photo("arcade", 0, Vector3(6, .07, -62.15), -1.59, -.36)
	await _photo("main-entrance", 1, Vector3(0, .10, -101), -.14, -.26)
	await _photo("school-stairs", 1, Vector3(-1.4, 4.65, -118.5), -.47, -.44)
	await _photo("pool-stairs", 4, Vector3(144, .06, -26), .14, -.28)
	await _photo("straight", 8, Vector3(-69, .06, -242), -1.63, -.25)
	await _photo("practice-field", 6, Vector3(-148.42, .06, -38), .18, -.27)
	await _photo("dorm", 3, Vector3(-35, .08, 44), 1.38, -.25)
	await _photo("east-shelter", 0, Vector3(43, .07, -48), -2.50, -.29)
	await _photo("arrival", 8, Vector3(-51.4, .06, -245.25), -1.35, -.40)
	guide.get_node("../../Clock").set_time(20 * 60.0)
	await _photo("evening", 1, Vector3(-2.1, .06, -68.5), .035, -.25)
	guide.get_node("../../Clock").set_time(14 * 60.0)
	guide.destination = -1


func _photo(label: String, destination: int, position: Vector3, yaw: float, pitch: float) -> void:
	player.reset_position()
	player.position = position
	player.velocity = Vector3.ZERO
	player.facing.rotation.y = yaw + PI
	player.orbit.rotation = Vector3(pitch, yaw, 0)
	player.reset_physics_interpolation()
	guide.destination = destination
	await _save(label)
	_check(radar.ground.visible == (destination >= 0), "Guide state at " + label)


func _save(label: String) -> void:
	if not _visual:
		return
	while book.portraits.is_processing():
		await process_frame
	await _ticks(23)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.get_size() == root.size and image.save_png(_folder + label + ".png") == OK, "Saved " + label)


func _workout(game: Node) -> void:
	player.reset_position()
	player.orbit.rotation = Vector3(-.29, .02, 0)
	player.facing.rotation.y = PI
	await _ticks(6)
	var sessions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURES))
	guide.get_parent().hide()
	book.state = Book.State.WORKOUT
	var workout := Workout.new()
	game.add_child(workout)
	book.field = workout
	workout.prepare(player, sessions.Sprint, [])
	await _ticks(5)
	var overlay := workout.hud.radar
	_check(overlay.visible and overlay.ground.visible and not radar.ground.visible, "Workout owns the trail")
	await _save("field-guide")
	_tap(KEY_G)
	await _ticks(3)
	_check(not overlay.ground.visible and not workout.exercise.guiding, "Direct mode never projects through buildings")
	await _save("field-direct")
	_tap(KEY_G)
	await _ticks(3)
	_check(overlay.ground.visible and workout.exercise.guiding, "Restore field route")
	_tap(KEY_T)
	await _ticks(7)
	_check(not overlay.ground.visible and not workout.exercise.guiding, "Clear trail at venue")
	await _save("field-venue")
	workout.release()
	book.field = null
	book.state = Book.State.CAMPUS
	guide.get_parent().show()
	await _ticks(3)
	_check(not is_instance_valid(overlay), "Release all workout navigation")
	_tap(KEY_R)
	await _ticks(7)


func _run_routes() -> void:
	for i in guide.PLACES.size():
		_tap(KEY_R)
		await _ticks(6)
		guide.destination = i
		await _ticks(3)
		var goal: Vector3 = guide.PLACES.values()[i]
		_key(KEY_W, true)
		_key(KEY_SHIFT, true)
		var stuck := 0
		for tick in 5700:
			var gap := (goal - player.position).slide(Vector3.UP).length()
			if gap < .3:
				break
			if gap < 1.7:
				_key(KEY_SHIFT, false)
			var before := player.position
			var aim := guide.journey.follow(before, Vector2(goal.x, goal.z))
			if not aim.is_finite():
				break
			_look(aim - before)
			var door: Dictionary = player.activity.target
			if door.get("kind") == "door" and not door.node.want_open:
				_tap(KEY_E)
			await physics_frame
			stuck = stuck + 1 if before.distance_to(player.position) < .012 else 0
			if stuck > 90:
				break
		_key(KEY_W, false)
		_key(KEY_SHIFT, false)
		var distance := (goal - player.position).slide(Vector3.UP).length()
		print("Walked to ", guide.PLACES.keys()[i], " (", snappedf(distance, .01), " m)")
		_check(distance < .50, "Reached %s on foot at %s" % [guide.PLACES.keys()[i], player.position])
		guide.destination = -1
		await _ticks(10)
