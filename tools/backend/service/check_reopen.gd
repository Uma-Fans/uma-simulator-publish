## Run only against the disposable current fixture supplied by test_reopen.py.
extends "res://tools/backend/career/field_driver.gd"

const Season := preload("res://game/main/career/state/season.gd")
const Venue := preload("res://game/main/career/workouts/venue_binding.gd")
const KINDS := ["Sprint","Swimming","Cycling","Football","Study"]
var season := Season.new()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not FileAccess.file_exists(args[0].path_join("reopen-test-only")):
		return _abort("Missing isolated reopen fixture")
	var game := _start_game()
	game.get_node("HUD").hide()
	root.add_child(season)
	season.save_root = args[0]
	await _ticks(8)
	if not await season.connect_local() or season.slots.size() != 7:
		return _abort("Reopen login " + season.last_error)
	var ids := {}
	for slot in season.slots:
		if not await season.resume(slot.careerId):
			return _abort(season.last_error)
		var v := season.snapshot.view
		_check(v.turn == 1 and v.runners.size() == 37,"saved turn and roster")
		if v.status == "Racing":
			_check(v.race.courseId == 10301 and v.race.tick == 0,"pending race untouched")
			continue
		var session := v.session
		_check(session.layoutVersion == 1,"saved layout")
		if session.mode == "Automatic":
			_check(session.progress == 0 and session.targets.is_empty(),"automatic reservation")
			if not await season.complete():
				return _abort("Automatic " + season.last_error)
			continue
		_check(session.progress == 1 and session.grades == ([0.0] if session.activity == "Study" else [1.0]),
				"original grade " + session.activity)
		_check(Venue.for_session(session) == Venue.CURRENT,"resolve saved layout " + session.activity)
		ids[session.activity] = slot.careerId
	for kind: String in KINDS:
		if not ids.has(kind) or not await season.resume(ids[kind]):
			return _abort("Missing prior session " + kind)
		var session := season.snapshot.view.session
		player.reset_position()
		await _ticks(8)
		var workout := Workout.new()
		game.add_child(workout)
		workout.prepare_session(player, session, {})
		var exercise := workout.exercise
		var samples := []
		exercise.completed.connect(func(sample: Dictionary) -> void: samples.append(sample))
		workout.travel()
		await _ticks(8)
		match kind:
			"Sprint": await _sprint(exercise)
			"Swimming": await _swim(exercise)
			"Cycling": await _ride(exercise)
			"Football": await _shoot(exercise)
			"Study":
				for index in range(1,5):
					await _read(exercise,index%3)
		workout.release()
		await _ticks(4)
		if samples.size() != 4:
			return _abort("%s completed %d of 4 remaining sections" % [kind,samples.size()])
		for sample: Dictionary in samples:
			if not await season.confirm_checkpoint(Season.Sample.new(sample)):
				return _abort(kind + " checkpoint " + season.last_error)
		if not await season.complete() or season.snapshot.view.turn != 2 or season.snapshot.view.latest.actions.size() != 37:
			return _abort(kind + " settlement " + season.last_error)
		print("Resumed ",kind," on campus, completed 4 remaining sections and settled one turn")
	var pid := season.local.child_pid
	season.local.stop()
	var end := Time.get_ticks_msec()+9000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < end:
		await process_frame
	_check(not OS.is_process_running(pid),"local server closed before reopening")
	print("Schema 7 reopen on campus passed ",checks-failed,"/",checks)
	quit(1 if failed else 0)


func _abort(detail: String) -> void:
	push_error(detail)
	season.local.stop()
	quit(1)
