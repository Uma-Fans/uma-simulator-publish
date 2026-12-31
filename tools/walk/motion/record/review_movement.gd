# The review cuts between representative map approaches. Only this tool moves
# between locations. The normal controller receives the same keys as in play.
extends "res://tools/walk/walk_driver.gd"

const ActivityController := preload("res://game/main/activities/activity_controller.gd")
const Practice := preload("res://game/main/activities/practice.gd")
var camera: Camera3D
var action: ActivityController
var view: Vector3
var focus: Vector3
var anchor := Vector3.INF
var ticks := 0


func _run() -> void:
	var game := _start_game()
	action = player.activity
	var args := OS.get_cmdline_user_args()
	if player.roster.is_empty() or (not args.is_empty() and not player.roster.has(args[0])):
		printerr("Choose a local character from ", player.roster)
		quit(1)
		return
	if not args.is_empty():
		player.select_character(player.roster.find(args[0]))
	camera = Camera3D.new()
	game.add_child(camera)
	camera.fov = 43
	# Approach in the normal camera with real movement input.
	await _ticks(18)
	player.orbit.rotation.y = -PI * .5
	player.orbit.rotation.x = -.31
	_key(KEY_W, true)
	_key(KEY_SHIFT, true)
	for n in 90:
		await physics_frame
		if action.target.get("kind") == "sit":
			break
	_key(KEY_SHIFT, false)
	_key(KEY_W, false)
	_check(action.target.get("kind") == "sit", "running approach")
	await _ticks(51)
	await _use("sit", 196)
	camera.make_current()

	await _cut("Door", Vector3(7.97, .119, -120.86), Vector3.FORWARD, Vector3(-1.42, 1.57, 1.21), .98)
	for i in 2:
		_check(action.target.get("kind") == "door", "door prompt")
		_tap(KEY_E)
		await _ticks(15)
		_check(player.gait.gesture.kind == player.gait.gesture.Kind.DOOR, "handle gesture")
		await _ticks(43)

	await _cut("Classroom", Vector3(-16.914, .099, -123.44), Vector3.RIGHT,
			Vector3(.40, 1.39, -2.65), .86, Vector3(-16.37, .099, -123.50))
	await _use("sit", 57)
	await _cut("Desk", Vector3(-15.803, .099, -127.647), Vector3.FORWARD,
			Vector3(-1.78, 1.75, .44), 1.05, Vector3(-15.79, .099, -127.83))
	await _use("read", 77)
	await _cut("Library", Vector3(-32.014, .099, -127.056), Vector3.RIGHT,
			Vector3(-.40, 1.52, 1.62), 1.04, Vector3(-31.63, .099, -127.056))
	await _use("read", 266)
	await _cut("Lunch", Vector3(-53.687, .10, -51.645), Vector3.FORWARD,
			Vector3(2.21, 1.58, -.32), .87, Vector3(-53.73, .10, -52.32))
	await _use("eat", 550)
	await _cut("Rest", Vector3(-56.89, .45, 55.454), Vector3.RIGHT,
			Vector3(-2.50, 2.05, .37), .81, Vector3(-56.08, .45, 55.454))
	await _use("rest", 62)

	await _cut("Pool", Vector3(144, 1.75, -44.0), Vector3.FORWARD, Vector3(-2.88, 2.37, -1.24), 1.15)
	_tap(KEY_E)
	for i in 158:
		await physics_frame
		if action.pool.swimming():
			break
	_check(action.pool.swimming(), "streamline to tread")
	_key(KEY_W, true)
	await _ticks(189)
	_key(KEY_W, false)
	await _ticks(47)
	_check(action.mode == ActivityController.Mode.SWIM and player.position.z < -51, "swimming")
	_key(KEY_D, true)
	await _ticks(227)
	_key(KEY_D, false)
	_tap(KEY_E)
	await _ticks(102)
	_check(action.mode == ActivityController.Mode.GROUND and player.is_on_floor(), "leave pool")

	await _cut("Cycling", Vector3(49.0085, .09, -38.89), Vector3.BACK, Vector3(-2.6, 1.43, -1.83), .88)
	_tap(KEY_E)
	await _ticks(50)
	_key(KEY_W, true)
	await _ticks(72)
	_key(KEY_W, false)
	await _ticks(12)
	_check(action.riding.mounted() and player.position.z < -40.0, "cycling")
	_tap(KEY_E)
	await _ticks(91)
	_check(action.mode == ActivityController.Mode.GROUND, "park")

	await _cut("Football", Vector3(-148.42, .05, -57.2), Vector3.BACK, Vector3(-3.48, 1.27, .11), .74)
	focus.z = .66
	_tap(KEY_E)
	await _ticks(38)
	_check(action.kicking.ball and action.kicking.ball.linear_velocity.z > 8, "shot")
	await _ticks(52)

	await _cut("Wall", Vector3(24.5, .045, .7205), Vector3.FORWARD, Vector3(-3.26, 1.44, 1.56), .9)
	_tap(KEY_E)
	await _ticks(28)
	_key(KEY_W, true)
	for i in 220:
		await physics_frame
		if action.mode == ActivityController.Mode.GROUND:
			break
	_key(KEY_W, false)
	await _ticks(38)
	_check(player.position.y > 2.2, "mantle")

	await _cut("School stairs", Vector3(-1.4, .10, -120), Vector3.FORWARD, Vector3(1.51, 1.57, 2.34), .87)
	_key(KEY_W, true)
	await _ticks(185)
	_key(KEY_W, false)
	await _ticks(23)
	_check(player.position.y > 2.25, "stairs")
	await _cut("100 m", Practice.START, Vector3.RIGHT, Vector3(.67, 1.28, -3.38), .85)
	_tap(KEY_E)
	await _ticks(12)
	_key(KEY_W, true)
	_accelerate(true)
	for i in 480:
		await physics_frame
		if player.practice.trial == Practice.Trial.FINISHED:
			break
	_check(player.practice.trial == Practice.Trial.FINISHED, "finish")
	_accelerate(false)
	await _ticks(18)
	_key(KEY_W, false)
	await _ticks(86)
	_tap(KEY_SPACE)
	await _ticks(67)
	_check(player.is_on_floor(), "jump and land")
	print("Motion review for ", player.model.name, ", ", checks - failed, "/", checks, " passed")
	quit(1 if failed else 0)


func _cut(label: String, place: Vector3, direction: Vector3, offset: Vector3, height: float, fixed := Vector3.INF) -> void:
	print("%.2f s  " % (ticks / 60.0), label)
	anchor = fixed
	view = offset
	focus = Vector3.UP * height
	_tap(KEY_R)
	player.position = place
	player.facing.rotation.y = atan2(direction.x, direction.z)
	player.orbit.rotation.y = player.facing.rotation.y + PI
	player.reset_physics_interpolation()
	await _ticks(48)


func _use(kind: String, hold: int) -> void:
	_check(action.target.get("kind") == kind, "prompt " + kind)
	_tap(KEY_E)
	await _ticks(2)
	var frames := ceili(60 * action.furniture.duration)
	await _ticks(frames + hold)
	_check(action.furniture.active and action.furniture.weight >= 1, "engage " + kind)
	if kind == "eat":
		_check(action.furniture.finished, "full meal")
	_tap(KEY_E)
	await _ticks(frames + 12)
	_check(not action.furniture.active and player.is_on_floor(), "return after " + kind)


func _physics_process(_delta: float) -> bool:
	ticks += 1
	return false


func _process(_delta: float) -> bool:
	if camera and camera.current:
		var point: Vector3 = player.global_position if anchor == Vector3.INF else anchor
		camera.global_position = point + view
		camera.look_at(point + focus)
	return false
