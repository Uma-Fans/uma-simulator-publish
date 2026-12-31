## Full-pace collision sweeps and real input. Use a packed academy at 60 Hz.
extends "res://tools/walk/checks/campus/check_traversal.gd"

const Speed := preload("res://game/main/player/stride_speed.gd")
const Trial := preload("res://game/main/activities/practice.gd")
const Mode := preload("res://game/main/activities/player_activity.gd").Mode
const DT := 1.0 / 60.0
var highest := .0
var lost := 0
var peak_angle := 0.0
var peak_at := ""


func _run() -> void:
	_start_game()
	await _ticks(9)
	# Drive the real capsule at constant speed through both directions of
	# every route, including paths too short to accelerate on from rest.
	player.set_physics_process(false)
	_track_seams()
	for rate: float in [7, 8, 9, 10.5, 11, 12, 13, 14, 15, 16, 17, 17.5, 18, 18.5, 19, 19.5, Speed.MAX_RUN_SPEED]:
		highest = 0
		peak_angle = 0.0
		peak_error = 0
		peak_stall = 0
		lost = 0
		for label in ROUTES:
			var path: Array = ROUTES[label]
			for side in 2:
				_cross(label, path[side], path[1-side], rate)
		print(rate, " m/s over ", ROUTES.size()*2, " routes, worst travel error ", peak_error,
				" m, vertical step ", highest, " m, stall ", peak_stall, ", unsupported ", lost,
				", peak ", peak_angle, " on ", peak_at)
		_check(peak_angle > 0 and peak_angle < 20, "60 Hz budget at " + peak_at)
	if "--roster" in OS.get_cmdline_user_args() and not player.roster.is_empty():
		# Spread the incoming stride phase across the character library.
		# The same curb can catch a planted heel or a recovering toe.
		peak_angle = 0.0
		for index in player.roster.size():
			player.reset_position()
			player.select_character(index)
			for label in ROUTES:
				var path: Array = ROUTES[label]
				for side in 2:
					_cross(label, path[side], path[1-side], Speed.MAX_RUN_SPEED,
							fposmod(index * .381966 + side * .25, 1.0))
			await physics_frame
		print("Full roster, ", player.roster.size() * ROUTES.size() * 2,
				" routes, peak ", peak_angle, " on ", peak_at)
		_check(peak_angle > 0 and peak_angle < 20, "full-pace terrain across rigs")
		player.select_character(0)
	_graze_block()
	_run_after_contact()
	_classroom_wall()
	_check_descents()
	await _drop_off()
	player.set_physics_process(true)
	await _door()
	await _water()
	await _runout()
	print("Campus speed %d/%d passed" % [checks - failed, checks])
	quit(1 if failed else 0)


# Shift the first footfall across the nosing. At 60 Hz, 6 m/s is just
# below the sweep subdivision threshold and 15 m/s spans a café tread.
func _check_descents() -> void:
	var angle := player.floor_max_angle
	lost = 0
	peak_error = 0.0
	for label in ["café stair", "upper stair"]:
		var path: Array = ROUTES[label]
		for pace: float in [6, 6.25, 15, Speed.MAX_RUN_SPEED]:
			for shift: float in [-.04, 0, .04]:
				_cross(label, path[1] + Vector3.BACK * shift, path[0], pace)
	print("Descending stairs, worst unsupported ", lost, ", endpoint error ", peak_error)
	_check(lost < 5, "lost contact for %d ticks on descending treads" % lost)
	_check(player.floor_max_angle == angle, "restore normal slope limit after each snap")


# A true drop has no following tread. Isolate the edge above the campus so
# this check cannot start passing accidentally when a new guard is added.
func _drop_off() -> void:
	var ledge := StaticBody3D.new()
	var box := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(2, .4, 2)
	box.shape = shape
	ledge.add_child(box)
	ledge.position.y = 100
	root.add_child(ledge)
	await physics_frame
	player.reset_position()
	player.position = Vector3(0, 100.23, 0)
	for i in 12:
		player.ground.move(player, Vector3.ZERO, DT, player.gait, true)
	_check(player.is_on_floor(), "stand on isolated ledge")
	for i in 22:
		player.ground.move(player, Vector3.FORWARD * Speed.MAX_RUN_SPEED, DT, player.gait, true)
	_check(player.ground.airborne and player.velocity.y < -4 and player.position.y < 99.7,
			"free fall beyond snap range")
	ledge.queue_free()
	player.reset_position()


# Captured at three seams on the training straight. Retain sub-millimetre
# precision here since the shallow starting contact triggers the recovery.
func _track_seams() -> void:
	var worst := 0.0
	for sample in [
		[Vector3(-36.159985, .05236459, -245.97638), Vector3(15.650879, 0, -.822241)],
		[Vector3(-32.92263, .05294367, -245.9545), Vector3(16.896566, 0, -1.997463)],
		[Vector3(9.859642, .05250497, -244.20732), Vector3(19.972822, 0, 1.042231)],
	]:
		var at: Vector3 = sample[0]
		var motion: Vector3 = sample[1]
		player.reset_position()
		player.position = at + Vector3.UP * .03
		for i in 12:
			player.ground.move(player, Vector3.ZERO, DT, player.gait, true)
		player.position = at
		for i in 10:
			var start := player.position
			player.ground.move(player, motion, DT, player.gait, true, true)
			var error := (player.position - start - motion * DT).slide(Vector3.UP).length()
			worst = maxf(worst, error)
			_check(player.is_on_floor() and error < .002, "training lane seam at %s tick %d" % [at, i])
	print("Training lane worst horizontal correction ", worst * 1000, " mm")


func _cross(label: String, start: Vector3, finish: Vector3, pace: float, phase := 0.0) -> void:
	player.reset_position()
	player.position = start + Vector3.UP * .03
	var path := (finish-start).slide(Vector3.UP)
	var heading := path.normalized()
	player.facing.rotation.y = atan2(heading.x, heading.z)
	for i in 12:
		player.ground.move(player, Vector3.ZERO, DT, player.gait, true)
	var id := "%s %.1f m/s from %s" % [label, pace, start]
	_check(player.is_on_floor() and player.position.distance_to(start) < .08, "bad start " + id)
	var unsupported := 0
	var stalled := 0
	var launched := false
	var stalled_here := 0
	var lost_here := 0
	var count := ceili(path.length() / (pace * DT))
	var gait = player.gait
	gait.speed = pace
	gait.phase = phase
	var previous := {}
	for i in count:
		var old := player.position
		var speed := minf(pace, path.length()/DT - i*pace)
		player.ground.move(player, heading * speed, DT, player.gait, true)
		var step := player.position - old
		player.ground.animate(gait, DT, step.slide(Vector3.UP).length() / DT, player.velocity.y, 0, step.y / DT)
		if i:
			_measure(previous, i, id, phase)
		previous = gait.pose.turns.duplicate()
		highest = maxf(highest, step.y)
		launched = launched or player.ground.airborne or player.velocity.y > .1 or step.y > .345
		unsupported = 0 if player.is_on_floor() else unsupported + 1
		stalled = stalled + 1 if step.dot(heading) < .22 * speed * DT else 0
		stalled_here = maxi(stalled_here, stalled)
		lost_here = maxi(lost_here, unsupported)
		peak_stall = maxi(peak_stall, stalled)
		lost = maxi(lost, unsupported)
	var error := player.position.distance_to(finish)
	peak_error = maxf(peak_error,error)
	_check(error < .28, id + " ended at " + str(player.position) + " error " + str(error))
	_check(not launched, "stair launch " + id)
	_check(stalled_here < 3 and lost_here < 10, "stuck capsule or lost floor " + id)


# The capsule can report floor contact for one tick while its rounded
# base is still travelling up past a starting block. Do not call that
# impact, rephase the legs, or break a bound into two separate jumps.
func _graze_block() -> void:
	peak_angle = 0.0
	for x: float in [145.25, 147.86]:
		for phase in 8:
			player.reset_position()
			player.position = Vector3(x, 1.73, -41.73)
			player.facing.rotation.y = PI
			var gait = player.gait
			for i in 12:
				player.ground.move(player, Vector3.ZERO, DT, gait, true)
			gait.speed = Speed.MAX_RUN_SPEED
			gait.phase = phase / 8.0
			var interrupted := false
			for i in 32:
				if i == 4:
					player.ground.jump()
				var before := player.position
				var old: Dictionary = gait.pose.turns.duplicate()
				player.ground.move(player, Vector3.FORWARD * Speed.MAX_RUN_SPEED, DT, gait, true)
				var travel := (player.position - before) / DT
				player.ground.animate(gait, DT, travel.slide(Vector3.UP).length(), player.velocity.y, 0, travel.y)
				if i >= 4 and not player.ground.airborne:
					interrupted = true
				if i:
					_measure(old, i, "block at %.2f" % x, phase / 8.0)
			_check(not interrupted and player.position.z < -47, "clear the block in one leap")
	print("Starting block grazing contacts, peak ", peak_angle)
	_check(peak_angle > 0 and peak_angle < 20, "uninterrupted takeoff at " + peak_at)


# Drive with the resolved velocity. Continuing the acceleration above a
# low obstacle must not reaccelerate a released or reversing player.
func _run_after_contact() -> void:
	for steer: Vector3 in [Vector3.FORWARD, Vector3.ZERO, Vector3.BACK, Vector3.LEFT]:
		var control := Speed.new()
		player.reset_position()
		player.position = Vector3(147.86, 1.73, -41.73)
		player.facing.rotation.y = PI
		for i in 12:
			player.ground.move(player, Vector3.ZERO, DT, player.gait, true)
		player.velocity = Vector3.FORWARD * Speed.MAX_RUN_SPEED
		player.gait.speed = Speed.MAX_RUN_SPEED
		var hit := false
		var top := 0.0
		for i in 24:
			if i == 4:
				player.ground.jump()
			var direction := Vector3.FORWARD if i < 8 else steer
			var held := not direction.is_zero_approx()
			var motion := control.motion(direction, player.velocity, player.facing, DT, false, held)
			player.ground.move(player, motion, DT, player.gait, true, held)
			var speed := player.velocity.slide(Vector3.UP).length()
			if i < 8 and speed < .5:
				hit = true
			if i >= 8:
				top = maxf(top, speed)
		_check(hit, "contact before steering change")
		if steer == Vector3.FORWARD:
			_check(top > 5.0 and top < 8.5, "partial recovery on a held run")
		else:
			_check(top < 3.1, "cancel lip recovery on direction change " + str(steer))


# Approach both sides of the open classroom entrance. Reverse on
# impact, including cases that hit the wall in the middle of a leap.
func _classroom_wall() -> void:
	peak_angle = 0.0
	var retreat := INF
	for side: float in [7.10, 9.95]:
		for angle: float in [-.32, 0, .32]:
			for jumping in [false, true]:
				for sample in 4:
					retreat = minf(retreat, _wall_impact(side, angle, jumping, sample * .25))
	print("Classroom wall, minimum retreat ", retreat, " m, peak ", peak_angle, " on ", peak_at)
	_check(peak_angle > 0 and peak_angle < 20, "wall recovery at " + peak_at)


func _wall_impact(x: float, angle: float, jumping: bool, phase: float) -> float:
	var control := Speed.new()
	var direction := Vector3.FORWARD.rotated(Vector3.UP, angle)
	var pace := Speed.MAX_RUN_SPEED
	var id := "wall x %.2f, angle %.2f, jump %s" % [x, angle, jumping]
	player.reset_position()
	# Vary the remaining distance by fractions of a physics tick.
	player.position = Vector3(x, .18, -121.0) - direction * (1.90 + pace * DT * phase)
	player.facing.rotation.y = atan2(direction.x, direction.z)
	var gait = player.gait
	for i in 10:
		player.ground.move(player, Vector3.ZERO, DT, gait, true)
	player.velocity = direction * pace
	gait.speed = pace
	gait.phase = phase
	var contact := false
	var nearest := player.position.z
	for i in 38:
		if jumping and i == 1:
			player.ground.jump()
		var wish := Vector3.BACK if contact else direction
		var yaw: float = player.facing.rotation.y
		var motion := control.motion(wish, player.velocity, player.facing, DT, false, not contact)
		var before := player.position
		var old: Dictionary = gait.pose.turns.duplicate()
		player.ground.move(player, motion, DT, gait, true, not contact)
		var velocity := (player.position - before) / DT
		var turn := angle_difference(yaw, player.facing.rotation.y) / DT
		player.ground.animate(gait, DT, velocity.slide(Vector3.UP).length(), player.velocity.y, turn, velocity.y)
		if i:
			_measure(old, i, id, phase)
		nearest = minf(nearest, player.position.z)
		# The final sweep can be tangent even when an earlier one hit.
		if not contact and velocity.z > motion.z + .01:
			contact = player.test_move(player.global_transform, Vector3.FORWARD * .016)
	var retreat := player.position.z - nearest
	_check(contact and nearest > -121.18 and nearest < -120.65, "no wall tunnelling " + id)
	_check(retreat > .4, "move away after impact " + id)
	return retreat


# A change of activity can introduce or release channels in a single tick.
# Compare the union, measuring any unkeyed end of the interval at rest.
func _measure(old: Dictionary, tick: int, id: String, phase: float) -> void:
	var pose = player.gait.pose
	for name in pose.turns:
		if not old.has(name):
			old[name] = Quaternion.IDENTITY
	for name in old:
		if not pose.rest.has(name):
			continue
		var angle := rad_to_deg(old[name].angle_to(pose.turns.get(name, Quaternion.IDENTITY)))
		if angle > peak_angle:
			peak_angle = angle
			peak_at = "%s at %d (%s, phase %.4f)" % [name, tick, id, phase]


func _place(point: Vector3, direction: Vector3) -> void:
	player.reset_position()
	player.position = point
	player.facing.rotation.y = atan2(direction.x, direction.z)
	player.orbit.rotation.y = player.facing.rotation.y + PI
	await _ticks(14)


func _charge() -> void:
	player.velocity = player.facing.global_basis.z * Speed.MAX_RUN_SPEED
	player.gait.speed = Speed.MAX_RUN_SPEED
	_key(KEY_W, true)
	_accelerate(true)


func _release() -> void:
	_key(KEY_W, false)
	_accelerate(false)


func _door() -> void:
	await _place(Vector3(8.527,.12,-120.4), Vector3.FORWARD)
	var entrance = player.activity.target.node
	_tap(KEY_E)
	await _ticks(55)
	_check(not entrance.want_open, "closed classroom")
	_charge()
	await _ticks(10)
	_release()
	_check(player.position.z > -121.1 and player.position.z < -120.95, "closed panel stops full sprint")
	_tap(KEY_E)
	await _ticks(55)
	_check(entrance.want_open, "reopen classroom")
	_charge()
	await _ticks(6)
	_release()
	_check(player.position.z < -122.36, "clear open classroom at top speed")


func _water() -> void:
	for jumping in [false,true]:
		await _place(Vector3(144,1.73,-42.8), Vector3.FORWARD)
		_charge()
		if jumping:
			_tap(KEY_SPACE)
		var tick := 0
		while tick < 65 and player.activity.mode == Mode.GROUND:
			await physics_frame
			tick += 1
		_release()
		_check(player.activity.mode == Mode.SWIM, "enter water jumping " + str(jumping))
		await _ticks(90)
		_check(player.activity.pool.swimming() and player.activity.pool.inside(player.position), "surface inside basin")


func _runout() -> void:
	await _place(Trial.START, Vector3.RIGHT)
	var camera: Camera3D = player.orbit.get_node("Camera")
	var original := camera.fov
	_tap(KEY_E)
	await _ticks(2)
	_key(KEY_W, true)
	_accelerate(true)
	var duration := 0.0
	var pickup := 0.0
	var top := 0.0
	var max_delta := 0.0
	var previous := original
	for i in 500:
		await physics_frame
		duration += DT
		max_delta = maxf(max_delta, absf(previous - camera.fov))
		previous = camera.fov
		if not pickup and player.velocity.x >= Speed.POWER_START:
			pickup = duration
		if not top and player.velocity.x >= Speed.MAX_RUN_SPEED - .005:
			top = duration
		if player.practice.trial == Trial.Trial.FINISHED:
			break
	var at := player.position.x
	_release()
	_check(player.practice.trial == Trial.Trial.FINISHED, "full speed timed run")
	_check(pickup < 1.3 and pickup > .8 and top > pickup and top < 2.9, "progressive pickup and sustained pull")
	_check(absf(camera.fov - original - 4.0) < .01 and max_delta < .16, "damped FOV response")
	var elapsed: float = player.practice.elapsed
	var ticks := 0
	while not player.velocity.is_zero_approx() and ticks < 110:
		await physics_frame
		ticks += 1
	var braking := player.position.x - at
	_check(ticks <= 74 and braking > 7 and braking < 11, "braking distance")
	await _ticks(88)
	_check(absf(camera.fov - original) < .01, "lens returns to user view")
	print("Track pickup %.3f s, cap %.3f s, trial %.4f s, brake %.3f m over %d ticks, max lens change %.4f" %
			[pickup, top, elapsed, braking, ticks, max_delta])
