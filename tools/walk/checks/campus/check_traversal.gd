# Run with --headless --fixed-fps 60. Distances are measured on the packed map.
extends "res://tools/walk/walk_driver.gd"

const ROUTES := {
	"garden": [Vector3(4.6, .04, -67), Vector3(8, 0, -67)],
	"garden diagonal": [Vector3(4.6, .04, -67), Vector3(8, 0, -63.6)],
	"fountain bed": [Vector3(24.5, .04, -87), Vector3(24.5, 0, -82)],
	"street": [Vector3(4.6, .04, -23), Vector3(9.5, .04, -23)],
	"street diagonal": [Vector3(4.6, .04, -23), Vector3(9.5, .04, -18.1)],
	"school": [Vector3(-1.4, .10, -120), Vector3(-1.4, 2.395, -126.65)],
	"upper stair": [Vector3(1.36, 6.945, -126.48), Vector3(1.36, 9.22, -120.48)],
	"gallery": [Vector3(55, .13, -115.24), Vector3(48.05, 2.395, -115.24)],
	"west washroom": [Vector3(-55, .13, -110), Vector3(-51.95, .13, -110)],
	"east washroom": [Vector3(55, .13, -110), Vector3(51.95, .13, -110)],
	"café stair": [Vector3(-23.858, .129, -138.21), Vector3(-23.858, 2.395, -142.35)],
	"café return": [Vector3(-22.176, 2.395, -142.35), Vector3(-22.176, 4.679, -138.21)],
	"rehearsal south": [Vector3(-45, .036, -159), Vector3(-45, .049, -166)],
	"rehearsal north": [Vector3(-45, .036, -183.5), Vector3(-45, .049, -178)],
	"patisserie": [Vector3(-54.9, .132, -147.27), Vector3(-51, .129, -147.27)],
	"pool": [Vector3(144, .034, -29), Vector3(144, 1.66, -42)],
	"viewing deck": [Vector3(7, .042, -192), Vector3(7, 3.2, -205.17)],
	"residence entrance": [Vector3(-19, .058, 44), Vector3(-11.56, .482, 44)],
	"front stair": [Vector3(-4.38, .482, 43.383), Vector3(-10.127, 2.2, 43.383)],
	"front landing": [Vector3(-10.127, 2.2, 43.383), Vector3(-10.127, 2.2, 44.617)],
	"rear stair": [Vector3(22.906, .45, 38.554), Vector3(27.04, 2.2, 38.554)],
	"canteen": [Vector3(44, .088, -63), Vector3(50.22, .10, -63)],
	"lecture row": [Vector3(-33.42, .131, -148.6), Vector3(-33.42, .131, -157.4)],
	"west lounge": [Vector3(-48.51, 4.679, -119.415), Vector3(-51.03, 4.679, -119.415)],
	"coach aisle": [Vector3(-33.25, 1.068, 7.565), Vector3(-42.25, 1.068, 7.565)],
	"north flower bed": [Vector3(37.5, 0, -148.24), Vector3(39.5, .031, -148.24)],
	"west flower bed": [Vector3(-73.5, 0, -49.26), Vector3(-71.5, 0, -49.26)],
	"east flower bed": [Vector3(73.5, 0, -49.26), Vector3(71.5, 0, -49.26)],
	"gym": [Vector3(92.91, .049, -43), Vector3(92.91, 3.75, -36.7)],
}
var peak_stall := 0
var peak_error := 0.0
var courses := 0


func _run() -> void:
	var doors := _start_game().get_node("Doors")
	await _ticks(6)
	_check_barriers()
	_check_landings()
	for rate in [2.0, 6.0]:
		for label in ROUTES:
			var route: Array = ROUTES[label]
			await _traverse(label + " outbound", route[0], route[1], rate)
			await _traverse(label + " return", route[1], route[0], rate)
	for door in doors.doors:
		if door.kind == "kitchen" and not door.want_open:
			doors.toggle(door)
	await _ticks(72)
	for rate in [2.0, 6.0]:
		await _traverse("open kitchen", Vector3(54.86, .393, -68.233), Vector3(56.26, .393, -68.233), rate)
		await _traverse("east kerb", Vector3(253, .013, 22.43), Vector3(255, .155, 22.43), rate)
		for at: Vector3 in [Vector3(121, .048, -141.5), Vector3(126, .048, -142.5)]:
			await _traverse("theatre paving", at, at + Vector3(.55, -.012, -.55), rate)
		for side in [-1, 1]:
			for end in [-1, 1]:
				var entry := Vector3(44.33 + side * 1.60, .059, -25.633 + end * 7.16)
				var deck := Vector3(44.33 + side * .45, .21, -25.633 + end * 6.01)
				await _traverse("bridge approach", entry, deck, rate)
			for level in 3:
				for z: float in [-104.63, -110, -125.95, -136.61, -147.27]:
					var inner := Vector3(side * 52.83, .12 + level * 4.55, z)
					var outer := Vector3(side * 55, inner.y, z)
					await _traverse("wing exit " + str(inner), inner, outer, rate)
					await _traverse("wing entry " + str(outer), outer, inner, rate)
	await _check_camera(Vector3(-10.127, 2.2, 43.67), -.88, PI, .828)
	await _check_camera(Vector3(-10.127, 2.2, 44.33), -.88, 0, .828)
	await _check_camera(Vector3(-23.858, 2.395, -142.351), .35, -PI / 2, .746)
	await _check_camera(Vector3(-14.858, 2.395, -154.951), .35, -PI / 2, .746)
	print("Traversal %d/%d checks over %d courses. Worst stall %d ticks, endpoint error %.3f m." %
			[checks - failed, checks, courses, peak_stall, peak_error])
	quit(1 if failed else 0)


# A visible handrail may be too thin for collision export. Push the actual
# capsule through the former gaps, then check that it can still back out.
func _check_landings() -> void:
	player.set_physics_process(false)
	for side in [-1, 1]:
		_guard(Vector3(side * 46.4, 9.22, -114.247), Vector3.RIGHT * side)
	for i in 4:
		_guard(Vector3(-148.20335, 3.729, -77.90277 - i * 21), Vector3.FORWARD.rotated(Vector3.UP, PI / 5))
	for z: float in [-101.644, -124.644, -146.644]:
		_guard(Vector3(-104, 3.729, z), Vector3.FORWARD)
	player.reset_position()
	player.set_physics_process(true)


func _guard(start: Vector3, heading: Vector3) -> void:
	player.reset_position()
	player.position = start + Vector3.UP * .03
	var dt := 1.0 / Engine.physics_ticks_per_second
	for i in 12:
		player.ground.move(player, Vector3.ZERO, dt, player.gait, true)
	_check(player.is_on_floor() and player.position.distance_to(start) < .04, "guard start " + str(start))
	for i in 22:
		player.ground.move(player, heading * 6, dt, player.gait, true)
	var stop := player.position
	var advance := (stop - start).dot(heading)
	_check(player.is_on_floor() and absf(stop.y - start.y) < .04 and advance > .05 and advance < 1,
			"landing guard from %s stopped at %s" % [start, stop])
	for i in 4:
		player.ground.move(player, -heading * 6, dt, player.gait, true)
	_check((stop - player.position).dot(heading) > .32, "trapped at guard " + str(stop))


func _check_barriers() -> void:
	# Probe the actual packed collision between the treads and handrails.
	for side in [-1, 1]:
		for level in 3:
			var wall := Vector3(side * 46.4, 1.4 + 4.55 * level, -112.30)
			_contact(wall, Vector3.FORWARD, "washroom backing")
			var post := Vector3(-10.112, 2.7 + 3.5 * level, 44 + side * 1.158)
			_contact(post, Vector3.FORWARD * side, "residence landing")
	_contact(Vector3(0.42, 9.94, -127.56), Vector3.FORWARD, "upper gallery guard")
	_contact(Vector3(-23.112, 1.4, -139.7225), Vector3.LEFT, "café baluster")
	_contact(Vector3(144, 1.66, -36), Vector3.UP, "pool entrance")
	var stump := Vector3(-32.75, .339, -75.71)
	_contact(stump, Vector3.UP, "hollow bottom", .7)
	for i in 8:
		var radial := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8)
		_contact(stump + radial * .36 + Vector3.UP * .497, Vector3.UP, "cut rim")
		_contact(stump + radial * .21 + Vector3.UP * .3, -radial, "inner bark", .13)


func _contact(at: Vector3, normal: Vector3, label: String, reach := .3) -> void:
	var ray := PhysicsRayQueryParameters3D.create(at + normal * reach, at - normal * reach, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not hit.is_empty() and hit.position.distance_to(at) < .04,
			"%s expected near %s, got %s" % [label, at, hit.get("position")])


func _check_camera(at: Vector3, pitch: float, yaw: float, rail_distance: float) -> void:
	# A thin rail can stop the runner while the camera still passes through it.
	var arm := player.get_node("Orbit") as SpringArm3D
	player.position = at + Vector3.UP * .024
	player.velocity = Vector3.ZERO
	arm.rotation = Vector3(pitch, yaw, 0)
	await _ticks(14)
	_near(at, "Stair camera start")
	var offset := (arm.get_node("Camera") as Camera3D).global_position - at
	var clearance := rail_distance - Vector2(offset.x, offset.z).length()
	_check(clearance > .06 and clearance < .29 and arm.get_hit_length() > .43,
			"Stair camera at %s has %.3f m clearance to rail" % [at, clearance])


func _traverse(label: String, start: Vector3, target: Vector3, rate: float) -> void:
	courses += 1
	var path := target - start
	path.y = 0
	var direction := path.normalized()
	var keys: Array[Key] = []
	if path.x != 0:
		keys.append(KEY_D if path.x > 0 else KEY_A)
	if path.z != 0:
		keys.append(KEY_S if path.z > 0 else KEY_W)
	if rate == 6.0:
		keys.append(KEY_SHIFT)
	player.position = start + Vector3.UP * .03
	player.velocity = Vector3.ZERO
	await _ticks(11)
	var run := "%s at %.0f m/s" % [label, rate]
	_check(player.is_on_floor() and player.position.distance_to(start) < .08,
			"%s starts off course at %s, expected %s" % [run, player.position, start])
	for key in keys:
		_key(key, true)
	var stride := rate / Engine.physics_ticks_per_second
	var stalled := 0
	var longest := 0
	for tick in roundi(path.length() / stride):
		var before := player.position
		await physics_frame
		var progress := (player.position - before).dot(direction)
		stalled = stalled + 1 if progress < stride * .22 else 0
		longest = maxi(longest, stalled)
	for key in keys:
		_key(key, false)
	var error := player.position.distance_to(target)
	peak_error = maxf(peak_error, error)
	peak_stall = maxi(peak_stall, longest)
	_check(longest < 3, "%s stalled for %d consecutive ticks" % [run, longest])
	_check(error < .25, "%s ended at %s, expected %s (%.3f m)" % [run, player.position, target, error])
