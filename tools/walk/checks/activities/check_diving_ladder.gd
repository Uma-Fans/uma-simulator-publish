# Exercise the actual diving tower, normal input, player capsule and both types of rig.
extends "res://tools/walk/walk_driver.gd"

const Controller := preload("res://game/main/activities/activity_controller.gd")
const Mode := Controller.Mode
const BASE := Vector3(132.75, 1.72, -54.30)
const DECK := Vector3(133.072, 1.661, BASE.z)
const MIDDLE := Vector3(133.072, 4.8825, -55.54)
const TOP := Vector3(133.96, 8.0145, BASE.z)
const DT := 1.0 / 60.0

var activity: Controller
var max_grip_error := .0


func _run() -> void:
	_start_game()
	await _ticks(5)
	activity = player.activity
	_collision()
	await _inputs()
	player.set_physics_process(false)
	player.set_process(false)
	var count: int = player.roster.size()
	if "--all-rigs" not in OS.get_cmdline_user_args():
		count = mini(1, count)
	for i in count:
		if i != player.selected:
			player.select_character(i)
			await _ticks(1)
		_round_trip()
	player.practice_model(0, "")
	await _ticks(2)
	_round_trip()
	print("Diving ladder: %d/%d passed, %d roster rigs + mannequin, peak palm error %.2f mm" % [
			checks - failed, checks, count, max_grip_error * 1000])
	quit(1 if failed else 0)


func _collision() -> void:
	var space := player.get_world_3d().direct_space_state
	for k in 22:
		var height := (1.961 if k < 11 else 5.093) + (k % 11) * .279
		var start := Vector3(132.95, height, BASE.z)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + Vector3.RIGHT * .55))
		_check(hit.get("collider") == activity.ladder.tower.body and absf(hit.position.x - 133.371) < .004,
				"rung %d blocks movement at the visible bar" % k)
	for side in [-1., 1.]:
		for height in [3., 7.]:
			var start := Vector3(132.95, height, BASE.z + side * .36)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start + Vector3.RIGHT * .55))
			_check(hit.get("collider") == activity.ladder.tower.body, "upright at %s" % start)


func _place() -> void:
	player.reset_position()
	player.global_position = BASE
	player.facing.rotation.y = PI / 2.
	player.orbit.rotation.y = -PI / 2.


func _inputs() -> void:
	_place()
	await _ticks(10)
	_check(activity.target.get("action") == "ladder", "deck shows climb prompt")
	_key(KEY_W, true)
	await _ticks(25)
	_key(KEY_W, false)
	_check(player.position.x > 133.08 and player.position.x < 133.13, "player stops at ladder")
	_tap(KEY_E)
	_key(KEY_W, true)
	await _ticks(80)
	_key(KEY_W, false)
	var paused := player.position
	_check(activity.mode == Mode.LADDER and paused.y > 2.15, "E and W start the climb")
	await _ticks(15)
	_near(paused, "hang without sliding", .001)
	_key(KEY_S, true)
	await _ticks(15)
	_key(KEY_S, false)
	_check(player.position.y < paused.y - .1, "S reverses without dismounting")
	_tap(KEY_SPACE)
	await _ticks(40)
	_check(activity.mode == Mode.GROUND and player.is_on_floor(), "Space releases into a landing")
	_tap(KEY_C)
	await _ticks(30)
	_check(activity.mode == Mode.LADDER, "C grabs the ladder directly")
	_tap(KEY_E)
	await _ticks(30)
	_check(activity.mode == Mode.GROUND and player.is_on_floor(), "E releases the ladder")
	# Climb and descend with a stop in both directions, without resetting
	# position or turning the character between landings.
	await _key_leg(KEY_E, KEY_W, MIDDLE)
	await _walk_board()
	await _key_leg(KEY_C, KEY_W, TOP)
	_check(activity.target.get("action") == "ladder_down", "top offers the return trip without turning")
	await _key_leg(KEY_E, KEY_S, MIDDLE)
	await _key_leg(KEY_E, KEY_S, DECK)


func _walk_board() -> void:
	# Follow the sheltered side past the pillar, turn onto the blue board,
	# then retrace the path to the ladder without jumping or repositioning.
	await _walk_key(KEY_W, 101)
	await _walk_key(KEY_D, 37)
	await _walk_key(KEY_W, 72)
	_near(Vector3(138.8, 5.044, BASE.z), "middle board near tip", .12)
	_check(activity.target.get("kind") != "ladder", "no ladder prompt through the pillar")
	await _walk_key(KEY_S, 72)
	await _walk_key(KEY_A, 37)
	await _walk_key(KEY_S, 101)
	_near(MIDDLE, "return from middle board", .12)
	_check(activity.target.get("action") == "ladder_middle", "ladder prompt on return")


func _walk_key(key: Key, frames: int) -> void:
	_key(key, true)
	await _ticks(frames)
	_key(key, false)
	await _ticks(3)
	_check(player.is_on_floor() and activity.mode == Mode.GROUND, "middle board footing")


func _key_leg(grab: Key, move: Key, destination: Vector3) -> void:
	_tap(grab)
	_key(move, true)
	await _ticks(2)
	_check(activity.mode == Mode.LADDER, "grab ladder toward %s" % destination)
	var left := false
	for tick in 500:
		if activity.mode != Mode.LADDER:
			break
		if destination == MIDDLE and not left and activity.hint() == Controller.I18n.t("campus.hint.ladder_middle"):
			_key(KEY_A, true)
			left = true
		await physics_frame
	_key(move, false)
	if left:
		_key(KEY_A, false)
	await _ticks(6)
	_check(activity.mode == Mode.GROUND and player.is_on_floor(), "standing after key input")
	_near(destination, "keyboard exit")
	if destination == MIDDLE:
		_check(left, "middle exit hint appears during the climb")
		_check(activity.target.get("action") == "ladder_middle", "can remount from middle landing")


func _round_trip() -> void:
	_place()
	for j in 12:
		player.ground.move(player, Vector3.ZERO, DT, player.gait, true)
	player.facing.rotation.y = -PI / 2.
	_check(not activity.ladder.nearby(), "cannot grab behind the player")
	player.facing.rotation.y = PI / 2.
	_leg("ladder", Vector2.UP, TOP)
	player.facing.rotation.y = -PI / 2.
	_leg("ladder_down", Vector2.DOWN, DECK)
	_leg("ladder", Vector2.UP, MIDDLE)
	_leg("ladder_middle", Vector2.UP, TOP)
	_leg("ladder_down", Vector2.DOWN, MIDDLE)
	_leg("ladder_middle", Vector2.DOWN, DECK)
	_check(max_grip_error < .01, "a palm stays within 1 cm of a rung")


func _leg(prompt: String, direction: Vector2, destination: Vector3) -> void:
	activity.refresh_target()
	_check(activity.target.get("action") == prompt, "prompt at landing: " + prompt)
	activity.request(Controller.Command.USE)
	_check(activity.mode == Mode.LADDER, "mount from landing")
	var clear := true
	for tick in 610:
		if activity.mode == Mode.GROUND:
			break
		var before := player.position
		if destination == MIDDLE and absf(before.y - MIDDLE.y) < .35:
			# Also try A alone, after releasing the vertical control.
			direction = Vector2.LEFT
		activity.tick(DT, direction, Vector3.ZERO)
		var at := player.position
		if absf(at.y - MIDDLE.y) < .7:
			# Keep the capsule's 255 mm radius clear of the uprights and
			# check for sudden jumps to or from the platform.
			clear = clear and at.x < 133.11 and at.distance_to(before) < .08
		if prompt != "ladder_middle" and destination != MIDDLE and at.y > 2. and at.y < 6.65:
			_check_grip()
	_check(clear, "continuous motion past the middle rungs")
	_check(activity.mode == Mode.GROUND and player.is_on_floor(), "stand on the landing")
	_near(destination, "exit %s" % player.display_name(), .015)


func _check_grip() -> void:
	var rig: Skeleton3D = player.gait.pose.rig
	var error := INF
	for side in ["L", "R"]:
		var palm := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Hand_Attach_" + side)).origin)
		for k in 22:
			var height := activity.ladder.tower.rung(k)
			error = minf(error, Vector2(palm.x - 133.374, palm.y - height - .008).length())
	max_grip_error = maxf(max_grip_error, error)
