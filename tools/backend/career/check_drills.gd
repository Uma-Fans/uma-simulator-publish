extends "res://tools/backend/career/field_driver.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")

const Wire := preload("res://game/main/apis/wire.gd")

var _last_stride := {}
var _peak_turn := .0
var _peak_joint := ""


func _run() -> void:
	var game := _start_game()
	await _ticks(8)
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://backend/target/profile-list.json"))
	var sessions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://backend/target/field-drills.json"))
	var proxy := "--rigs" in OS.get_cmdline_user_args()
	var walk := "--walk" in OS.get_cmdline_user_args()
	if proxy:
		player.practice_model(4,"Test")
		_key(KEY_W,true)
		await _ticks(40)
		_key(KEY_W,false)
		_check(player.gait.pose.rig.get_bone_count() > 20 and player.gait.phase > 0.0,"articulated practice runner")
	var group := []
	for i in [100201,100301,101301]:
		var profile: Dictionary = catalog.profiles.filter(func(p: Dictionary) -> bool: return p.profileId == i)[0]
		if proxy:
			profile.slug = "missing-model-%d" % i
		group.append({"record":{"runnerId": group.size()+2}, "profile":profile})
	var prior := root.get_camera_3d()
	var trainee: Node3D = player.model
	game.get_node("HUD").hide()
	for kind: String in ["Sprint","Swimming","Cycling","Football","Study"]:
		if not walk:
			player.reset_position()
		await _ticks(48 if walk else 7)
		var workout := Workout.new()
		game.add_child(workout)
		var session: Dictionary = sessions[kind]
		session.participants = [1,2,3,4]
		workout.prepare(player,session,group)
		var samples := []
		var acknowledgements := []
		var pace_samples := []
		workout.exercise.achieved.connect(func() -> void:
			acknowledgements.append(workout.exercise.index))
		var e: Exercise = workout.exercise
		e.completed.connect(func(s: Dictionary) -> void:
			samples.append(s)
			if kind == "Sprint":
				for pacer in workout.partners.pacers:
					pace_samples.append([e.index, pacer.speed, absf(pacer._actor.position.x - player.position.x)])
			_check(Wire.accepts("DrillSample",s) and s.trace.size() >= 3 and s.trace.size() <= 48, "bounded " + kind))
		var before: Vector3 = player.position
		for key: Key in [KEY_A,KEY_D,KEY_S,KEY_1]:
			_tap(key)
		await _ticks(30)
		_check(e.index == 0 and player.position.distance_to(before) < .02,"idle keys cannot train")
		_check(player.visible and player.model == trainee and root.get_camera_3d() == prior,"real player and camera")
		if walk:
			await _ticks(4)
			await _follow_guide(e)
			_check((player.position - e.entrance).slide(Vector3.UP).length() < 1.5,"arrive on foot at " + kind)
		else:
			workout.travel()
		await _ticks(8)
		_check(workout.partners.actors.size() == 3,"three partners at " + kind)
		var home: Vector3
		var ball: RigidBody3D
		var monitor := _measure_sprint.bind(workout.partners.actors)
		match kind:
			"Sprint":
				_check(workout.partners.actors.all(func(a): return a.motion.waiting and a.gait.pose.shift.y < -.1),
					"partners take their marks")
				await _run_wide(e)
				physics_frame.connect(monitor)
				await _sprint(e)
			"Swimming": await _swim(e)
			"Cycling":
				_check(workout.partners.bikes.size() == 3,"three partners ride together")
				await _ride(e)
			"Football":
				ball = (e as Finishing).ball
				home = (e as Finishing)._home.origin
				await _shoot(e,true)
			"Study":
				var library := e as Library
				_check(workout.partners.books.size() == 3,"three partner books")
				for i in 5:
					await _read(library,(i + int(proxy))%3,i == 0)
					if library.index != i+1:
						break
		_check(samples.size() == 5,"complete all " + kind + " sections")
		if kind == "Study" and samples.size() == 5:
			_check_workout_language(e)
		print(kind, " ",samples.size()," sections at ", player.position, " ",e.headline)
		if kind == "Sprint" and samples.size() == 5:
			_check(samples[1].trace[-1].y > .49 and samples[3].trace[-1].y > .49,"jump both hurdles")
			print("Partner pace [section, m/s, gap] ", pace_samples)
			var finish := pace_samples.filter(func(row): return row[0] == 5)
			_check(finish.size() == 3 and finish.all(func(row): return row[1] >= 19 and row[2] < 3.0),
					"all three partners stay competitive")
			var cheers := {}
			var breath := {}
			for tick in 175:
				await physics_frame
				for partner in workout.partners.actors:
					if partner.gait.recovery > .43:
						breath[partner.runner_id] = true
					if partner.gait.speed < .1 and partner.gait.pose.joy > .7:
						cheers[partner.runner_id] = true
			_check(cheers.size() == 3 and breath.size() == 3, "all three stop, breathe and encourage")
		if kind == "Sprint":
			physics_frame.disconnect(monitor)
			print("Sprint group peak %.4f deg/tick on %s" % [_peak_turn, _peak_joint])
			_check(_last_stride.size() == 4 and _peak_turn > 0 and _peak_turn < 20,
					"four continuous poses through splits, hurdles and recovery")
		if kind == "Football" and samples.size() == 5:
			_check(1 not in acknowledgements and 2 in acknowledgements, "goal reaction excludes misses")
			_check(player.gait.reaction.kind == player.gait.Reaction.Kind.SUCCESS, "goal reaches trainee")
			await _ticks(18)
			_check(player.gait.pose.joy > .5, "goal response visible")
			_check(samples[0].trace[-1].x > -165 and samples[1].trace[-1].x <= -165.5, "miss then goal")
		if kind == "Swimming":
			_check(player.activity.pool.inside(player.position),"return in the pool")
		var borrowed := []
		for book in workout.partners.books:
			borrowed.append(book.source)
		workout.release()
		await _ticks(2)
		if is_instance_valid(ball):
			_check(ball.global_position.distance_to(home) < .03,"pitch ball returned")
		_check(player.activity.furniture_index.assigned_books.is_empty(),"no remaining shelf priority")
		_check(player.activity.kicking.practice_ball == null and not player.activity.pool.fast_stroke,"no control overrides")
		for copy in borrowed:
			_check(copy.available(),"partner volume returned")
		_check(root.get_camera_3d() == prior and player.visible,"preserve the player camera")
		# The next drill tests an already idle player. Let the full-speed
		# finish run out on the straight before sampling the next baseline.
		if walk and kind == "Sprint":
			for tick in 74:
				if player.velocity.is_zero_approx():
					break
				await physics_frame
			_check(player.velocity.is_zero_approx(), "stop on the runout")
		if walk and kind == "Swimming":
			_check(await _step_to(Vector3(144,.3,-45.43),.5,false,290),"reach pool edge")
			_tap(KEY_E)
			# A full stroke needs up to 15 recovery ticks before the
			# 48-tick climb. Stop as soon as control returns on deck.
			for tick in 66:
				await physics_frame
				if player.activity.mode == player.Mode.GROUND:
					break
			_check(player.activity.mode == player.Mode.GROUND,"climb out to leave for the next workout")
		if walk and kind == "Cycling":
			_tap(KEY_E)
			await _ticks(140)
			_check(player.activity.mode == player.Mode.GROUND,"park before leaving the circuit")
	print("Campus training: %d/%d passed." % [checks-failed,checks])
	quit(int(failed>0))


func _check_workout_language(e: Exercise) -> void:
	var previous := I18n.language()
	e.cue("career.workouts.answer", 2.1, "career.workouts.book.Wit")
	I18n.set_language("ja")
	_check(e.headline == "練習完了" and e.instruction == I18n.t("career.workouts.last_section")
			and e.feedback == I18n.t("career.workouts.answer", ["賢さ"]), "translate pending result and study answer")
	e.all_saved = true
	I18n.set_language("en")
	_check(e.instruction == "All sections saved" and e.feedback == I18n.t("career.workouts.answer", ["Wit"]),
			"translate saved result and study answer without advancing physics")
	e.cue("career.workouts.time", 1.25, 1.125)
	I18n.set_language(previous)
	_check(e.feedback == I18n.t("career.workouts.time", [1.125]), "reformat split after language change")


# Measure the actual course. Floor contacts can cause a brief change in
# effort that a constant-speed sampler on a flat surface will never see.
func _measure_sprint(partners: Array) -> void:
	for actor in [player] + partners:
		var rig: Skeleton3D = actor.gait.pose.rig
		if not rig:
			continue
		var prior: Array = _last_stride.get(rig, [])
		var next: Array[Quaternion] = []
		for i in rig.get_bone_count():
			var current := rig.get_bone_pose_rotation(i)
			next.append(current)
			if not prior.is_empty():
				var angle := rad_to_deg(current.angle_to(prior[i]))
				if angle > _peak_turn:
					_peak_turn = angle
					_peak_joint = "%s (%s)" % [rig.get_bone_name(i), actor.name]
		_last_stride[rig] = next


func _run_wide(e: Route) -> void:
	_check(await _step_to(Practice.START + Vector3.RIGHT*.55,.12),"walk across without arming")
	_check(not e.active and e.index == 0,"a casual crossing does not start the sprint")
	_check(await _step_to(Practice.START + Vector3.LEFT*.58,.12),"get behind the line")
	_tap(KEY_E)
	await _ticks(4)
	_key(KEY_W,true)
	_accelerate(true)
	await _ticks(26)
	_check(e.active and e.index == 0,"sprint started")
	_key(KEY_A,true)
	await _ticks(33)
	_key(KEY_W,false)
	_key(KEY_A,false)
	_accelerate(false)
	await _ticks(14)
	_check(not e.active and e.index == 0 and e.feedback == I18n.t("career.workouts.off_course"),"leaving the lane forfeits only the unfinished split")
