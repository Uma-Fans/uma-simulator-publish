# Run the actual capsule on the packed campus, at a fixed 60 Hz.
extends "res://tools/walk/walk_driver.gd"

const DT := 1.0 / 60.0
const OFFSETS := [-0.83, -0.48, -0.1, 0.0, 0.17, 0.67, 0.8]
const LANES := [-0.15, -0.1, -0.05, 0.0, 0.05, 0.1, 0.15]
const CENTER := Vector3(44.33, 0, -25.633)


func _run() -> void:
	_start_game()
	await _ticks(12)
	player.set_physics_process(false)
	for end in [[-28.23, 0.66, -32.67, 0.06], [-18.65, 0.0, -22.99, 0.65]]:
		var a := Vector3(CENTER.x, end[1], end[0])
		var b := Vector3(CENTER.x, end[3], end[2])
		_routes(a, b, OFFSETS)
		for signum in [-1, 1]:
			var shift := Vector3.RIGHT * (0.75 * float(signum))
			_routes(a - shift, b + shift, LANES)
	_routes(Vector3(43.54, 0.67, -28.4), Vector3(45.1, 0.05, -32.12), OFFSETS)
	# A missing rail would also pass a progress test. Push into each side
	# at the posts and at the half spans, including bicycle sprint speed.
	for station in range(-9, 10):
		var z := station * 0.6145
		var p := CENTER + Vector3(0, 0.148 + 0.614 * (1.0 - pow(z / 6.32, 2)), -z)
		for side in [-1, 1]:
			for speed in [6.0, 14.5, 20.0]:
				_containment(_floor_point(p), side, speed)
	print("Bridge %d/%d (252 approaches, 42 edge runs, 114 rail impacts)" % [checks - failed, checks])
	quit(1 if failed or checks != 408 else 0)


func _floor_point(p: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.375, p - Vector3.UP * 0.575, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	# Two rays graze the gap between the guard and planking. The capsule
	# must still have support after settling from the recorded route height.
	return hit.get("position", p)


func _routes(a: Vector3, b: Vector3, offsets: Array) -> void:
	for offset in offsets:
		var shift := Vector3.UP.cross(b - a).normalized() * float(offset)
		var start := _floor_point(a + shift)
		var end := _floor_point(b + shift)
		for speed in [2.0, 6.0, 20.0]:
			_cross(start, end, speed)
			_cross(end, start, speed)


func _settle(p: Vector3, speed: float) -> void:
	player.ground.reset()
	player.velocity = Vector3.ZERO
	player.position = p + Vector3.UP * 0.03
	player.gait.speed = 0.0
	for frame in 12:
		player.ground.move(player, Vector3.ZERO, DT, player.gait, true)
	player.gait.speed = speed


func _cross(a: Vector3, b: Vector3, speed: float) -> void:
	_settle(a, speed)
	var path := (b - a).slide(Vector3.UP)
	var heading := path.normalized()
	var clear := false
	if not player.is_on_floor():
		_check(false, "No capsule support at %s" % a)
		return
	for frame in 180:
		var prev := player.position
		player.ground.move(player, heading * speed, DT, player.gait, true)
		if not player.is_on_floor() or (player.position - prev).dot(heading) < 0.22 * speed * DT:
			break
		if (player.position - a).dot(heading) >= path.length() - 0.002:
			clear = true
			break
	_check(clear, "Bridge %s to %s at %s m/s, stopped at %s" % [a, b, speed, player.position])


func _width(k: int) -> float:
	return 1.192 + 0.704 * pow(sin(minf(1.0, k / 4.0) * PI / 2.0), 2)


func _containment(a: Vector3, side: int, speed: float) -> void:
	_settle(a, speed)
	for frame in 60:
		player.ground.move(player, Vector3.RIGHT * side * speed, DT, player.gait, true)
	var k := absf(player.position.z - CENTER.z) / 1.229
	var post := floori(k)
	var edge := lerpf(_width(post), _width(post + 1), k - post)
	var gap := edge - side * (player.position.x - CENTER.x)
	_check(gap >= 0.25 and gap < 0.36, "Rail at %s, %s m/s, inset %s" % [player.position, speed, gap])
