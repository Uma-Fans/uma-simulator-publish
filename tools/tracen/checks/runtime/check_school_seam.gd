# Packed campus, 60 Hz. Keep the original outdoor controls alongside the reading room.
extends "res://tools/walk/walk_driver.gd"

const DT := 1.0 / 60.0
const HALF_SPAN := 0.48
var stalls := 0
var unsupported := 0
var longest := 0
var lateral := 0.0


func _run() -> void:
	var game = _start_game()
	await _ticks(8)
	var manager = game.get_node("Doors")
	for door in manager.doors:
		if not door.want_open:
			manager.toggle(door)
	await _ticks(186)
	player.set_physics_process(false)
	for i in range(-11, 12):
		_routes(Vector3(i * 0.5, 0.118, -134), Vector3.FORWARD)
	for side in [-1, 1]:
		for x in [37.5, 38.5]:
			_routes(Vector3(side * x, 0.029, -134), Vector3.FORWARD)
		for i in range(1, 6):
			_routes(Vector3(side * 26, 0.035, i * 0.5), Vector3.RIGHT)
	print("School seam %d/%d (184 library, 32 paths, 80 crossings)" % [checks - failed, checks])
	print("Stalls %d, unsupported %d, longest %d frames, lateral %.4f m" % [
		stalls, unsupported, longest, lateral
	])
	quit(1 if failed or checks != 296 else 0)


func _floor_point(p: Vector3) -> Vector3:
	var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.375, p - Vector3.UP * 0.575, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	assert(not hit.is_empty(), "Missing floor at %s" % p)
	return hit.position


func _routes(center: Vector3, axis: Vector3) -> void:
	var a := _floor_point(center - HALF_SPAN * axis)
	var b := _floor_point(center + HALF_SPAN * axis)
	for speed in [2.0, 6.0, 14.5, 20.0]:
		_cross(a, b, speed)
		_cross(b, a, speed)


func _cross(a: Vector3, b: Vector3, speed: float) -> void:
	player.ground.reset()
	player.velocity = Vector3.ZERO
	player.position = a + Vector3.UP * 0.03
	player.gait.speed = 0.0
	for frame in 12:
		player.ground.move(player, Vector3.ZERO, DT, player.gait, true)
	var settled := player.is_on_floor() and player.position.distance_to(a) < 0.04
	player.gait.speed = speed
	var path := (b - a).slide(Vector3.UP)
	var axis := path.normalized()
	var cross_axis := Vector3.UP.cross(axis)
	var drift := 0.0
	var lost := 0
	var worst := 0
	var stalled := false
	var reached := false
	for frame in 180:
		var prev := player.position
		player.ground.move(player, axis * speed, DT, player.gait, true)
		stalled = stalled or (player.position - prev).dot(axis) < 0.22 * speed * DT
		lost = 0 if player.is_on_floor() else lost + 1
		worst = maxi(worst, lost)
		drift = maxf(drift, absf((player.position - a).dot(cross_axis)))
		if (player.position - a).dot(axis) >= path.length() - 0.002:
			reached = true
			break
	stalls += int(stalled)
	unsupported += int(worst > 0)
	longest = maxi(longest, worst)
	lateral = maxf(lateral, drift)
	_check(settled and reached and not stalled and worst == 0 and drift < 0.04,
		"%s to %s at %.1f m/s, settled %s, end %s, stalled %s, air %d, drift %.4f" %
		[a, b, speed, settled, player.position, stalled, worst, drift])
