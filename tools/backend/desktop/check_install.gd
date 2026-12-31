extends Node

# Test-only autoload in an isolated copy of the desktop export. All commands use the public client.
const Activity := preload("res://game/main/apis/catalog/models/ActivityDefinition.gd")
const Finish := preload("res://game/main/apis/race/models/Finish.gd")
const Limits := preload("res://game/main/apis/race/RaceConstants.gd")
const Book := preload("res://game/main/career/book.gd")
const Client := preload("res://game/main/apis/transport.gd")
const ErrorCode := Client.ErrorCode
const Line := preload("res://game/main/racing/course/course_line.gd")
const Practice := preload("res://game/main/activities/practice.gd")
const UI := preload("res://game/main/career/desk_ui.gd")
const Page := UI.Page
var book: Book
var _directory := "user://export-check-" + Client.random_id()
var _args := OS.get_cmdline_user_args()
var _scene: Node
var _checks := 0
var _peak_bytes := 0


func _process(_delta: float) -> void:
	var device := RenderingServer.get_rendering_device()
	if device:
		_peak_bytes = maxi(_peak_bytes, device.get_memory_usage(RenderingDevice.MEMORY_TOTAL))


func _memory(stage: String) -> void:
	var device := RenderingServer.get_rendering_device()
	if device:
		var now := device.get_memory_usage(RenderingDevice.MEMORY_TOTAL)
		_peak_bytes = maxi(_peak_bytes, now)
		print("Device memory %s %.1f MiB, peak %.1f MiB (%d bytes), textures %.1f MiB, buffers %.1f MiB" %
				[stage, now / 1048576., _peak_bytes / 1048576., _peak_bytes,
				device.get_memory_usage(RenderingDevice.MEMORY_TEXTURES) / 1048576.,
				device.get_memory_usage(RenderingDevice.MEMORY_BUFFERS) / 1048576.])


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	get_tree().create_timer(195.0).timeout.connect(func() -> void: _fail("Timeout"))
	await get_tree().process_frame
	var launcher := get_tree().current_scene
	if not launcher or not launcher.has_signal("world_ready"):
		return _fail("Missing lightweight launcher")
	_check(not launcher.has_node("Campus") and not ResourceLoader.has_cached("res://art/regions/base.scn")
			and not ResourceLoader.has_cached("res://art/regions/base_tiny.scn"),
			"Enter from a title without campus scenery")
	launcher.entry_failed.connect(func(error: Error) -> void: _fail("Campus entry: " + error_string(error)))
	var tier := _args.find("--tier")
	if tier >= 0:
		if tier + 1 >= _args.size() or _args[tier + 1] not in ["0", "1", "2"]:
			return _fail("Expected --tier 0, 1 or 2")
		launcher.settings.requested_memory_tier = int(_args[tier + 1])
		launcher.settings.memory_source = "test"
	_memory("title")
	launcher.begin_entry()
	_scene = await launcher.world_ready
	if _scene != get_tree().current_scene or not _scene.has_node("Career"):
		return _fail("Campus did not become the current scene")
	if not OS.has_feature("editor"):
		_check(FileAccess.file_exists("res://art/regions/index.json") and _scene.get_node("Campus").regions != null,
				"Loaded independent region pack")
		_check(not FileAccess.file_exists("res://art/academy.scn") and not FileAccess.file_exists("res://art/academy-regions.pck"),
				"No duplicate or development campus inside executable")
	# Entering the book immediately can skip the courtyard's models and
	# stream uploads, hiding the peak on the way into a race.
	await _frames(180 if RenderingServer.get_rendering_device() else 6)
	_memory("campus")
	book = _scene.get_node("Career")
	var saves := _args.find("--saves")
	if saves >= 0:
		await _saved_copies(_args[saves+1])
	book.season.save_root = _directory
	var season := book.season
	var player := book.player
	print("Career QA  ·  ",OS.get_name(),"  ·  ",player.roster.size()," local models")
	if not OS.has_feature("editor"):
		_check(not FileAccess.file_exists("res://design/mechanism/source_manifest.json"),"No design sources in pack")
		_check(not FileAccess.file_exists("res://backend/build.sbt"),"No server sources in pack")
		_check(not FileAccess.file_exists("res://art/characters/special-week.glb"),"No private models in pack")
	_check(player.gait.pose.rig != null,"Campus has a working rig")
	_key(KEY_B)
	await book.perform(season.connect_local,Page.SAVES)
	if not season.available:
		return _fail(season.last_error)
	_check(season.slots.is_empty(),"Isolated save root")
	var count := 0
	for c in season.available.info.courses:
		var path := Line.packaged(c.courseId,season.available.info.version)
		if path and path.version == c.pathVersion and path.points[-1].metres == c.length:
			count += 1
	_check(count == 138,"Complete course pack")
	book.choose(112001)
	await book.perform(season.start.bind(112001),Page.TODAY)
	if not season.snapshot:
		return _fail(season.last_error)
	var career := season.snapshot.view.careerId
	var version := season.snapshot.view.catalogVersion
	_check(player.career_locked and season.snapshot.view.runners.size() == 37,"Fixed trainee and 36 opponents")
	var sprint: Activity = season.catalog.info.activities.filter(func(a: Activity) -> bool: return a.kind == "Sprint")[0]
	book.training.select("Sprint")
	await book.training.begin_activity(sprint,"Automatic")
	await _wait()
	_check(season.snapshot.view.turn == 2 and season.snapshot.view.latest.workout.score == .5,"Automatic training")
	var before := season.snapshot.view.revision
	var mismatch := await season.course_path(10301,"other-version")
	_check(mismatch == null and season.last_code == ErrorCode.label(ErrorCode.Value.INCOMPATIBLE),
			"Reject outdated geometry")
	_check(season.snapshot.view.revision == before,"No charge for a failed course load")
	book.races.choose_course(10301)
	book.races.strategy = 0
	await book.races.start(false)
	if not await _live(2):
		return _fail("New race " + season.last_error)
	var race := book.races.active
	var attempt: String = season.snapshot.view.race.attemptId
	var who := season.snapshot.view.trainee
	_check(race.world.actors.size() == Limits.MAX_RUNNERS and race.world.line.length == 1000,"Stadium and nine runners")
	_check(race.hud.runner.runnerId == who,"HUD follows the controlled runner")
	var lane := race.hud.runner.lane
	var started := Time.get_ticks_msec()
	Input.action_press("walk_right" if lane < 6 else "walk_left")
	while absf(race.hud.runner.lane-lane) < 0.001 and Time.get_ticks_msec()-started < 2500:
		await get_tree().process_frame
	var delay := Time.get_ticks_msec()-started
	Input.action_release("walk_left")
	Input.action_release("walk_right")
	_check(delay < 2500 and race.hud.frame.accepted >= 0,"Direct steering")
	print("Steering observed after ",delay," ms")
	await _live(18)
	_memory("stadium")
	if "--capture" in _args:
		await RenderingServer.frame_post_draw
		var capture := _args[_args.find("--capture") + 1]
		var picture := get_viewport().get_texture().get_image()
		_check(picture.save_png(capture) == OK, "Capture the live stadium")
	_key(KEY_ESCAPE)
	await _wait()
	_check(season.snapshot.view.turn == 2 and season.snapshot.view.status == "Racing","Pause spends no turn")
	await get_tree().create_timer(0.8).timeout
	await _stop()
	book.change_server()
	await book.perform(season.connect_local,Page.SAVES)
	await book.perform(season.resume.bind(career),Page.TODAY)
	if not season.snapshot:
		return _fail(season.last_error)
	var saved := season.snapshot.view.race
	_check(saved.attemptId == attempt and saved.tick >= Limits.TICK_RATE
			and season.snapshot.view.catalogVersion == version, "Same attempt after restart")
	var invalid := await season.course_path(10301,"unknown-path")
	_check(invalid == null and season.snapshot.view.race.attemptId == attempt,"Wrong path preserves race")
	if "--quick" not in _args:
		book.races.resume()
		if not await _live(saved.tick):
			return _fail("Resume " + season.last_error)
		Input.action_press("walk_forward")
		while book.state == Book.State.RACING:
			await get_tree().process_frame
		Input.action_release("walk_forward")
		await _wait()
		_check(book.page == Page.RESULT and season.snapshot.view.turn == 3,"One race settlement")
		var order := season.snapshot.view.latest.race.order
		print("All finishers ",order.map(func(r: Finish) -> int: return r.runnerId))
		_check(order.size() == Limits.MAX_RUNNERS and season.snapshot.view.latest.actions.size() == 37,"Entire turn settled")
		await book.perform(season.list_history,Page.HISTORY)
		_check(season.records.size() == 1,"One race result")
		await book.races.replay(attempt)
		if not await _live(8):
			return _fail("Replay " + season.last_error)
		_check(book.races.active.hud.replay and season.snapshot.view.turn == 3,"Read-only replay")
		_memory("replay")
		_key(KEY_ESCAPE)
		await _wait()
		_check(book.page == Page.HISTORY,"Return from replay")
	_key(KEY_B)
	await _frames(4)
	player.position = Practice.START + Vector3.LEFT * 0.45
	player.velocity = Vector3.ZERO
	await _frames(8)
	_key(KEY_E)
	await _frames(6)
	_check(player.practice.trial == Practice.Trial.READY,"Campus practice line still works")
	await _campus_sprint(sprint)
	if RenderingServer.get_rendering_device():
		await _frames(120)
	_memory("after sprint")
	await _stop()
	var root := ProjectSettings.globalize_path(_directory)
	for file_name in DirAccess.get_files_at(root):
		DirAccess.remove_absolute(root.path_join(file_name))
	DirAccess.remove_absolute(root)
	var limit := _args.find("--max-device-bytes")
	if limit >= 0:
		if limit + 1 >= _args.size() or not _args[limit + 1].is_valid_int() or int(_args[limit + 1]) <= 0 or _peak_bytes <= 0:
			return _fail("A positive byte limit and GPU counters are required")
		if _peak_bytes >= int(_args[limit + 1]):
			return _fail("Device peak %d bytes reached limit %s" % [_peak_bytes, _args[limit + 1]])
	print("Desktop career passed  ·  ",_checks," checks")
	get_tree().quit(0)


func _saved_copies(folder: String) -> void:
	var season := book.season
	season.save_root = folder.path_join("incompatible")
	var opened := await season.connect_local()
	_check(not opened and season.last_error.contains("Incompatible save") and season.last_error.contains("backup"),
			"Preserve incompatible save and explain recovery")
	season.save_root = folder.path_join("converted")
	if not await season.connect_local() or season.slots.size() != 7:
		return _fail("Converted careers " + season.last_error)
	for slot in season.slots:
		if not await season.resume(slot.careerId):
			return _fail(season.last_error)
		if season.snapshot.view.status == "Training" and season.snapshot.view.session.mode == "Manual":
			_check(season.snapshot.view.session.progress == 1 and season.snapshot.view.runners.size() == 37,"Resume saved section")
	_check(await season.sign_out() and season.client.token.is_empty() and season.snapshot == null,"Sign out")
	await _stop()


func _campus_sprint(sprint: Activity) -> void:
	var player := book.player
	var camera := get_viewport().get_camera_3d()
	book.show_book()
	await book.perform(book.season.start.bind(112001),Page.TODAY)
	book.training.select("Sprint")
	await book.training.begin_activity(sprint,"Manual")
	await _wait()
	_check(book.state == Book.State.WORKOUT and player.can_process(),"Play a field workout")
	_check(player.visible and camera == get_viewport().get_camera_3d(),"Original campus player and camera")
	Input.action_press("walk_forward")
	_accelerate(true)
	var jumped := -1
	var captured := false
	for i in 1100:
		if book.state != Book.State.WORKOUT:
			break
		var e := book.field.exercise
		if e.index == 5:
			break
		if e.active and e.target.action == "Hurdle" and e.index != jumped and e.destination.x-player.position.x < 3.5:
			_key(KEY_SPACE)
			jumped = e.index
		if "--capture" in _args and not captured and e.index == 1:
			captured = true
			await RenderingServer.frame_post_draw
			var capture := _args[_args.find("--capture") + 1].get_base_dir().path_join("practice.png")
			_check(get_viewport().get_texture().get_image().save_png(capture) == OK,"Capture a campus workout")
		await get_tree().physics_frame
	Input.action_release("walk_forward")
	_accelerate(false)
	for i in 320:
		if book.state != Book.State.WORKOUT:
			break
		await get_tree().physics_frame
	await _wait()
	if not book.season.snapshot or book.season.snapshot.view.latest == null or book.season.snapshot.view.latest.workout == null:
		return _fail("Missing manual workout. " + book.season.last_error)
	_check(book.page == Page.RESULT and book.season.snapshot.view.turn == 2,"One manual turn")
	_check(book.season.snapshot.view.latest.workout.splits.size() == 5 and jumped == 3,"All five splits and both jumps saved")
	print("Desktop sprint  ·  score ",book.season.snapshot.view.latest.workout.score)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _live(tick: int) -> bool:
	await _wait()
	while book.state == Book.State.RACING:
		var frame := book.races.active.hud.frame
		if frame and frame.tick >= tick:
			return true
		await get_tree().process_frame
	return false


func _wait() -> void:
	await get_tree().process_frame
	while book.state == Book.State.WAITING:
		await get_tree().process_frame
	await get_tree().process_frame


func _stop() -> void:
	var pid := book.season.local.child_pid
	book.season.local.stop()
	var end := Time.get_ticks_msec() + 9000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < end:
		await get_tree().create_timer(.1).timeout
	_check(not OS.is_process_running(pid),"Local child shutdown")


func _accelerate(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _key(code: Key) -> void:
	for pressed: bool in [true,false]:
		_press(code,pressed)


func _press(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _check(ok: bool, label: String) -> void:
	if not ok:
		_fail(label)
	_checks += 1


func _fail(label: String) -> void:
	push_error("Desktop test failed  ·  " + label)
	if book:
		book.season.local.stop()
	get_tree().quit(1)
