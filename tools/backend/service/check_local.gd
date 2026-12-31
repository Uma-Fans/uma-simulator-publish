extends SceneTree

const Limits := preload("res://game/main/apis/race/RaceConstants.gd")
const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const RaceExit := preload("res://game/main/apis/race_exit.gd")
const CareerView := preload("res://game/main/apis/career/models/CareerView.gd")
const Finish := preload("res://game/main/apis/race/models/Finish.gd")
const Client := preload("res://game/main/apis/transport.gd")
const Launcher := preload("res://game/main/apis/local_server.gd")
const RaceStream := preload("res://game/main/apis/race_stream.gd")
const Profiles := preload("res://game/main/apis/catalog/ListProfilesMessage.gd")
const Course := preload("res://game/main/apis/catalog/GetCourseMessage.gd")
const Start := preload("res://game/main/apis/career/StartCareerMessage.gd")
const Resume := preload("res://game/main/apis/career/ResumeCareerMessage.gd")
const Begin := preload("res://game/main/apis/training/BeginTrainingMessage.gd")
const Complete := preload("res://game/main/apis/training/CompleteTrainingMessage.gd")
const Enter := preload("res://game/main/apis/race/StartRaceMessage.gd")

var client := Client.new()
var server := Launcher.new()
var stream := RaceStream.new()
var directory := "user://check-" + Client.random_id()
var frame: RaceSnapshot
var problem := ""
var first_arrival := 0
var first_change := 0
var first_lane := 0.0
var controlled := 0
var resume_tick := -1
var resume_position := Vector2.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(server)
	root.add_child(client)
	root.add_child(stream)
	client.rejected.connect(func(code: Client.ErrorCode.Value, detail: String) -> void:
		problem = Client.ErrorCode.label(code) + " " + detail)
	stream.interrupted.connect(func(reason: RaceExit) -> void: problem = reason.message)
	stream.snapshot.connect(_snapshot)
	create_timer(155.0).timeout.connect(func() -> void: _fail("Timeout"))
	var logged: Variant = await server.sign_in(client, directory)
	if logged == null:
		return _fail(server.last_error)
	var catalog := await Profiles.new().send(client)
	if not catalog or catalog.profiles.size() != 39 or catalog.version != logged.catalogVersion:
		return _fail("Catalog")
	var view := await Start.new(100101, client.request_id()).send(client)
	if not view or view.runners.size() != 37:
		return _fail("Create")
	var id := view.careerId
	var session := await Begin.new(id, view.revision, client.request_id(), "Sprint", "south-straight",
			"Automatic", [], null).send(client)
	if not session:
		return _fail("Begin")
	var command := Complete.new(id, session.revision, client.request_id(), session.id, [])
	var reward := await command.send(client)
	var again := await command.send(client)
	if not reward or not again or reward.result != again.result or reward.typed().result.actions.size() != 37:
		return _fail("Workout receipt")
	var path := await Course.new(10301, catalog.version).send(client)
	var entry := await Enter.new(id, reward.revision, client.request_id(), 10301, "PaceChaser").send(client)
	if not entry or not path or path.version != entry.pathVersion:
		return _fail("Race entry")
	var race := entry.typed()
	controlled = race.controlled
	stream.expect_field(race)
	stream.connect_race(client, id, race.attemptId, path.version)
	while problem.is_empty() and (not frame or frame.tick < 18):
		await process_frame
	if not problem.is_empty() or frame.accepted < 0:
		return _fail("Controls")
	print("Live controls acknowledged at tick ", frame.tick, ". First lane change in ", first_change, " ms.")
	stream.disconnect_race()
	await create_timer(0.8).timeout
	var checkpoint := await _resume(id)
	if not checkpoint or checkpoint.race == null or checkpoint.race.tick < 10:
		return _fail("Missing checkpoint")
	await create_timer(0.7).timeout
	var paused := await _resume(id)
	if not paused or not paused.race or paused.race.tick != checkpoint.race.tick:
		return _fail("The disconnected race did not pause")
	print("Paused at tick ", checkpoint.race.tick, ". Restarting the local JVM.")
	if not await _shutdown():
		return _fail("Local process still running")
	var second_login: Variant = await server.sign_in(client, directory)
	if not second_login:
		return _fail(server.last_error)
	var resumed := await _resume(id)
	if not resumed or not resumed.race or resumed.race.attemptId != race.attemptId or resumed.race.tick != checkpoint.race.tick:
		return _fail("Resume")
	if "--finish" in OS.get_cmdline_user_args():
		frame = null
		resume_tick = resumed.race.tick
		stream.connect_race(client, id, race.attemptId, path.version)
		while problem.is_empty() and (not frame or not frame.finished):
			await process_frame
		if not problem.is_empty():
			return _fail("Finish")
		var done := await _resume(id)
		if not done or done.turn != 3 or done.status != "Exploring" or done.latest.race.attemptId != race.attemptId:
			return _fail("Settlement")
		print("Final positions ", done.latest.race.order.map(func(r: Finish) -> int: return r.runnerId))
	if not await _shutdown():
		return _fail("Local process still running")
	var absolute := ProjectSettings.globalize_path(directory)
	for file in DirAccess.get_files_at(absolute):
		DirAccess.remove_absolute(absolute.path_join(file))
	DirAccess.remove_absolute(absolute)
	print("Local launch, HTTP, race stream, pause and recovery passed.")
	quit(0)


func _resume(id: String) -> CareerView:
	var response := await Resume.new(id).send(client)
	return response.typed() if response else null


func _snapshot(data: RaceSnapshot) -> void:
	frame = data
	var waiting := resume_tick >= 0 and data.tick < resume_tick + 8
	if not data.finished and not waiting:
		stream.control(1.0, 1.0 if data.tick < 16 else 0.0, 0.8 if data.tick > 40 * Limits.TICK_RATE else 0.0)
	for runner in frame.field:
		if runner.runnerId != controlled:
			continue
		if waiting:
			var point := Vector2(runner.metres,runner.lane)
			if data.tick == resume_tick:
				resume_position = point
			elif point != resume_position or runner.speed != 0:
				problem = "Stale input moved the player after reconnect"
		if first_arrival == 0:
			first_arrival = Time.get_ticks_msec()
			first_lane = runner.lane
		if first_change == 0 and absf(runner.lane - first_lane) > 0.0001:
			first_change = Time.get_ticks_msec() - first_arrival


func _shutdown() -> bool:
	var pid := server.child_pid
	server.stop()
	var deadline := Time.get_ticks_msec() + 7000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	return not OS.is_process_running(pid)


func _fail(where: String) -> void:
	push_error(where + " " + problem)
	server.stop()
	quit(1)
