extends SceneTree

# Measure the actual race screen's transform update with a slow client loop and a delayed TLS proxy.
const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const RaceExit := preload("res://game/main/apis/race_exit.gd")
const Season := preload("res://game/main/career/state/season.gd")
const RacePanel := preload("res://game/main/racing/race_panel.gd")
const Client := preload("res://game/main/apis/transport.gd")

var season := Season.new()
var race := RacePanel.new()
var problem := ""
var previous := -1
var skipped := 0
var sample_count := 0
var start_ms := 0
var accepted_ms := -1
var steering_sequence := -1
var visible_ms := -1
var confirmed_ms := -1
var preview := 0.0
var max_gap := 0.0
var start_lane := 0.0
var trainee := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(46.0).timeout.connect(func() -> void: _fail("Timed out"))
	root.add_child(season)
	var args := OS.get_cmdline_user_args()
	var ca := X509Certificate.new()
	if ca.load(args[1]) != OK:
		return _fail("Test CA")
	season.client.trusted_ca = ca
	if not await season.connect_remote(args[0],"link-test",Client.random_id(),true):
		return _fail(season.last_error)
	if not await season.start(112001) or not await season.enter(10301,"FrontRunner"):
		return _fail(season.last_error)
	var v := season.snapshot.view
	var attempt := v.race
	var path := await season.course_path(attempt.courseId,attempt.pathVersion)
	if not path:
		return _fail(season.last_error)
	trainee = v.trainee
	root.add_child(race)
	race.setup(path, season.catalog.courses[attempt.courseId], season.catalog.profiles, attempt.field,
			trainee, attempt.weather, season.catalog.info.skillNames)
	race.closed.connect(func(reason: RaceExit) -> void: problem = "Race closed early. " + reason.message)
	race.stream.expect_field(attempt)
	race.updated.connect(_record)
	Engine.max_fps = 20
	Input.action_press("walk_forward")
	race.enter(season.client,v.careerId,attempt.attemptId,attempt.pathVersion)
	while previous < 100 and problem.is_empty():
		await process_frame
		if start_ms > 0 and visible_ms < 0:
			var seen: Vector2 = race.world._seen[trainee]
			if absf(seen.y-start_lane) > 0.0005:
				visible_ms = Time.get_ticks_msec()-start_ms
		if start_ms > 0 and confirmed_ms < 0:
			var current: Vector2 = race.world._seen[trainee]
			preview = maxf(preview, absf(current.y-start_lane))
	if not problem.is_empty():
		return _fail(problem)
	var m := race.hud.runner
	print("20 FPS cap, %d snapshots, %d coalesced steps, ack %d ms, transform %d ms, confirmed %d ms, preview %.3f m, max gap %.2f m, %.1f m, HP %.1f" %
			[sample_count,skipped,accepted_ms,visible_ms,confirmed_ms,preview,max_gap,m.metres,m.hp])
	# Under the delayed proxy local steering must precede authoritative
	# lane movement. Allow only floating-point noise over the two-step cap.
	if accepted_ms < 0 or visible_ms <= 0 or visible_ms > 1000 or visible_ms >= confirmed_ms \
			or preview <= .0005 or preview > .35001 \
			or m.metres <= 0 or m.hp >= m.maxHp or skipped < 1:
		return _fail("Input, coalescing or progress")
	race.stream.disconnect_race()
	await create_timer(1.1).timeout
	if not await season.resume(v.careerId) or not season.snapshot.view.race \
			or season.snapshot.view.race.attemptId != attempt.attemptId or season.snapshot.view.race.tick < previous:
		return _fail("Saved tick after delayed close")
	race.queue_free()
	await process_frame
	print("Impaired-link steering and recovery passed.")
	quit(0)


func _record(frame: RaceSnapshot) -> void:
	var runner := race.hud.runner
	var seen: Vector2 = race.world._seen[trainee]
	max_gap = maxf(max_gap,absf(runner.metres-seen.x))
	var tick := frame.tick
	if previous < 0 and (tick != 0 or runner.metres != 0 or runner.speed != 0):
		problem = "Missed the standing start"
	if previous == 0 and frame.accepted < 0:
		problem = "A delayed held key lost the first step"
	if previous < 4 and tick >= 4:
		if runner.metres <= 0:
			problem = "No forward movement on green"
		Input.action_release("walk_forward")
	if previous >= 0:
		skipped += tick - previous - 1
	previous = tick
	sample_count += 1
	if start_ms == 0 and tick >= 8:
		start_ms = Time.get_ticks_msec()
		steering_sequence = race.stream._sequence
		start_lane = seen.y
		Input.action_press("walk_forward")
		Input.action_press("walk_right" if start_lane < 6 else "walk_left")
	elif start_ms > 0 and frame.accepted >= steering_sequence and accepted_ms < 0:
		accepted_ms = Time.get_ticks_msec()-start_ms
	if start_ms > 0 and confirmed_ms < 0 and absf(runner.lane-start_lane) > 0.0005:
		confirmed_ms = Time.get_ticks_msec()-start_ms
		Input.action_release("walk_left")
		Input.action_release("walk_right")
		Input.action_release("walk_forward")


func _fail(detail: String) -> void:
	push_error(detail)
	quit(1)
