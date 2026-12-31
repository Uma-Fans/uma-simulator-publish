# Run against the playable campus with --headless --fixed-fps 60.
extends "res://tools/walk/checks/campus/check_speed.gd"

const THEATRE := Vector3(106, 0, -119)
var treads := 0
var crossings := 0


func _run() -> void:
	_start_game()
	await _ticks(9)
	player.set_physics_process(false)
	# sports/theatre.py compresses one axis of the fan after making the
	# steps. Preserve that scale when locating treads, even on the end aisles.
	for aisle in range(-3, 4):
		var angle := .39 * aisle
		var radial := Vector3(cos(angle), 0, -.695 * sin(angle))
		_treads(aisle, radial)
		for offset: float in [-.16, 0, .16]:
			var origin := THEATRE + Vector3.UP.cross(radial).normalized() * offset
			var bottom := origin + radial * 42.21 + Vector3.UP * .042
			var top := origin + radial * 53.39 + Vector3.UP * 3.72
			var label := "theatre aisle %d at %+.2f m" % [aisle, offset]
			for rate: float in [2, 6]:
				_flight(label, bottom, top, rate)
				_flight(label, top, bottom, rate)

	# The short treads can trigger the fall animation at walking speed
	# even when the capsule arrives on time and at the right height.
	for label in ["rear stair", "café stair"]:
		var route: Array = ROUTES[label]
		_flight(label, route[1], route[0], 2)
	_flight("west pavilion", Vector3(-104, 3.729, -106.13), Vector3(-104, .249, -99.882), 2)
	# The offset lane catches a steeper rear nosing. On the gym's last
	# step the capsule is still supported over a 30 cm drop at its centre.
	var rear: Array = ROUTES["rear stair"]
	var shift := Vector3.BACK * .16
	_flight("rear stair offset", rear[1] + shift, rear[0] + shift, 2)
	_flight("gym gallery", Vector3(92.913, 3.745, -36.65), Vector3(92.913, .049, -43.5), 6)
	for offset: float in [-.16, 0, .16]:
		for pace: float in [2, 6]:
			_rehearsal(offset, pace, false)
			_rehearsal(offset, pace, true)
	print("Stair flights %d/%d checks, %d treads, %d crossings, worst endpoint error %.3f m" %
			[checks - failed, checks, treads, crossings, peak_error])
	quit(1 if failed else 0)


func _rehearsal(offset: float, pace: float, descending: bool) -> void:
	# Walk through both turns without resetting at the new centre posts.
	var west := -45.848 + offset
	var east := -44.152 - offset
	var back := -173.6 + offset
	var path := PackedVector3Array([
		Vector3(west, .049, -168), Vector3(west, 2.214, back), Vector3(east, 2.214, back),
		Vector3(east, 4.357, -168), Vector3(west, 4.357, -168),
		Vector3(west, 6.448, back), Vector3(east, 6.448, back), Vector3(east, 8.514, -168),
	])
	if descending:
		path.reverse()
	player.reset_position()
	player.position = path[0] + Vector3.UP * .03
	for i in 12:
		player.ground.move(player, Vector3.ZERO, DT, player.gait, true)
	for i in range(1, path.size()):
		var leg := (path[i] - path[i - 1]).slide(Vector3.UP)
		var remaining := leg.length()
		var supported := true
		while remaining > .0001:
			var distance := minf(pace * DT, remaining)
			player.ground.move(player, leg.normalized() * (distance / DT), DT, player.gait, true)
			supported = supported and player.is_on_floor()
			remaining -= distance
		var error := player.position.distance_to(path[i])
		peak_error = maxf(peak_error, error)
		_check(supported and error < .10, "rehearsal at %.1f m/s expected %s, got %s, supported %s" %
				[pace, path[i], player.position, supported])
	crossings += 1


func _treads(aisle: int, radial: Vector3) -> void:
	var space := player.get_world_3d().direct_space_state
	for step in 24:
		treads += 1
		var at := THEATRE + radial * (42.8 + .459 * (step + .5)) + Vector3.UP * (.155 * (step + 1))
		var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * .1, at - Vector3.UP * .1, 1)
		var hit := space.intersect_ray(ray)
		_check(not hit.is_empty() and hit.normal.y > .99 and absf(hit.position.y - at.y) < .005,
				"theatre aisle %d tread %d expected %s, got %s" % [aisle, step + 1, at, hit.get("position")])


func _flight(label: String, start: Vector3, end: Vector3, rate: float) -> void:
	crossings += 1
	lost = 0
	peak_stall = 0
	_cross(label, start, end, rate)
	_check(lost == 0 and peak_stall == 0, "%s from %s at %.1f m/s, unsupported %d ticks, stalled %d" %
			[label, start, rate, lost, peak_stall])
