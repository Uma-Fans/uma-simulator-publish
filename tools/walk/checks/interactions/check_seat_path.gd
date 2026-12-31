# Run with --headless --fixed-fps 60 against the packed campus.
extends "res://tools/walk/walk_driver.gd"

const SeatPath := preload("res://game/main/activities/furniture/seat_path.gd")
const FurnitureIndex := preload("res://game/main/activities/furniture/furniture_index.gd")

var furniture: FurnitureIndex
var space: PhysicsDirectSpaceState3D
var clearance := PhysicsShapeQueryParameters3D.new()
var capsule: CollisionShape3D


func _run() -> void:
	_start_game()
	await _ticks(6)
	player.set_physics_process(false)
	furniture = player.activity.furniture_index
	space = player.get_world_3d().direct_space_state
	capsule = player.get_node("Capsule")
	clearance.shape = capsule.shape
	clearance.collision_mask = player.collision_mask
	_survey()
	_desk()
	await _bench()
	print("Seat paths %d/%d checks passed" % [checks - failed, checks])
	quit(1 if failed else 0)


# Keep clearance and prompt selection separate. A valid route can start
# behind a nearer seat that wins the prompt, even on the same shared mesh.
func _find_route(spot: Dictionary, require_prompt := true, diagonal := false) -> Dictionary:
	# The grandstand's narrow terraces have a standing strip at the front.
	# The 30-degree sweep can miss the aisle between a window seat and
	# the previous row. Retest from the same radius at 6-degree intervals.
	for distance in ([.94] if diagonal else [.75, .50, .94, 1.14, .38, .66]):
		var directions := 36 if distance == .66 else 12
		if diagonal:
			directions = 60
		for index in directions:
			var aim: Vector3 = spot.forward.rotated(Vector3.UP, index * TAU / directions)
			var p: Vector3 = spot.point - aim * distance
			p.y = spot.floor
			var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * .32, p - Vector3.UP * .22, player.collision_mask)
			var hit := space.intersect_ray(ray)
			if not hit or absf(hit.position.y - spot.floor) > .18:
				continue
			player.global_position = hit.position
			clearance.transform = capsule.global_transform.translated(.03 * Vector3.UP)
			if not space.intersect_shape(clearance, 1).is_empty():
				continue
			if not require_prompt:
				var route := SeatPath.plan(player, spot)
				if route:
					return route
				continue
			var prompt := furniture.nearest(player, aim)
			if prompt.get("slot") == spot.slot and prompt.kind == spot.kind:
				return prompt.route
	return {}


# Start on the same aisle centreline as the traversal test. The standing
# capsule can fit between two rows even when the aisle end is blocked.
func _from_coach_aisle() -> bool:
	var motion := Vector3.BACK * (player.global_position.z - 7.565)
	clearance.transform = capsule.global_transform.translated(.03 * Vector3.UP - motion)
	if not space.intersect_shape(clearance, 1).is_empty():
		return false
	clearance.motion = motion
	var sweep := space.cast_motion(clearance)
	clearance.motion = Vector3.ZERO
	return sweep[0] == 1.0


func _survey() -> void:
	var total := 0
	var reached := 0
	var selected := 0
	var pulled := 0
	var scooted := 0
	var diagonal := 0
	var rows := {"Raked back": 0, "Settee": 0, "Vocal ensemble": 0, "Coach": 0, "Driver": 0}
	var groups := {"classroom": 0, "bench": 0, "library": 0, "dining": 0, "meal": 0}
	for spot in furniture.spots:
		if spot.kind not in ["sit", "eat"]:
			continue
		total += 1
		var label: String = spot.host.mesh.resource_name.get_basename()
		var route := _find_route(spot)
		if not route and label.begins_with("Coach"):
			route = _find_route(spot, true, true)
			if route:
				diagonal += 1
				_check(_from_coach_aisle(), "clear approach from aisle at %s" % spot.point)
		if route:
			selected += 1
		else:
			_check(spot.kind != "eat", "exact meal at %s" % spot.point)
			route = _find_route(spot, false)
			if not route:
				continue
		reached += 1
		for family in rows:
			if label.begins_with(family):
				rows[family] += 1
		if label.ends_with("Bentwood chair"):
			groups.classroom += 1
		if label.begins_with("Oak slats"):
			groups.bench += 1
		if label.begins_with("Reader’s chair"):
			groups.library += 1
		if label.begins_with("Seat ") or label.begins_with("Ash chair") or label.begins_with("Salon") or label.begins_with("Counter"):
			groups.dining += 1
		if spot.kind == "eat":
			groups.meal += 1
		if route.scoot:
			scooted += 1
		_check(SeatPath.at(route, 0).distance_to(player.global_position) < .001
				and SeatPath.at(route, 1).distance_to(route.path[-1]) < .001,
				"continuous departure and return at %s" % spot.point)
		if not route.pull.is_zero_approx():
			pulled += 1
			_check(_moving_gap(spot, route) >= .125, "clear of pulled chair at %s" % spot.point)
	print("Routes %d/%d, selected %d, pulled %d, side entries %d, " % [reached, total, selected, pulled, scooted], groups)
	print("Additional oblique coach prompts: ", diagonal)
	_check(rows == {"Raked back": 100, "Settee": 48, "Vocal ensemble": 27, "Coach": 29, "Driver": 1},
			"lecture rows, lounge, choir and coach %s" % [rows])
	_check(total >= 3774 and reached == total and selected == total, "every seat has an exact prompt and route")
	_check(groups.classroom == 360 and groups.bench == 108 and groups.library == 192,
			"all classroom, oak bench and reading room places")
	_check(groups.dining == 280 and groups.meal == 97, "all dining seats and meal prompts")


# Compare points against the rendered chair, independently of its physics
# representation. Sample in reverse at least 60 times per metre.
func _moving_gap(spot: Dictionary, route: Dictionary) -> float:
	var host: MeshInstance3D = spot.host
	var frame := Transform3D(Basis.looking_at(-route.forward), spot.point).affine_inverse()
	var bounds := (frame * host.global_transform) * host.get_aabb()
	var gap := INF
	var steps := maxi(60, ceili(route.length * 60))
	for i in range(steps + 1):
		var t := 1.0 - float(i) / steps
		var amount := smoothstep(route.pull_at.x, route.pull_at.y, t)
		var local: Vector3 = frame * (SeatPath.at(route, t) - route.pull * amount)
		var nearest := local.clamp(bounds.position, bounds.end)
		gap = minf(gap, (local - nearest).slide(Vector3.UP).length())
	return gap


func _place(point: Vector3) -> Dictionary:
	for spot in furniture.spots:
		if spot.point.distance_to(point) < .01 and spot.kind == "sit":
			return spot
	_check(false, "missing test seat at %s" % point)
	return {}


func _desk() -> void:
	var desk := _place(Vector3(-16.19424, .564, -123.4204))
	if not desk:
		return
	var host: MeshInstance3D = desk.host
	_check(host.get_node_or_null("ChairClearance") is StaticBody3D, "bentwood chair has collision")
	for side: float in [-1.0, 0.0, 1.0]:
		var aim: Vector3 = desk.forward.rotated(Vector3.UP, side * PI / 2)
		player.global_position = desk.point - aim * .75
		player.global_position.y = desk.floor
		var route := SeatPath.plan(player, desk)
		_check(not route.is_empty(), "desk approach from %s" % player.global_position)
		if not route:
			continue
		_check(route.front < .20 and route.pull.dot(desk.forward) < -.33, "pull clear of the desktop")
		_check(_moving_gap(desk, route) >= .13, "backrest clears the player both ways")
		if side == 0.0:
			_check(route.path.size() >= 4 and route.pull_at.x > .25, "round the rear corner before pulling")
		else:
			_check(route.side == -side, "use the near side")


func _bench() -> void:
	var bench := _place(Vector3(5.56, .52, -68.3))
	if not bench:
		return
	for side: float in [-1.0, 1.0]:
		player.global_position = Vector3(5.56 + .8 * side, .105, -68.3)
		var route := SeatPath.plan(player, bench)
		_check(not route.is_empty() and route.forward.x * side > .99 and route.pull.is_zero_approx(),
				"face toward the approach side on a backless bench")
	# A low obstruction blocks the path even when the eye ray passes above it.
	var barrier := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.035, .78, 4)
	var part := CollisionShape3D.new()
	part.shape = box
	barrier.add_child(part)
	barrier.position = Vector3(6.12, .39, -68.3)
	root.add_child(barrier)
	await physics_frame
	_check(SeatPath.plan(player, bench).is_empty(), "no walk through a low rail")
	barrier.queue_free()
