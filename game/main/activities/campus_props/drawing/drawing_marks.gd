## One instanced strip per performance. The hand and the visible end of
## the line share a beat clock, including each silent pen lift.
extends RefCounted

const Audio := preload("res://game/main/activities/campus_props/prop_audio.gd")
const SAMPLES := 64
const CHALK_TIP := .0054
const BRUSH_TIP := .002
const CHALK := Color("fff6ca")
const GOLD := Color("ffd655")
const ROSE := Color("e74471")

# 走 in stroke order. Each row is a start and an end in millimetres.
const RUN := [
	Vector4(-59, 57, 58, 62), Vector4(0, 95, -1, 19),
	Vector4(-82, 16, 82, 22), Vector4(-1, 18, -2, -59),
	Vector4(-1, -16, 59, -13), Vector4(-43, -6, -84, -82),
	Vector4(-54, -39, 87, -75),
]
const BOW := [
	Vector2(0, 1.6), Vector2(.8, 0), Vector2(0, 1.9), Vector2(.5, 0),
	Vector2(0, .8), Vector2(9, -3), Vector2(2, -12),
]

var board: bool
var letter: bool
var _frame: Transform3D
var _root: Node3D
var _pen: Node3D
var _marks: MultiMeshInstance3D


func start(player: CharacterBody3D, spot: Dictionary) -> void:
	board = spot.kind == "chalk"
	letter = spot.get("letter", false)
	var normal: Vector3 = spot.normal
	var right := Vector3.UP.cross(normal).normalized()
	_frame = Transform3D(Basis(right, normal.cross(right), normal), spot.point)
	_root = Node3D.new()
	_root.name = "Chalk" if board else "Brush"
	player.add_child(_root)
	_root.top_level = true
	_root.global_transform = _frame
	_pen = Node3D.new()
	_pen.visible = false
	_root.add_child(_pen)
	var length := tool_offset().length()
	if board:
		_piece(-.018, length, .007, CHALK_TIP, CHALK)
	else:
		_piece(-.087, length - .046, .005, .007, Color("714129"))
		_piece(length - .046, length - .025, .007, .008, Color("dbc27e"))
		_piece(length - .025, length, .008, BRUSH_TIP, ROSE)
	_ink()


func _piece(low: float, high: float, base: float, end: float, color: Color) -> void:
	var cylinder := CylinderMesh.new()
	cylinder.radial_segments = 8
	cylinder.rings = 0
	cylinder.top_radius = end
	cylinder.bottom_radius = base
	cylinder.height = high - low
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if board:
		# Keep a chalk-white edge against dark slate in unlit classrooms.
		material.emission_enabled = true
		material.emission = CHALK
		material.emission_energy_multiplier = .26
	cylinder.material = material
	var part := MeshInstance3D.new()
	part.mesh = cylinder
	part.position.y = (low + high) * .5
	_pen.add_child(part)


func tool_offset() -> Vector3:
	return Vector3(.014, .048, .087) if board else Vector3(.017, .121, .158)


static func phase(time: float) -> float:
	return fposmod(time * Audio.STROKES, 8.0)


func _star(i: int) -> Vector2:
	return Vector2.UP.rotated(i * TAU * .4) * -.088 + Vector2(0, .018)


func _stroke(i: int, u: float) -> Vector2:
	if letter:
		var line: Vector4 = RUN[i]
		var start := Vector2(line.x, line.y)
		var end := Vector2(line.z, line.w)
		return (start.lerp(end, u) + BOW[i] * sin(PI * u)) * .001
	if i == 5:
		if board:
			return Vector2(lerpf(-.105, .103, u), -.078 + .009 * sin(PI * u))
		return .016 * Vector2.from_angle(TAU * u)
	if board:
		return _star(i).lerp(_star(i + 1), u)
	# Five looping petals with a separate circular centre.
	return Vector2.from_angle((i + u) * TAU / 5.0) * (.019 + .069 * sin(PI * u) ** 2)


func _progress(t: float, i: int) -> float:
	var span := Audio.stroke_span(i, letter)
	var u := clampf(inverse_lerp(span.x, span.y, t), 0, 1)
	return smoothstep(0, 1, u) if board else u


func position_at(time: float) -> Vector3:
	var t := phase(time)
	var i := Audio.stroke_index(t, letter)
	var point := _stroke(i, _progress(t, i))
	var lift := 0.0
	var end := Audio.stroke_span(i, letter).y
	if letter and i == RUN.size() - 1 and t > end:
		# Finish the sweeping 捺 past the line, lower the hand and hold
		# the character in view before preparing the next first stroke.
		var release := smoothstep(end, end + .62, t)
		var reset := smoothstep(6.83, 8., t)
		point = (point + Vector2(.016, -.027) * release).lerp(_stroke(0, 0), reset)
		lift = .047 * release * (1. - reset)
	elif t > end:
		var next := (i + 1) % (RUN.size() if letter else 6)
		var start := Audio.stroke_span(next, letter).x if next else 8.
		var progress := smoothstep(end, start, t)
		point = point.lerp(_stroke(next, 0), progress)
		lift = (.020 if letter else .043) * sin(PI * progress)
	return _frame * Vector3(point.x, point.y, lift + .0035)


func _ink() -> void:
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	var dash := BoxMesh.new()
	dash.material = ink
	var lines := MultiMesh.new()
	lines.transform_format = MultiMesh.TRANSFORM_3D
	lines.use_colors = true
	lines.mesh = dash
	lines.instance_count = (RUN.size() if letter else 6) * SAMPLES
	lines.visible_instance_count = 0
	for i in lines.instance_count:
		var line := floori(float(i) / SAMPLES)
		var t := float(i % SAMPLES) / SAMPLES
		var a := _stroke(line, t)
		var b := _stroke(line, t + 1.0 / SAMPLES)
		var mid := (a + b) * .5
		var width := .007 if board else .014 + .005 * sin(PI * t) ** 2
		if board:
			# Chalk thickens under pressure and thins as the hand lifts.
			width *= .77 + .35 * sin(PI * t) + .042 * sin(2.19 * i)
		var size := Vector3(a.distance_to(b) + width * .65, width, .001)
		var frame := Basis(Vector3.BACK, (b - a).angle()).scaled_local(size)
		lines.set_instance_transform(i, Transform3D(frame, Vector3(mid.x, mid.y, .002)))
		var color := CHALK if board else ROSE
		if board:
			color = color.darkened(.035 * (1. + sin(1.41 * i)))
		lines.set_instance_color(i, GOLD if line == 5 and not letter else color)
	_marks = MultiMeshInstance3D.new()
	_marks.multimesh = lines
	_marks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(_marks)


func update(time: float, weight: float, hand: Vector3, direction: Vector3) -> void:
	var t := phase(time)
	var line := Audio.stroke_index(t, letter)
	var ink := line + _progress(t, line)
	_marks.multimesh.visible_instance_count = roundi(ink * SAMPLES)
	_marks.transparency = 1.0 - weight * (1.0 - smoothstep(6.86 if letter else 7.32, 8.0, t))
	_pen.visible = weight > .35
	if _pen.visible:
		# Include the flat tip radius when tilting away on exit. The
		# nearest rim point reaches L*cos(angle) + r*sin(angle) from
		# the palm toward the plane. Keep the full-stroke angle intact.
		var normal := _frame.basis.z
		var radius := CHALK_TIP if board else BRUSH_TIP
		var length := direction.length()
		var scale := smoothstep(.35, .85, weight)
		var reach := (normal.dot(hand - _frame.origin) - .0001) / maxf(scale, .0001)
		var diagonal := Vector2(length, radius).length()
		if reach < diagonal:
			var minimum := atan2(radius, length) + acos(clampf(reach / diagonal, 0, 1))
			if -normal.dot(direction) > length * cos(minimum):
				var tangent := direction.slide(normal).normalized()
				direction = (tangent * sin(minimum) - normal * cos(minimum)) * length
		var turn := Quaternion(Vector3.UP, direction.normalized())
		_pen.global_transform = Transform3D(Basis(turn).scaled(Vector3.ONE * scale), hand)


func reset() -> void:
	if is_instance_valid(_root):
		_root.queue_free()
	_root = null
	_pen = null
	_marks = null
