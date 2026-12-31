## Run with --headless --fixed-fps 60. Measure the displayed camera after Player._process.
extends "res://tools/walk/walk_driver.gd"

const Activity := preload("res://game/main/activities/activity_controller.gd")
const Orbit := preload("res://game/main/player/orbit_camera.gd")
const Mode := Activity.Mode
const DT := 1. / 60.


class Display extends Node:
	signal sampled

	func _process(_delta: float) -> void:
		sampled.emit()


var display := Display.new()
var orbit: Orbit
var camera: Camera3D
var activity: Activity
var peak := Vector4.ZERO
var previous: Transform3D
var last_length := 0.
var last_fov := 0.
var max_fov := 0.


func _run() -> void:
	var academy := _start_game()
	academy.get_node("CampusLife").process_mode = Node.PROCESS_MODE_DISABLED
	orbit = player.orbit
	camera = orbit.get_node("Camera")
	activity = player.activity
	display.process_priority = 9999
	root.add_child(display)
	await _ticks(8)
	await _door()
	await _furniture("sit", Vector3(-16.914, .099, -123.44), Vector3.RIGHT)
	await _furniture("eat", Vector3(-53.687, .10, -51.645), Vector3.FORWARD)
	await _furniture("read", Vector3(-15.803, .099, -127.647), Vector3.FORWARD)
	await _furniture("rest", Vector3(-56.89, .45, 55.454), Vector3.RIGHT)
	await _manual_exit()
	await _bike()
	await _pool()
	await _wall()
	await _isolated()
	print("Campus camera %d/%d passed" % [checks - failed, checks])
	quit(int(failed > 0))


func _place(at: Vector3, face: Vector3, yaw := 0.) -> void:
	player.reset_position()
	player.position = at
	player.facing.rotation.y = atan2(face.x, face.z)
	orbit.rotation.y = yaw
	await _ticks(14)
	await display.sampled
	_begin()


# Measure the horizontal projection against Facing's interpolated position.
# Camera.position.z alone would miss the residual turn after a reverse mount.
func _length() -> float:
	var offset: Vector3 = camera.global_position - player.facing.global_position
	return offset.slide(Vector3.UP).length() / camera.global_basis.z.slide(Vector3.UP).length()


func _begin() -> void:
	previous = camera.global_transform
	last_length = _length()
	last_fov = camera.fov
	max_fov = camera.fov
	peak = Vector4.ZERO


func _frames(count: int) -> void:
	for i in count:
		await display.sampled
		var here := camera.global_transform
		var angular := rad_to_deg(here.basis.z.angle_to(previous.basis.z)) / DT
		var length := _length()
		peak = peak.max(Vector4(angular, here.origin.distance_to(previous.origin),
				absf(length - last_length), absf(camera.fov - last_fov)))
		previous = here
		last_length = length
		last_fov = camera.fov
		max_fov = maxf(max_fov, last_fov)


func _report(label: String, max_angle := 112., max_move := .16, max_zoom := .065) -> void:
	print("%s peaks %.2f deg/s, %.4f m/frame, boom %.4f m/frame, FOV %.4f deg/frame" %
			[label, peak.x, peak.y, peak.z, peak.w])
	_check(peak.is_finite() and peak.x < max_angle and peak.y < max_move and peak.z < max_zoom and peak.w < .16,
			label + " continuous camera")


func _door() -> void:
	await _place(Vector3(8.527, .12, -119.82), Vector3.FORWARD)
	_check(activity.target.get("kind") == "door", "classroom door targeted")
	_key(KEY_W, true)
	await _frames(3)
	_tap(KEY_E)
	await _frames(19)
	_tap(KEY_E)
	await _frames(70)
	_key(KEY_W, false)
	await _frames(30)
	_check(player.position.z < -122.5, "cross classroom threshold")
	_report("Door", .1)


func _furniture(kind: String, at: Vector3, facing: Vector3) -> void:
	for cancel in [false, true]:
		await _place(at, facing)
		_check(activity.target.get("kind") == kind, kind + " targeted")
		_tap(KEY_E)
		await _frames(24)
		_check(activity.mode == Mode.FURNITURE, kind + " started")
		if activity.mode != Mode.FURNITURE:
			return
		var target := activity.furniture.view()
		if cancel:
			_check(activity.furniture.weight < 1. and orbit.spring_length < orbit.initial_length - .1, kind + " approaching")
		else:
			await _frames(180)
			var angles := camera.global_rotation
			_check(absf(angle_difference(angles.y, target.y)) < .005 and absf(angles.x - target.x) < .005
					and absf(orbit.spring_length - target.z) < .005, kind + " composed")
		var exit_frames := maxi(204, ceili(activity.furniture.duration * 60.) + 48)
		_tap(KEY_E)
		await _frames(exit_frames)
		_check(activity.mode == Mode.GROUND and absf(camera.global_rotation.y) < .005
				and absf(camera.global_rotation.x - deg_to_rad(-4.5)) < .005
				and absf(orbit.spring_length - orbit.initial_length) < .005, kind + " restored")
		_report(kind + (" cancel" if cancel else " full"))


func _manual_exit() -> void:
	await _place(Vector3(-15.803, .099, -127.647), Vector3.FORWARD)
	_tap(KEY_E)
	await _frames(48)
	_check(activity.mode == Mode.FURNITURE and orbit.spring_length < 3., "interrupt book shot")
	_mouse()
	var manual := camera.global_rotation
	var close := orbit.spring_length
	await _frames(40)
	_check(camera.global_rotation.is_equal_approx(manual) and is_equal_approx(orbit.spring_length, close),
			"mouse stops composition immediately")
	_tap(KEY_E)
	await _frames(240)
	_check(activity.mode == Mode.GROUND and camera.global_rotation.is_equal_approx(manual)
			and absf(orbit.spring_length - orbit.initial_length) < .005, "manual bearing and standing distance")


func _bike() -> void:
	await _place(Vector3(49.0085, .09, -38.89), Vector3.BACK, PI)
	_tap(KEY_E)
	await _frames(18)
	_check(activity.mode == Mode.BIKE and not activity.riding.mounted(), "approaching pedals")
	_tap(KEY_E)
	await _frames(138)
	_check(activity.mode == Mode.GROUND and absf(angle_difference(PI, camera.global_rotation.y)) < .005,
			"interrupted mount returns to original bearing")
	_report("Board cancel", 129., .21)
	for takeover in [true, false]:
		await _place(Vector3(49.0085, .09, -38.89), Vector3.BACK, PI)
		_tap(KEY_E)
		await _frames(45)
		_check(activity.mode == Mode.BIKE and activity.riding.mounted(), "reverse approach mounted")
		_check((-orbit.basis.z).dot(player.facing.basis.z) > .97, "steering faces aisle")
		_check(absf(camera.global_rotation.y) > .9, "half turn continues beyond boarding")
		_report("Board", 129., .21)
		if takeover:
			_mouse()
			var manual := camera.global_rotation
			await _frames(90)
			_check(camera.global_rotation.is_equal_approx(manual), "no residual steering after mouse motion")
			continue
		var start := player.position
		_key(KEY_W, true)
		await _frames(175)
		_key(KEY_W, false)
		_check(player.position.z < start.z - 2. and absf(camera.global_rotation.y) < .005, "ride out and settle")
		print("Bicycle peak FOV %.3f deg" % max_fov)
		_check(max_fov > 60.0 and max_fov <= 62.01, "moving bicycle opens lens")
		_report("Ride", 129., .24)
		_begin()
		_tap(KEY_E)
		await _frames(215)
		_check(activity.mode == Mode.GROUND and absf(camera.fov - 58.) < .01, "park and recover lens")
		_report("Dismount")


func _pool() -> void:
	await _place(Vector3(144, 1.73, -44.), Vector3.FORWARD)
	_tap(KEY_E)
	await _frames(156)
	_check(activity.pool.swimming(), "dive to surface")
	_key(KEY_S, true)
	await _frames(174)
	_key(KEY_S, false)
	await _frames(40)
	_check(absf(orbit.position.y - 1.56 * player.gait.pose.size) < .005, "swim eye height")
	_tap(KEY_E)
	await _frames(175)
	_check(activity.mode == Mode.GROUND and absf(orbit.position.y - 1.2) < .005, "pool exit")
	_report("Swim", .1)


func _wall() -> void:
	await _place(Vector3(24.5, .045, .7205), Vector3.FORWARD)
	_tap(KEY_C)
	await _frames(32)
	_key(KEY_W, true)
	await _frames(34)
	_key(KEY_W, false)
	_check(activity.mode == Mode.WALL and player.position.y > .4, "climb")
	_tap(KEY_SPACE)
	await _frames(120)
	_check(activity.mode == Mode.GROUND, "drop and land")
	_report("Climb", .1)


func _mouse() -> void:
	# Use the configured sensitivity, independently of look_delta().
	var before := camera.global_rotation
	var event := InputEventMouseMotion.new()
	event.screen_relative = Vector2(43., -21.)
	var turn := event.screen_relative * orbit.settings.radians_per_pixel()
	if orbit.settings.invert_y:
		turn.y *= -1.
	orbit.handle_input(event)
	var now := camera.global_rotation
	_check(absf(angle_difference(before.y, now.y) + turn.x) < .00001 and absf(now.x - before.x + turn.y) < .00001,
			"mouse pitch and yaw applied before next tick")


func _isolated() -> void:
	player.reset_position()
	await _ticks(4)
	player.set_physics_process(false)
	player.set_process(false)
	player.position = Vector3(0., 60., 0.)
	orbit.reset()
	_mouse()
	_zoom()
	_stairs()
	_lens()
	# Fixed, axis-aligned faces above the map. The position of the camera
	# can be checked against geometry independently of SpringArm.get_hit_length.
	_box(Vector3(0., 61., 1.05), 4.)
	_box(Vector3(10., 61., 2.75), .10)
	await _ticks(2)
	_obstacles()


func _step(stair := 0., speed := 0., dt := DT) -> float:
	player.position.y += stair
	orbit.update_view(dt, stair, activity, 1., speed)
	orbit.present(Vector3.ZERO, 1., dt, player.facing)
	return camera.global_position.distance_to(orbit.global_position)


func _zoom() -> void:
	orbit.reset()
	var wheel := InputEventMouseButton.new()
	wheel.pressed = true
	var largest := 0.
	for count: int in [1, 35, -35]:
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN if count < 0 else MOUSE_BUTTON_WHEEL_UP
		var before := orbit.spring_length
		var goal := clampf(before + absi(count) * orbit.settings.zoom_delta(wheel.button_index), 1.8, 7.5)
		for i in absi(count):
			orbit.handle_input(wheel)
		_check(absf(orbit.spring_length - before) < .015 and not is_equal_approx(orbit.spring_length, goal),
				"no instantaneous zoom on wheel burst")
		var error := absf(before - goal)
		var smooth := true
		for i in 145:
			var actual := _step()
			var next := absf(actual - goal)
			largest = maxf(largest, absf(actual - before))
			smooth = smooth and next <= error + .00001 and actual >= 1.79999 and actual <= 7.50001 \
					and absf(orbit.spring_length - actual) < .00001
			error = next
			before = actual
		_check(smooth and error < .0001, "monotone wheel to %.3f" % goal)
	_check(largest < .072, "bounded wheel rate")
	orbit.spring_length = 4.55
	_check(absf(_step() - 4.55) < .00001, "external zoom synchronized")
	print("Wheel peak %.4f m/frame" % largest)


func _stairs() -> void:
	orbit.reset()
	var rise := 0.
	var lag := 0.
	for sign_: float in [1., -1.]:
		for i in 120:
			var y := camera.global_position.y
			_step(.17 * sign_ if i % 4 == 0 else 0.)
			rise = maxf(rise, absf(camera.global_position.y - y))
			lag = maxf(lag, absf(orbit.position.y - 1.2))
		for i in 40:
			_step()
		_check(absf(orbit.position.y - 1.2) < .001, "stair stabilizes")
	print("Stairs peak %.4f m/frame, lag %.4f m" % [rise, lag])
	_check(rise < .075 and lag < .34, "continuous fast treads in both directions")


func _lens() -> void:
	orbit.reset()
	var biggest := 0.
	for speed: float in [20., 0., 20.]:
		for i in 135:
			var before := camera.fov
			_step(0., speed)
			biggest = maxf(biggest, absf(camera.fov - before))
		_check(absf(camera.fov - (62. if speed else 58.)) < .005, "damped run FOV")
	_check(biggest < .16, "bounded lens rate")
	_mouse()
	orbit.spring_length = 7.
	_step(.18, 20.)
	orbit.reset()
	_check(orbit.rotation.is_equal_approx(Vector3(deg_to_rad(-4.5), 0., 0.)) and is_equal_approx(orbit.position.y, 1.2)
			and orbit.spring_length == orbit.initial_length and camera.fov == 58.
			and is_equal_approx(camera.position.z, 3.65), "reset before next tick")
	_check(is_equal_approx(_step(), 3.65) and camera.fov == 58., "no stale spring after reset")


func _box(center: Vector3, width: float) -> void:
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 4., .10)
	collider.shape = shape
	body.add_child(collider)
	body.position = center
	root.add_child(body)


func _obstacles() -> void:
	player.position = Vector3(0., 60., .57)
	orbit.reset()
	orbit.rotation.x = 0.
	var safe := true
	var sample := MeshInstance3D.new()
	sample.transparency = .2
	player.facing.add_child(sample)
	for i in 48:
		var distance := _step()
		if i == 1:
			_check(sample.transparency > .2 and sample.transparency < 1., "partial opacity on approach")
		if i == 2:
			sample.reparent(root)
			orbit.cut()
			_check(is_equal_approx(sample.transparency, .2), "reparented geometry gets its opacity back")
			sample.reparent(player.facing)
		safe = safe and distance < .24 and camera.global_position.z <= .801
	_check(safe and not player.facing.visible, "sustained wall contact keeps probe in front")
	_check(is_equal_approx(sample.transparency, 1.), "newly attached geometry joins fade")
	# Clear the wall for three frames at a time, as between narrow door posts.
	var closest := _length()
	var rebound := 0.
	for i in 16:
		orbit.rotation.y = PI if i % 4 != 3 else 0.
		orbit.cut()
		var distance := _step()
		rebound = maxf(rebound, distance - closest)
		if i % 4 == 3:
			safe = safe and camera.global_position.z <= .801
	_check(rebound < .002 and safe, "short gaps and cuts cannot pump the arm")
	orbit.rotation.y = PI
	var outward := 0.
	var monotone := true
	var prev := _length()
	for i in 160:
		if i in [8, 23]:
			orbit.cut()
		var distance := _step()
		outward = maxf(outward, distance - prev)
		monotone = monotone and distance >= prev - .00001
		prev = distance
	_check(monotone and outward < .062 and absf(prev - 3.65) < .001 and player.facing.visible, "smooth release and reveal")
	_check(is_equal_approx(sample.transparency, .2), "restore authored transparency")
	sample.free()
	orbit.rotation.y = 0.
	# Pass a jamb between two physics ticks. The old physics ray is clear.
	orbit.present(Vector3(0., 0., .1), .5, DT * .5, player.facing)
	_check(camera.global_position.z <= .801 and _step() < .24, "interpolated pivot obeys new blocker")
	player.position = Vector3(8.5, 60., 0.)
	orbit.cut()
	_check(is_equal_approx(_step(), 3.65), "teleport forgets old wall")
	var inward := 0.
	var shortest := 3.65
	prev = _length()
	for i in 150:
		player.position.x += .05
		var distance := _step()
		inward = maxf(inward, prev - distance)
		shortest = minf(shortest, distance)
		if absf(player.position.x - 10.) <= .05:
			safe = safe and camera.global_position.z <= 2.501
		prev = distance
	print("Post peak inward %.4f m/frame, wall release %.4f m/frame, gap %.4f m" % [inward, outward, rebound])
	_check(safe and shortest <= 2.501 and inward < .13 and absf(prev - 3.65) < .001, "sweep past thin post")
	player.position = Vector3(0., 60., -.8)
	orbit.rotation.y = PI
	orbit.cut()
	for i in 44:
		player.position.z += 2. * DT
		safe = safe and is_equal_approx(_step(), orbit.initial_length)
	_check(safe, "wall ahead cannot shorten clear rear view")
	# A diagonal turn can predict zero clearance while the actual
	# probe still has a few millimetres. It must never cross the pivot.
	player.position.z = .70
	_step()
	player.position.z = .79
	orbit.rotation.y = .70
	var minimum := INF
	for i in 12:
		_step()
		var signed_distance := (camera.global_position - orbit.global_position).dot(camera.global_basis.z)
		minimum = minf(minimum, signed_distance)
	_check(minimum >= -.00001, "diagonal contact stays behind pivot, minimum %.4f m" % minimum)
