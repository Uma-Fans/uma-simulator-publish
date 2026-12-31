# 复用特雷森模拟器的输入与断言工具。运行时指定 --fixed-fps 60。
extends "res://tools/walk/walk_driver.gd"

const ActivityController := preload("res://game/main/activities/activity_controller.gd")
const Assets := preload("res://game/main/player/character_assets.gd")
const CycleGeometry := preload("res://game/main/activities/cycling/cycle_geometry.gd")
const RiderPose := preload("res://game/main/activities/cycling/rider_pose.gd")
const KickPose := preload("res://game/main/activities/football/kick_pose.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const Travel := preload("res://game/main/player/stride_speed.gd")
const Practice := preload("res://game/main/activities/practice.gd")

var action: ActivityController
var course: Practice
var max_error := 0.0
var max_seam := 0.0
var max_turn := 0.0
var race_turn := 0.0
var slowest := INF
var fastest := 0.0


func _run() -> void:
	_start_game()
	action = player.activity
	course = player.practice
	await _ticks(6)
	if player.roster.is_empty():
		printerr("Build the local roster before running the motion checks.")
		quit(1)
		return
	if FileAccess.file_exists(Assets.motion_path("kick")):
		_check(action.kicking.pose_sampler.layer.tracks.size() == KickPose.CHANNELS.size(), "installed UniMate channels decoded")
	for kind in action.furniture.layers:
		if FileAccess.file_exists(Assets.motion_path(kind)):
			var tracks := action.furniture.layers[kind].tracks
			_check(tracks.size() == action.furniture.CHANNELS.size(), "decoded motion for " + kind)
	await _controls()
	await _response()
	await _trial()
	await _bicycle()
	await _wall()
	await _shots()
	for index in player.roster.size():
		await _track()
		player.select_character(index)
		await _ticks(3)
		_contacts(player.gait.pose)
		await _gaits()
		_race_stride()
		await _prepare_shot()
		await _ticks(33)
		_check(action.kicking.ball.linear_velocity.z > 10.0, "contact for " + player.model.name)
	print("Roster: %d models, achieved %.3f–%.3f m/s, peak joint change %.2f deg/tick" % [
			player.roster.size(), slowest, fastest, rad_to_deg(max_turn)])
	print("Peak hand/ankle error %.4f mm, loop position error %.4f mm" % [max_error * 1000, max_seam * 1000])
	_check(max_error < 0.001, "hand and foot contact within 1 mm")
	_check(max_seam < 0.0001, "bike loop endpoints within 0.1 mm")
	print("Race peak joint change %.2f deg/tick" % rad_to_deg(race_turn))
	_check(race_turn < deg_to_rad(20), "no high speed leg snaps")
	_check(max_turn < deg_to_rad(30.0), "no abrupt leg or arm flips during gait changes and wraps")
	print("Movement: %d/%d passed" % [checks - failed, checks])
	quit(1 if failed else 0)


func _controls() -> void:
	await _track()
	_accelerate(true)
	await _ticks(20)
	_check(player.velocity.is_zero_approx(), "right mouse alone cannot start a run")
	_accelerate(false)
	_key(KEY_CTRL, true)
	_key(KEY_W, true)
	await _ticks(28)
	_check(absf(player.velocity.x - 2.0) < .01, "Ctrl has no effect on pace")
	_key(KEY_CTRL, false)
	_accelerate(true)
	await _ticks(145)
	_check(absf(player.velocity.x - Travel.MAX_RUN_SPEED) < .01, "reach the cap without Shift")
	_accelerate(false)
	await _ticks(10)
	_check(absf(player.velocity.x - 18.80) < .03, "ease down after releasing right mouse")
	await _ticks(192)
	_check(absf(player.velocity.x - 2.0) < .01, "back to walking")
	_key(KEY_W, false)


func _torso() -> Vector3:
	var q: Dictionary = player.gait.pose.turns
	return q.Hip * q.Waist * q.Spine * q.Chest * Vector3.UP


func _response() -> void:
	await _track()
	_key(KEY_W, true)
	_accelerate(true)
	await _ticks(144)
	var drive := _torso().z
	await _ticks(43)
	var cruise := _torso().z
	_check(drive > cruise + .06, "accelerating adds forward lean")
	_key(KEY_D, true)
	await _ticks(6)
	_check(_torso().x < -.06, "bank into right turn")
	_key(KEY_D, false)
	_key(KEY_A, true)
	await _ticks(11)
	_check(_torso().x > .07, "reverse the bank on a left turn")
	_key(KEY_A, false)
	await _ticks(24)
	_check(absf(_torso().x) < .055, "level out on the straight")
	_key(KEY_W, false)
	_accelerate(false)
	await _ticks(29)
	_check(_torso().z < 0 and player.velocity.length() > 6, "brace while braking from speed")
	await _ticks(43)
	_check(player.velocity.is_zero_approx(), "release directions to stop")


func _trial() -> void:
	await _track()
	await _ticks(20)
	_check(course.trial == Practice.Trial.READY, "clock waits for movement")
	_accelerate(true)
	_key(KEY_W, true)
	await _ticks(30)
	_check(player.velocity.x > 3.0 and player.velocity.x < 5.0, "standing acceleration")
	await _ticks(348)
	_check(course.trial == Practice.Trial.FINISHED, "crossed the finish")
	_check(absf(course.elapsed - 6.100) < 0.02, "100 m time includes acceleration")
	print("Standing 100 m: %.4f s" % course.elapsed)
	_accelerate(false)
	_key(KEY_W, false)
	await _ticks(71)
	_check(player.velocity.is_zero_approx(), "fast run brakes to rest")
	await _track()
	await _ticks(4)
	_key(KEY_D, true)
	await _ticks(80)
	_key(KEY_D, false)
	_check(course.trial == Practice.Trial.OFF, "leaving the marked straight cancels timing")


func _track() -> void:
	_tap(KEY_R)
	player.global_position = Practice.START
	await _ticks(6)
	_tap(KEY_E)
	await _ticks(2)


func _bicycle() -> void:
	_tap(KEY_R)
	player.global_position = Vector3(49.0085, 0.09, -38.89)
	player.facing.rotation.y = 0.0
	player.orbit.rotation.y = PI
	await _ticks(10)
	var ride := action.riding
	_tap(KEY_E)
	await _ticks(45)
	_check(action.mode == ActivityController.Mode.BIKE and ride.mount == 1.0, "mounted")
	if not ride.active:
		return
	_check(course.trial == Practice.Trial.OFF, "bike cannot set a running time")
	_check((-player.orbit.basis.z).dot(player.facing.basis.z) > 0.97, "camera faces the aisle")
	var crank := ride.crank
	var start := player.position
	_key(KEY_W, true)
	await _ticks(62)
	_key(KEY_W, false)
	_check(player.position.z < start.z - 2.0 and ride.crank != crank, "ride out of rack")
	crank = ride.crank
	start = player.position
	await _ticks(12)
	_check(ride.crank == crank and player.position.z < start.z, "freewheel without pedalling")
	_tap(KEY_TAB)
	var pose: Pose = player.gait.pose
	var hand := pose.rig.get_bone_global_pose(pose.rig.find_bone("Hand_Attach_L"))
	var grip := ride.bike.to_global(CycleGeometry.grip(1.0))
	_check(pose.rig.to_global(hand.origin).distance_to(grip) < 0.001, "switch without dropping grip")
	await _ticks(2)
	_check(absf(ride.bike.scale.x - player.gait.pose.size) < 0.0001, "switch while riding")
	_tap(KEY_E)
	await _ticks(105)
	_check(action.mode == ActivityController.Mode.GROUND and ride.bike.get_parent() == ride.bike.source.get_parent(),
			"bike stays parked after dismount")
	var parked := ride.bike.global_position
	player.facing.rotation.y = atan2(parked.x - player.position.x, parked.z - player.position.z)
	_tap(KEY_E)
	await _ticks(10)
	_check(ride.active, "remount at new location")
	_tap(KEY_E)
	await _ticks(15)
	_check(action.mode == ActivityController.Mode.GROUND, "cancel mount")


func _wall() -> void:
	for key in [KEY_E, KEY_C]:
		_tap(KEY_R)
		player.global_position = Vector3(24.5, 0.045, 0.7205)
		player.facing.rotation.y = PI
		await _ticks(6)
		_tap(key)
		await _ticks(32)
		_check(action.mode == ActivityController.Mode.WALL, "take hold of campus wall")
		_key(KEY_W, true)
		await _ticks(34)
		_key(KEY_W, false)
		await _ticks(18)
		_check(player.position.y > 0.4, "climb above ground")
		if key == KEY_E:
			_tap(KEY_SPACE)
			await _ticks(90)
			_check(action.mode == ActivityController.Mode.GROUND and player.is_on_floor() and player.position.y < 0.15,
					"Space drops and lands")
		else:
			_key(KEY_W, true)
			for tick in 220:
				await physics_frame
				if action.mode == ActivityController.Mode.GROUND:
					break
			_key(KEY_W, false)
			await _ticks(10)
			_check(player.position.y > 2.2 and player.is_on_floor(), "mantle the real coping")


func _prepare_shot() -> void:
	_tap(KEY_R)
	player.position = Vector3(-148.42, 0.05, -57.2)
	player.facing.rotation.y = 0.0
	# Reset the same match ball between independent rig and timing cases.
	if action.kicking.ball:
		action.kicking.ball.linear_velocity = Vector3.ZERO
		action.kicking.ball.angular_velocity = Vector3.ZERO
		action.kicking.ball.global_position = Vector3(-148.42, 0.135, -56.587)
	await _ticks(18)
	_tap(KEY_E)


func _shots() -> void:
	for generated in [true, false]:
		var layer := action.kicking.pose_sampler.layer.tracks
		if not generated:
			action.kicking.pose_sampler.layer.tracks = {}
		await _prepare_shot()
		await _ticks(31)
		_check(action.mode == ActivityController.Mode.KICK and action.kicking.ball.linear_velocity.length() < 0.1, "no premature shot")
		await _ticks(2)
		_check(action.kicking.ball.linear_velocity.z > 10.0, "ball launches in facing direction")
		await _ticks(30)
		_check(action.mode == ActivityController.Mode.GROUND and action.kicking.ball.position.z > -52.6, "follow-through")
		action.kicking.pose_sampler.layer.tracks = layer
	await _prepare_shot()
	await _ticks(5)
	action.kicking.ball.global_position += Vector3.BACK
	await _ticks(35)
	_check(action.kicking.ball.linear_velocity.z < 1.0, "displaced ball cannot be struck")
	_tap(KEY_R)
	await _ticks(4)
	_check(action.kicking.ball in action.equipment_index.balls and action.mode == ActivityController.Mode.GROUND, "reset preserves equipment")


# Exercise the rendered joints, including the two different armature scales.
func _contacts(pose: Pose) -> void:
	var frame: Transform3D = player.model.global_transform.affine_inverse() * pose.rig.global_transform
	var first: Dictionary[String, Vector3] = {}
	for sample in 61:
		var phase := sample / 60.0
		pose.begin()
		RiderPose.ride(pose, phase * TAU, 1.0)
		pose.apply()
		for side in ["L", "R"]:
			var sign_x := 1.0 if side == "L" else -1.0
			var joints: Dictionary[String, Vector3] = {}
			for bone in ["Hand_Attach_", "Ankle_", "Elbow_", "Knee_"]:
				var name: String = bone + side
				var joint := frame * pose.rig.get_bone_global_pose(pose.rig.find_bone(name))
				joints[bone] = joint.origin
				if sample == 0:
					first[name] = joint.origin
				elif sample == 60:
					max_seam = maxf(max_seam, first[name].distance_to(joint.origin))
			# Track the shoe's sole marker through its actual bone basis.
			var ankle := pose.rig.find_bone("Ankle_" + side)
			var boot := frame * pose.rig.get_bone_global_pose(ankle)
			var rest := frame * pose.rig.get_bone_global_rest(ankle)
			var pad := Vector3(0, -rest.origin.y, .08 * pose.size)
			var foot := boot * (rest.basis.inverse() * pad)
			var hand := joints.Hand_Attach_
			max_error = maxf(max_error, hand.distance_to(CycleGeometry.grip(sign_x) * pose.size))
			max_error = maxf(max_error, foot.distance_to(CycleGeometry.pedal(sign_x, phase * TAU) * pose.size))


func _gaits() -> void:
	player.gait.reset()
	var rig: Skeleton3D = player.gait.pose.rig
	var previous: Dictionary[int, Quaternion] = {}
	for name in ["Thigh_L", "Knee_L", "Ankle_L", "Arm_L", "Elbow_L", "Thigh_R", "Knee_R", "Ankle_R", "Arm_R", "Elbow_R"]:
		var id := rig.find_bone(name)
		previous[id] = rig.get_bone_pose_rotation(id)
	_key(KEY_W, true)
	var start := 0.0
	for tick in 457:
		match tick:
			25: _key(KEY_SHIFT, true)
			60: _accelerate(true)
			183: start = player.position.x
			243:
				var speed := player.position.x - start
				slowest = minf(slowest, speed)
				fastest = maxf(fastest, speed)
				_check(absf(speed - Travel.MAX_RUN_SPEED) < 0.01, "maximum running speed for " + player.model.name)
				_accelerate(false)
			397:
				_check(absf(player.velocity.x - 6.0) < .01, "return to Shift pace")
				_key(KEY_SHIFT, false)
			430: _key(KEY_W, false)
		await physics_frame
		for id in previous:
			var q := rig.get_bone_pose_rotation(id)
			max_turn = maxf(max_turn, previous[id].angle_to(q))
			previous[id] = q


# Exercise the shared race sampler independently of campus velocity limits.
func _race_stride() -> void:
	var gait = player.gait
	for speed: float in [15.0, 22.0, 27.0]:
		gait.speed = speed
		var advance := 0.0
		for i in 100:
			gait.phase = i / 100.0
			gait.update(0.0, speed)
			var previous: Dictionary = gait.pose.turns.duplicate()
			gait.update(1.0 / 60.0, speed)
			advance = maxf(advance, fposmod(gait.phase - i / 100.0, 1.0))
			for bone in previous:
				race_turn = maxf(race_turn, previous[bone].angle_to(gait.pose.turns[bone]))
		_check(absf(advance * 60 - 2.55) < .001, "race stride cadence at %.1f m/s" % speed)
	gait.reset()
