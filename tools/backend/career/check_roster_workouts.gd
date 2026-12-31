## Full local models only. Drive each of the 39 starting profiles and save the resulting
## samples for services.training.CheckFieldTraces. No career or grade is written here.
extends "res://tools/backend/career/field_driver.gd"

const Cycle := preload("res://game/main/activities/cycling/cycle.gd")


func _run() -> void:
	var game := _start_game()
	await _ticks(8)
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://backend/target/profile-list.json"))
	var sessions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://backend/target/field-drills.json"))
	var traces := {}
	var rack: Dictionary[Cycle,Transform3D] = {}
	for bike in player.activity.equipment_index.bikes:
		if not bike.stationary:
			rack[bike] = bike.source.global_transform
	for profile: Dictionary in catalog.profiles:
		var index: int = player.roster.find(profile.slug)
		if index < 0:
			_check(false,"Missing local model: " + profile.slug)
			continue
		player.select_character(index)
		var workouts := {}
		var before := failed
		for kind: String in ["Sprint","Swimming","Cycling","Football","Study"]:
			player.reset_position()
			await _ticks(7)
			var field := Workout.new()
			game.add_child(field)
			field.prepare(player,sessions[kind],[])
			var samples := []
			var e := field.exercise
			e.completed.connect(func(s: Dictionary) -> void: samples.append(s))
			field.travel()
			await _ticks(8)
			match kind:
				"Sprint": await _sprint(e)
				"Swimming": await _swim(e)
				"Cycling": await _ride(e)
				"Football": await _shoot(e)
				"Study":
					for i in 5:
						await _read(e,(i+index)%3)
						if e.index != i+1:
							break
			workouts[kind] = samples
			_check(samples.size() == 5, "%s completes %s" % [profile.slug,kind])
			field.release()
			player.reset_position()
			if kind == "Cycling":
				# Restore the shared test rack so the next rider has the same starting line.
				for bike: Cycle in rack:
					if not bike.racked:
						bike.racked = true
						bike.source.global_transform = rack[bike]
						if bike.collider:
							bike.collider.global_transform = rack[bike]
			await _ticks(2)
		traces[profile.slug] = workouts
		print(profile.slug,": ",failed-before," failures")
	var out := FileAccess.open("res://backend/target/field-traces.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(traces))
	out.close()
	print("Roster training: %d/%d passed." % [checks-failed,checks])
	quit(int(failed>0))
