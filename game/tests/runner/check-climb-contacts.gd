extends "res://game/tests/runner/check-runner-movement.gd"

const Roster := preload("res://game/ui/character-roster.gd")
const LANDMARKS := ["Knee_L", "Knee_R", "Ankle_L", "Ankle_R", "Elbow_L", "Elbow_R", "Wrist_L", "Wrist_R"]

var _last: Array[Vector3] = []
var _max_step := 0.0
var _max_wrist_error := 0.0


func _run() -> void:
	var campus := CAMPUS.instantiate()
	campus.get_node("Residents").free()
	runner = campus.get_node("Player") as Runner
	root.add_child(campus)
	_wall_fixture(campus, Vector3(-3.4, 1.60, 10.0), Vector3(2.0, 3.2, 2.0))
	var paths := Roster.paths()
	if not OS.get_cmdline_user_args().has("--full"):
		paths = [runner.active_character_path]
	_check(not paths.is_empty(), "The climb contact check needs an installed display rig")
	for path in paths:
		if not runner.change_character(path) or runner.motion == null:
			_check(false, "Could not bind %s" % path)
			continue
		await _reverse_and_mantle()
		print("%s: max landmark step %.1f mm, wrist error %.1f mm" % [
			path.get_file(), _max_step * 1000.0, _max_wrist_error * 1000.0])
		_check(_max_step < 0.095, "Climbing limb snapped on %s" % path)
		_check(_max_wrist_error < 0.055, "Wrist slipped off wall on %s" % path)
	quit(1 if failed else 0)


func _reverse_and_mantle() -> void:
	await _recover(Vector3(-3.4, 0.08, 11.45))
	runner.facing.rotation.y = PI
	await _grab_face()
	await _ticks(20)
	_last.clear()
	_max_step = 0.0
	_max_wrist_error = 0.0
	await _travel(MOVE, 87)
	var phase := runner.motion._climb_clip_phase
	var held := _last.duplicate()
	await _travel(&"", 20)
	_check(is_equal_approx(phase, runner.motion._climb_clip_phase), "Paused climb kept playing")
	for index in held.size():
		_check(held[index].distance_to(_last[index]) < 0.005, "Paused %s drifted" % LANDMARKS[index])
	await _travel(&"move_back", 38)
	await _travel(&"move_right", 45)
	await _travel(&"move_left", 57)
	await _travel(MOVE, 250)
	_check(runner._wall == null and runner.position.y > 3.17, "Failed transfer to deck")


func _travel(direction: StringName, ticks: int) -> void:
	if direction:
		Input.action_press(direction)
	for tick in ticks:
		await physics_frame
		var wall := runner._wall
		if wall == null:
			break
		var points: Array[Vector3] = []
		for index in LANDMARKS.size():
			var point := _bone_in_metres(LANDMARKS[index])
			points.append(point)
			if not _last.is_empty():
				_max_step = maxf(_max_step, point.distance_to(_last[index]))
		_last = points
		if wall is Runner.WallClimb:
			var hands := wall.hands(runner)
			for side in 2:
				var wrist := runner.facing.to_global(points[6 + side])
				var target := hands[side] - Vector3.UP * 0.026
				_max_wrist_error = maxf(_max_wrist_error, wrist.distance_to(target))
	if direction:
		Input.action_release(direction)
