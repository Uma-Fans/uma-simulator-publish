# Run on the playable campus at --fixed-fps 60. Check the grips themselves
# from both sides, then drive the player into the spans between posts.
extends "res://tools/walk/walk_driver.gd"

const DT := 1.0 / 60.0
var space: PhysicsDirectSpaceState3D
var spans := 0
var impacts := 0


func _run() -> void:
	var campus := _start_game().get_node("Campus").get_child(0)
	await _ticks(8)
	player.set_physics_process(false)
	space = player.get_world_3d().direct_space_state
	_track()
	_pool()
	_rehearsal()
	_gym()
	_clubs(campus)
	_theatre()
	for x: float in [4.187, 5.326]:
		# The sloping section over the boarding steps ends at the aisle clearance.
		_rail(Vector3(x - 38, 1.775, 7.26), Vector3(x - 38, 1.419, 6.693), .027)
	print("Stair rails %d/%d checks, %d grips, %d player impacts" % [checks - failed, checks, spans, impacts])
	quit(1 if failed or spans != 130 or impacts != 165 else 0)


func _track() -> void:
	for side: int in [-1, 1]:
		var x := -26. + side * 20.2
		for z: float in [-203.7, -206.6]:
			_rail(Vector3(x, 5.62, z), Vector3(x + 2.58 * side, 4.29, z), .034,
					Vector3.BACK if z > -205 else Vector3.FORWARD)
		_rail(Vector3(x - side * .08, 5.64, -206.7), Vector3(x - side * .08, 5.64, -207.77),
				.032, Vector3.RIGHT * side)
		_rail(Vector3(side * 3.07, 4.28, -209.65), Vector3(side * 3.07, 4.28, -213.88),
				.032, Vector3.RIGHT * side)
	for ends: Vector2 in [Vector2(-3, -4), Vector2(-48, -50.4), Vector2(3, 5.4)]:
		_rail(Vector3(ends.x, 4.28, -200.55), Vector3(ends.y, 4.28, -200.55), .032, Vector3.BACK)
	_rail(Vector3(-3, 4.28, -199.58), Vector3(3, 4.28, -199.58), .032, Vector3.BACK)


func _pool() -> void:
	for side: int in [-1, 1]:
		var x := 144. + side * 3.91
		_rail(Vector3(x, 1.171, -30.82), Vector3(x, 2.726, -34), .044, Vector3.RIGHT * side)
		for y: float in [5.962, 9.094]:
			if side < 0 and y < 6.:
				# The lower left guard now wraps around the side landing.
				var back := Vector3(132.64, 5.9625, -56.13)
				var front := Vector3(137.04, 5.9625, -56.13)
				_rail(back, back + Vector3.BACK * 1.36, .032, Vector3.LEFT)
				_rail(back, front, .032, Vector3.FORWARD)
				_rail(front, front + Vector3.BACK * .81, .032, Vector3.RIGHT)
				continue
			var start := Vector3(133.58, y, -54.3 + side * 1.02)
			# Approach from the clear deck beyond the central support.
			_rail(start, start + Vector3.RIGHT * 3.74, .032, Vector3.BACK * side, .8)
			_rail(start, start - Vector3.BACK * side * .6, .032, Vector3.LEFT)


func _rehearsal() -> void:
	# The centre pair joins at the stair nose. Walk across behind the return.
	var slabs := [1.129, 5.437, 9.594]
	for level in 2:
		var mid := 3.294 if level == 0 else 7.528
		_rail(Vector3(-46.581, mid, -174.21), Vector3(-43.419, mid, -174.21), .032, Vector3.FORWARD)
		_rail(Vector3(-45.125, mid, -173.02), Vector3(-44.875, mid, -173.02), .032, Vector3.BACK)
		for side: int in [-1, 1]:
			var x := -45. + side * 1.581
			var inner := -45. + side * .125
			var end: float = slabs[level + int(side > 0)]
			_rail(Vector3(x, end, -169.2), Vector3(x, mid, -173.02), .032, Vector3.RIGHT * side)
			_rail(Vector3(inner, end, -169.2), Vector3(inner, mid, -173.02), .032, Vector3.LEFT * side)
			_rail(Vector3(x, mid, -173.02), Vector3(x, mid, -174.21), .032, Vector3.RIGHT * side)
			var start := Vector3(-45. + side * 1.727, 5.436 + 4.157 * level, -169.307)
			_rail(start, start + Vector3.FORWARD * 5.011, .032, Vector3.LEFT * side)
			_rail(start, Vector3(x, start.y + .001, -169.2), .032)
	_rail(Vector3(-45.125, 5.437, -169.2), Vector3(-44.875, 5.437, -169.2), .032, Vector3.FORWARD)
	_rail(Vector3(-46.581, 9.594, -169.2), Vector3(-44.875, 9.594, -169.2), .032, Vector3.FORWARD)


func _gym() -> void:
	for side: int in [-1, 1]:
		var outer := Vector3(107. + side * 14.986, 4.824, -42.16)
		var inner := Vector3(107. + side * 13.197, 4.53, -42.168)
		var end := Vector3(107. + side * 13.175, 4.824, -45.27)
		_rail(outer, outer + Vector3.FORWARD * 3.113, .032, Vector3.LEFT * side)
		_rail(inner, inner + Vector3.FORWARD * 3.095, .032, Vector3.RIGHT * side)
		_rail(end, end + Vector3.RIGHT * side * 1.778, .032, Vector3.BACK)


func _clubs(campus: Node) -> void:
	for x: float in [-103.5045, -101.8215]:
		_rail(Vector3(x, 1.548, -80.946), Vector3(x, 4.826, -85.475), .042,
				Vector3.LEFT if x < -102 else Vector3.RIGHT)
	_rail(Vector3(-101.806, 4.82, -85.47), Vector3(-101.806, 4.82, -87.201), .038, Vector3.RIGHT)
	_rail(Vector3(-103.629, 4.82, -87.201), Vector3(-101.806, 4.82, -87.201), .038, Vector3.FORWARD)
	# The seven pavilion landings already have solid panels below the grip.
	for host in campus.get_children():
		if not str(host.get_meta("source_name", "")).begins_with("Pavilion and stair"):
			continue
		var corner := Vector3(-1, 4.789, .635)
		_rail(host.to_global(corner), host.to_global(corner + Vector3.RIGHT * 2), .038)
		for side: int in [-1, 1]:
			corner.x = side
			_rail(host.to_global(corner), host.to_global(corner + Vector3.FORWARD * 3.352), .038)


func _theatre() -> void:
	for block in range(-3, 3):
		var last := Vector3.ZERO
		for post in 9:
			var angle := block * .39 + .028 + (.39 - .056) * post / 8
			var grip := Vector3(106 + 53.6 * cos(angle), 4.68, -119 - .695 * 53.6 * sin(angle))
			if post:
				_rail(last, grip, .024)
			last = grip


func _rail(a: Vector3, b: Vector3, radius: float, heading := Vector3.ZERO, approach := .43) -> void:
	spans += 1
	var across := Vector3.UP.cross(b - a).normalized()
	var samples := [.32, .50, .68] if a.distance_to(b) < .3 else [.09, .43, .89]
	for fraction: float in samples:
		var at := a.lerp(b, fraction)
		for direction: Vector3 in [across, -across]:
			var ray := PhysicsRayQueryParameters3D.create(at + direction * .06, at - direction * .005, 1)
			var hit := space.intersect_ray(ray)
			_check(not hit.is_empty() and absf(hit.position.distance_to(at) - radius) < .012,
					"missing grip at %s from %s" % [at, direction])
	if not heading.is_zero_approx():
		for pace: float in [2, 6, 20]:
			_impact(a.lerp(b, approach), heading, pace)


func _impact(at: Vector3, heading: Vector3, pace: float) -> void:
	impacts += 1
	var near := at - heading * .49
	var ray := PhysicsRayQueryParameters3D.create(near + Vector3.DOWN * .55, near + Vector3.DOWN * 1.45, 1)
	var floor_hit := space.intersect_ray(ray)
	if floor_hit.is_empty():
		_check(false, "no approach floor by " + str(at))
		return
	player.reset_position()
	player.position = floor_hit.position + Vector3.UP * .04
	for i in 12:
		player.ground.move(player, Vector3.ZERO, DT, player.gait, true)
	var start := player.position
	_check(player.is_on_floor() and start.distance_to(floor_hit.position) < .14, "bad start at " + str(start))
	for i in ceili(1.2 / (pace * DT)):
		player.ground.move(player, heading * pace, DT, player.gait, true)
	var gap := (at - player.position).dot(heading)
	_check(gap > .24 and gap < .34 and player.is_on_floor() and absf(player.position.y - start.y) < .06,
			"rail %s at %.0f m/s, stopped at %s with %.3f m gap" % [at, pace, player.position, gap])
	for i in 2:
		player.ground.move(player, -heading * 6, DT, player.gait, true)
	_check((at - player.position).dot(heading) > gap + .16, "trapped at " + str(at))
