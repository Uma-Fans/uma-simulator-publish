## Walk every guided approach from the actual courtyard spawn. No shuttle or position overrides.
extends "res://tools/backend/career/field_driver.gd"

const Approach := preload("res://game/main/career/workouts/exercises/approach.gd")


func _run() -> void:
	var game := _start_game()
	await _ticks(8)
	var sessions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://backend/target/field-drills.json"))
	for sport: String in ["Sprint","Study","Swimming","Football","Cycling"]:
		_tap(KEY_R)
		await _ticks(10)
		var workout := Workout.new()
		game.add_child(workout)
		workout.prepare(player,sessions[sport],[])
		await _ticks(4)
		var e := workout.exercise
		_check(e.guiding,"guidance from courtyard to " + sport)
		workout.toggle_guide()
		await _ticks(2)
		_check(not e.guiding,"direct bearing available")
		workout.toggle_guide()
		await _ticks(2)
		var end: Vector2 = Approach.PATHS[sport][-1]
		var travelled := await _follow_guide(e)
		var pos := Vector2(player.position.x,player.position.z)
		_check(pos.distance_to(end) < 5.0,"reached " + sport + " on foot")
		_check(travelled > 36 and e.index == 0 and not e.active,"travel earns no grade")
		workout.release()
		await _ticks(2)
	print("Approaches: %d/%d passed." % [checks-failed,checks])
	quit(int(failed>0))
