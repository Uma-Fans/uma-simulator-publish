# Exercise the actual packed map, player capsule and every installed rig.
extends "res://tools/walk/walk_driver.gd"

const Wall := preload("res://game/main/activities/climbing/wall.gd")
const GATE := Vector3(24.5, 0.045, 0.7205)
const TERRACE := Vector3(88.675, 0.039, -145.9491)
const DT := 1.0 / 60.0

var wall: Wall
var max_turn := 0.0
var max_grip_error := 0.0


func _run() -> void:
	_start_game()
	await _ticks(5)
	if player.roster.is_empty():
		printerr("Build the local roster before testing climbs.")
		quit(1)
		return
	wall = player.activity.wall
	await _input_controls()
	player.set_physics_process(false)
	_approaches()
	_traverse()
	_blockers()
	_mantle(Vector3(112.6, 0.041, -123.33), Vector3.LEFT, Vector3(111.88, 0.875, -123.33), "stage")
	_mantle(Vector3(-10.044, 0.045, 0.958568), Vector3(0.417308, 0.0, 0.908765),
			Vector3(-9.731, 2.30, 1.640), "oblique gate")
	_mantle(TERRACE, Vector3.RIGHT, Vector3(89.425, 4.36, -145.9491), "orchard terraces")
	for i in player.roster.size():
		player.select_character(i)
		await _ticks(1)
		_gate(player.roster[i])
	_check(max_turn < deg_to_rad(35.0), "no joint flips while reaching, climbing or pulling up")
	_check(max_grip_error < .00255, "one palm stays on the wall through each climbing step")
	print("Wall climbing: %d/%d passed, %d rigs, peak turn %.2f°/tick, palm error %.2f mm" % [
			checks - failed, checks, player.roster.size(), rad_to_deg(max_turn), max_grip_error * 1000])
	quit(1 if failed else 0)


func _input_controls() -> void:
	_place(GATE, Vector3.FORWARD)
	await _ticks(4)
	_tap(KEY_E)
	_key(KEY_W, true)
	await _ticks(65)
	_key(KEY_W, false)
	_check(wall.active and player.position.y > 0.45, "E and W climb the gate")
	_tap(KEY_SPACE)
	await _ticks(40)
	_check(not wall.active and player.is_on_floor(), "Space releases into a landing")
	_tap(KEY_C)
	await _ticks(25)
	_check(wall.active, "C selects the wall directly")
	_tap(KEY_E)
	await _ticks(25)
	_check(not wall.active and player.is_on_floor(), "E releases the wall")


func _place(at: Vector3, forward: Vector3) -> void:
	wall.reset()
	player.gait.reset()
	player.velocity = Vector3.ZERO
	player.global_position = at
	player.facing.rotation.y = atan2(forward.x, forward.z)


func _move(stick: Vector2, count: int) -> void:
	for i in count:
		if not wall.active:
			break
		wall.tick(DT, stick, Vector3.ZERO)


func _approaches() -> void:
	_place(player.spawn, Vector3.FORWARD)
	_check(not wall.available() and not wall.start(), "no grab in the open court")
	_place(GATE + Vector3.BACK, Vector3.FORWARD)
	_check(not wall.available() and not wall.start(), "no distant pull to wall")
	_place(GATE, Vector3.BACK)
	_check(not wall.available() and not wall.start(), "cannot grab behind player")
	_place(Vector3(94.504, 0.054, -39.5), Vector3.LEFT)
	_check(not wall.available() and not wall.start(), "gym obstacle blocks approach")
	_place(GATE, Vector3(-0.35, 0.0, -1.0))
	_check(wall.available() and wall.start(), "approach at slight angle")
	_move(Vector2.UP, 60)
	_check(player.facing.global_basis.z.dot(Vector3.FORWARD) > 0.999, "aligned to wall normal")
	_move(Vector2.ZERO, 24)
	var held := player.global_position
	_move(Vector2.ZERO, 60)
	_check(held.y > 0.4 and held.distance_to(player.global_position) < 0.001, "hold while idle")
	_move(Vector2.DOWN, 120)
	_check(not wall.active and player.is_on_floor() and player.position.y < 0.06, "descend to paving")


func _traverse() -> void:
	_place(Vector3(TERRACE.x, TERRACE.y, -152.06), Vector3.RIGHT)
	_check(wall.start(), "grab the end of the terrace wall")
	_move(Vector2.UP, 70)
	_move(Vector2.LEFT, 125)
	var corner := player.global_position
	_move(Vector2.LEFT, 30)
	_check(wall.active and absf(corner.z + 152.77) < 0.035 and corner.distance_to(player.position) < 0.005,
			"stop where the outer corner no longer supports both hands")
	_move(Vector2.RIGHT, 65)
	_check(player.position.z > corner.z + 0.5, "traverse back from edge")
	_move(Vector2.UP, 90)
	var height := player.position.y
	wall.release()
	_move(Vector2.ZERO, 20)
	_check(height > 1.5 and not wall.active and player.velocity.y < 0.0 and player.position.y < height,
			"release into a fall")


func _blockers() -> void:
	_place(Vector3(-51.0, 0.047, -201.0), Vector3.BACK)
	_check(wall.start(), "grab the grandstand underpass wall")
	_move(Vector2.UP, 230)
	_check(wall.active and absf(player.position.y - 1.52) < 0.015, "3.10 m ceiling blocks capsule")
	_place(Vector3(-14.4, 0.046, -113.5), Vector3.FORWARD)
	_check(wall.start(), "grab the school facade")
	_move(Vector2.UP, 300)
	_check(wall.active and absf(player.position.y - 2.42) < 0.015, "climb past trim, stop under awning")
	_place(Vector3(20.97867, 0.005, 57.5), Vector3.FORWARD)
	_check(wall.start(), "grab the east dormitory wall")
	_move(Vector2.UP, 780)
	_check(wall.active and player.position.y > 9.0, "climb across multiple storeys of glazing and trim")


func _mantle(at: Vector3, forward: Vector3, end: Vector3, label: String) -> void:
	_place(at, forward)
	_check(wall.start(), "grab " + label)
	_move(Vector2.UP, 450)
	_check(not wall.active and player.is_on_floor(), "stand after pulling onto " + label)
	_near(end, label)


func _gate(slug: String) -> void:
	_place(GATE, Vector3.FORWARD)
	_check(wall.start(), "grab gate for " + slug)
	var rig: Skeleton3D = player.gait.pose.rig
	var previous: Dictionary[int, Quaternion] = {}
	for joint in ["Arm", "Elbow", "Wrist", "Thigh", "Knee", "Ankle"]:
		for side in ["_L", "_R"]:
			var bone := rig.find_bone(joint + side)
			previous[bone] = rig.get_bone_pose_rotation(bone)
	for i in 220:
		wall.tick(DT, Vector2.UP, Vector3.ZERO)
		for bone in previous:
			var turn := rig.get_bone_pose_rotation(bone)
			max_turn = maxf(max_turn, previous[bone].angle_to(turn))
			previous[bone] = turn
		if player.position.y > 0.18 and player.position.y < 0.75:
			var gap := INF
			for side in ["L", "R"]:
				var palm := rig.get_bone_global_pose(rig.find_bone("Hand_Attach_" + side))
				gap = minf(gap, absf(rig.to_global(palm.origin).z - 0.2205))
			max_grip_error = maxf(max_grip_error, gap)
		if not wall.active:
			break
	_check(not wall.active and player.is_on_floor(), "finish gate mantle for " + slug)
	_near(Vector3(24.5, 2.30, -0.0295), slug)
