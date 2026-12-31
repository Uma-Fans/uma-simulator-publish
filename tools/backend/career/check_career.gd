extends "res://tools/backend/career/field_driver.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")

const Book := preload("res://game/main/career/book.gd")
const Client := preload("res://game/main/apis/transport.gd")
const Life := preload("res://game/main/npc/campus_life.gd")
const Routes := preload("res://game/main/npc/campus_routes.gd")
const UI := preload("res://game/main/career/desk_ui.gd")
const Page := UI.Page
const SAVES := "res://backend/src/test/resources/current/saves.sqlite.gz"

var book: Book
var _directory := "user://book-check-" + Client.random_id()


func _run() -> void:
	var game := _start_game()
	book = game.get_node("Career")
	book.season.save_root = _directory
	create_timer(310.0).timeout.connect(func() -> void: _die("Career test timed out"))
	await _ticks(6)
	var life: Life = game.get_node("CampusLife")
	var clock: Life.Clock = game.get_node("Clock")
	var start := clock.minutes
	_check(life.walkers.size() == 36 and not life.walkers[1].tip.is_empty(), "local walkers before sign-in")
	var args := OS.get_cmdline_user_args()
	if "--hosted" not in args and player.roster.size() > 1:
		# The fixture trainee is also the default walk character.
		_tap(KEY_TAB)
	_tap(KEY_B)
	await _page(Page.SIGN_IN,"login")
	if "--hosted" in args:
		var ca := X509Certificate.new()
		_check(ca.load(args[1]) == OK,"Test CA")
		book.season.client.trusted_ca = ca
		await _hosted_sign_in(args[0])
	else:
		# Exercise a real missed goal without racing through six turns or touching user saves.
		var root_path := ProjectSettings.globalize_path(_directory)
		DirAccess.make_dir_recursive_absolute(root_path)
		var db := FileAccess.open(root_path.path_join("careers.sqlite"), FileAccess.WRITE)
		if not db:
			return _die("Could not prepare temporary careers")
		var compressed := FileAccess.get_file_as_bytes(SAVES)
		db.store_buffer(compressed.decompress_dynamic(2 * 1024 * 1024, FileAccess.COMPRESSION_GZIP))
		db.close()
		_press(I18n.t("career.pages.open_local"))
	await _page(Page.SAVES,"saves")
	if "--hosted" not in args:
		_check(clock.minutes == start, "login pauses campus time")
		await _finished_careers(life)
		start = clock.minutes
	_press(I18n.t("career.pages.new"))
	await _page(Page.NEW,"roster")
	_press(I18n.t("career.pages.start"))
	await _page(Page.TODAY,"today")
	_check(clock.minutes == start, "login and save selection pause campus time")
	var current: int = player.selected
	_tap(KEY_B)
	await process_frame
	_tap(KEY_TAB)
	_check(player.selected == current and player.career_locked, "one fixed trainee")
	await _ticks(5)
	_check(life.walkers.size() == 36 and not life.walkers.has(book.season.snapshot.view.trainee), "all NPCs, no duplicate trainee")
	_check(life.get_child_count() == 36 and clock.minutes > start, "career replaces the local crowd and resumes time")
	for id: int in life.walkers:
		var walker := life.walkers[id]
		if walker.route == Routes.STRAIGHT:
			player.position = walker.position + Vector3.BACK * 1.0
			player.velocity = Vector3.ZERO
			break
	await _ticks(19)
	var partner := life.nearby
	if partner == 0:
		return _die("No nearby training companion on practice straight")
	_check(life.walkers[partner].activity == "Sprint", "nearby runner follows the saved plan")
	_tap(KEY_F)
	await _page(Page.RIVALS,"nearby")
	_check(book.rival == partner, "F inspects the nearest runner")
	_press(I18n.t("career.pages.join", [I18n.term("activity", "Sprint")]))
	await _page(Page.TRAINING,"partner")
	_check(book.training.partners == [partner], "join the same training plan")
	_tap(KEY_B)
	await _ticks(5)
	_check(book.season.snapshot.view.turn == 1 and book.season.snapshot.view.revision == 0, "walking away costs no action")
	player.position = player.practice.START + Vector3.LEFT * 0.5
	await _ticks(8)
	_tap(KEY_B)
	await _page(Page.TRAINING,"training")
	_check(book.training.workout == "Sprint", "100 m line opens sprint")
	_check(book.training.partners == [partner], "nearby invitation still pending this turn")
	_press(I18n.t("career.training.auto"))
	await _page(Page.RESULT,"result")
	_check(book.season.snapshot.view.turn == 2, "completed joint sprint")
	var report := book.season.snapshot.view.latest.workout
	_check(report.mode == "Automatic" and report.score == 0.5 and report.partners.size() == 1 and int(report.partners[0]) == partner,"automatic workout grade and partners")
	_check(book.season.snapshot.view.latest.actions.size() == 37,"one action per person")
	_press(I18n.t("career.runners"))
	await _page(Page.RIVALS,"rivals")
	_press(I18n.t("career.skills"))
	await _page(Page.SKILLS,"skills")
	_press(I18n.t("career.races"))
	await _page(Page.RACES,"races")
	_press(I18n.t("career.training"))
	await _page(Page.TRAINING,"")
	_press(I18n.term("activity", "Study"))
	var reader := _join("Study")
	var start_at: Vector3 = player.position
	_press(I18n.t("career.training.campus_train"))
	await _field()
	_check(player.position.distance_to(start_at) < .05,"booking never teleports the player")
	_check(book.season.snapshot.view.turn == 2,"no early reward")
	if reader != 0:
		_check(not life.walkers[reader].visible,"reader left walker route")
	await _capture("approach")
	var travel_time := clock.minutes
	_key(KEY_T, true)
	await _ticks(10)
	_key(KEY_T, false)
	_check(not clock.fast and fposmod(clock.minutes - travel_time, 1440.) < 1., "T travels without fast-forwarding a workout")
	for i in 5:
		var study := book.field.exercise as Library
		await _read(study,i%3,i == 0)
		if i == 1:
			# Pause even if the checkpoint response hasn't arrived yet.
			_tap(KEY_B)
			await _overview()
			_check(book.season.snapshot.view.session.progress == 2, "pause drains pending checkpoints")
			_check(book.season.snapshot.view.session.solutions.size() == 2, "only attempted questions reveal answers")
			_tap(KEY_B)
			await _ticks(6)
			_check(book.state == Book.State.CAMPUS and not player.process_mode == Node.PROCESS_MODE_DISABLED,
					"exploration while workout paused")
			_tap(KEY_B)
			await _page(Page.TODAY,"paused")
			_press(I18n.t("career.my_careers"))
			await _page(Page.SAVES,"")
			_press(I18n.t("career.pages.open"))
			await _page(Page.TODAY,"")
			_press(I18n.t("career.pages.resume_workout"))
			await _field()
			_check(book.field.exercise.index == 2,"saved checkpoint restored after reload")
	await _settled()
	_check(book.season.snapshot.view.turn == 3,"manual drill settled once")
	_check(book.season.snapshot.view.latest.workout.mode == "Manual","manual grade persisted")
	_press(I18n.t("career.my_careers"))
	await _page(Page.SAVES,"saved")
	_press(I18n.t("career.pages.open"))
	await _page(Page.TODAY,"")
	_check(book.season.snapshot.view.turn == 3,"same career resumed")
	if "--sports" in OS.get_cmdline_user_args():
		await _sports()
	_press(I18n.t("career.my_careers"))
	await _page(Page.SAVES,"")
	_press(I18n.t("career.pages.logout" if "--hosted" in args else "career.pages.switch_server"))
	await _page(Page.SIGN_IN,"return to sign in")
	_check(book.season.client.token.is_empty() and book.season.destination.is_empty(),"clear active login")
	_check(not player.career_locked and book.season.snapshot == null and book.season.catalog == null,
			"destination clears profile, roster and save")
	if "--hosted" in args:
		var fields := book.find_children("*", "LineEdit", true, false)
		_check(fields.size() == 3 and fields.all(func(field: LineEdit) -> bool: return field.text.is_empty()),
				"Forgotten fields stay blank")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_directory))
	else:
		var pid := book.season.local.child_pid
		book.season.local.stop()
		var end := Time.get_ticks_msec() + 6000
		while OS.is_process_running(pid) and Time.get_ticks_msec() < end:
			await create_timer(0.1).timeout
		_check(not OS.is_process_running(pid),"only owned local server stops")
		if not OS.is_process_running(pid):
			var absolute := ProjectSettings.globalize_path(_directory)
			for file in DirAccess.get_files_at(absolute):
				DirAccess.remove_absolute(absolute.path_join(file))
			DirAccess.remove_absolute(absolute)
	var before_return := clock.minutes
	book.hide_book()
	await _ticks(8)
	_check(life.get_child_count() == 36 and life.walkers.size() == 36 and not life.walkers[1].tip.is_empty(),
			"local walkers restored after leaving a career")
	_check(clock.minutes > before_return and clock.minutes < before_return + 1., "time continues across sign-out")
	print("Career book: %d/%d passed" % [checks-failed,checks])
	quit(int(failed > 0))


func _open_status(status: String) -> void:
	for button: Button in book.find_children("*", "Button", true, false):
		if button.text != I18n.t("career.pages.open") or button.disabled or not button.is_visible_in_tree():
			continue
		var labels := button.get_parent().find_children("*", "Label", true, false)
		if labels.any(func(label: Label) -> bool: return label.text == I18n.term("status", status)):
			button.pressed.emit()
			await _page(Page.TODAY, "")
			_check(book.season.snapshot.view.status == status, "opened " + status + " save")
			return
	_die("Missing " + status + " fixture")


func _finished_careers(life: Life) -> void:
	var season := book.season
	var initial: int = player.selected
	await _open_status("AwaitingRetry")
	var id := season.snapshot.view.careerId
	if player.roster.size() > 1:
		_check(player.selected != initial, "career replaced the free-roam runner")
	_tap(KEY_ESCAPE)
	await _ticks(4)
	_check(player.career_locked and life.walkers.size() == 36 and not life.walkers.has(season.snapshot.view.trainee),
			"retry pending keeps the scheduled runners")
	_tap(KEY_B)
	_press(I18n.t("career.pages.decide_retry"))
	_press(I18n.t("career.races.accept_loss"))
	_press(I18n.t("career.races.confirm_loss"))
	await _page(Page.RESULT, "")
	_check(season.snapshot.view.status == "Ended", "conceding the missed goal ends the career")
	_press(I18n.t("career.campus"))
	await _free_campus(life, initial, "Ended")
	await _review_archive(id)
	_press(I18n.t("career.my_careers"))
	await _page(Page.SAVES, "")
	await _open_status("Exploring")
	_tap(KEY_B)
	await _ticks(4)
	_check(player.career_locked and life.guide.career_turn == season.snapshot.view.turn
			and life.guide.prompts.greeting.is_empty(), "active save restores trainee and clears greeting")
	_check(life.walkers.size() == 36 and life.walkers.values().all(func(w: Life.Walker) -> bool:
		var runner: Book.Season.Snapshot.RunnerState = season.snapshot.runners.get(w.runner_id)
		return runner and runner.plan and w.tip.is_empty() and w.activity == Routes.activity(runner.plan)),
			"restored classmates follow this save's plans")
	_tap(KEY_B)
	_press(I18n.t("career.my_careers"))
	await _page(Page.SAVES, "")
	await _open_status("Ended")
	_tap(KEY_ESCAPE)
	await _free_campus(life, initial, "reopened Ended")
	_tap(KEY_B)
	_press(I18n.t("career.my_careers"))
	await _page(Page.SAVES, "")

	await _champion_return(life, initial)


func _review_archive(id: String) -> void:
	var season := book.season
	_tap(KEY_B)
	await _page(Page.TODAY, "")
	_press(I18n.t("career.pages.race_history"))
	await _page(Page.HISTORY, "")
	_check(not season.records.is_empty() and season.snapshot.view.careerId == id, "retained race records")
	_press(I18n.t("career.races.replay"))
	var deadline := Time.get_ticks_msec() + 12000
	while Time.get_ticks_msec() < deadline and (book.state == Book.State.WAITING or (
			book.state == Book.State.RACING and not book.races.active.hud.frame)):
		await process_frame
	if book.state != Book.State.RACING or not book.races.active.hud.frame:
		return _die("Expected a replay frame from the archived career")
	_tap(KEY_ESCAPE)
	await _page(Page.HISTORY, "")
	_press(I18n.t("career.runners"))
	await _page(Page.RIVALS, "")
	var rivals: Book.Roster = book.find_child("PageContent", true, false).get_child(0)
	for runner in season.snapshot.view.runners:
		if runner != season.snapshot.me:
			rivals._cards[runner.record.runnerId].pressed.emit()
			var labels := rivals._sheet.find_children("*", "Label", true, false)
			_check(labels.any(func(label: Label) -> bool: return label.text == I18n.t("career.pages.bond", [runner.friendship])) and
					not labels.any(func(label: Label) -> bool: return label.text == I18n.t("career.pages.trainee")),
					"archived opponents without plans are still classmates")
			break


func _champion_return(life: Life, initial: int) -> void:
	var season := book.season
	# The frozen saves contain a missed qualifier. Both terminal responses
	# have the same plan-free roster. Test the Champion variant in memory.
	var champion := season.snapshot.view.to_wire()
	champion.status = "Champion"
	await _open_status("Exploring")
	_tap(KEY_ESCAPE)
	await _ticks(4)
	_tap(KEY_B)
	if not Client.Wire.accepts("CareerView", champion) or not await season._select(
			Book.Season.View.new(champion), season._episode):
		return _die("Invalid Champion fixture")
	book.go(Page.RESULT)
	_press(I18n.t("career.pages.to_career"))
	await _page(Page.TODAY, "")
	book.screen.show_title()
	await process_frame
	_tap(KEY_SPACE)
	while book.state == Book.State.TITLE:
		await process_frame
	await _free_campus(life, initial, "Champion")
	_tap(KEY_B)
	_press(I18n.t("career.my_careers"))
	await _page(Page.SAVES, "")


func _free_campus(life: Life, prior: int, status: String) -> void:
	await _ticks(3)
	_check(book.state == Book.State.CAMPUS and not player.career_locked and player.selected == prior
			and life.guide.career_turn == 0, status + " releases the trainee and HUD")
	_check(life.get_child_count() == 36 and life.walkers.size() == 36 and life.guide._radar.classmates.size() == 36
			and life.walkers.values().all(func(w: Life.Walker) -> bool: return w.is_visible_in_tree() and not w.tip.is_empty()),
			status + " restores a single visible local cast and map dots")
	if not life.walkers.has(1):
		return
	var first := life.walkers[1]
	var start := first.position
	await _ticks(36)
	_check(first.position.distance_to(start) > .2, status + " local classmates walk")
	var origin := player.position
	player.position = first.position + Vector3(1.3, 0, 1.4)
	player.velocity = Vector3.ZERO
	for i in 90:
		await physics_frame
		if life.nearby == first.runner_id:
			break
	_check(life.nearby == first.runner_id and first.visual and first.visual.is_visible_in_tree(),
			status + " shows a nearby model")
	_tap(KEY_F)
	_check(book.state == Book.State.CAMPUS and life.guide.prompts.greeting.contains(first.tip),
			status + " F greets a local classmate")
	if prior >= 0 and player.roster.size() > 1:
		_tap(KEY_TAB)
		var selected := Life.FreeRoam.identity(player.roster[player.selected])
		_check(life.walkers.values().all(func(w: Life.Walker) -> bool:
			return Life.FreeRoam.identity(w.profile.slug) != selected), status + " avoids a duplicate player")
		_check(player.selected != prior and life.walkers[1] == first and life.guide.slot_index(0) >= 0,
				status + " enables Tab and roster slots")
		_tap(KEY_P)
		await _page(Page.SWITCH, "")
		var gallery: Book.Roster = book.find_child("PageContent", true, false).get_child(0)
		gallery._cards[prior].pressed.emit()
		_press(I18n.t("career.pages.choose"))
		_check(player.selected == prior and book.can_change_wardrobe(), status + " restores gallery and wardrobe")
		player.wardrobe_requested.emit()
		_check(paused and is_instance_valid(life.guide._wardrobe_panel), status + " opens wardrobe")
		_tap(KEY_ESCAPE)
		await process_frame
		_check(not paused and book.state == Book.State.CAMPUS, status + " resumes after wardrobe")
	player.position = origin
	player.velocity = Vector3.ZERO


func _hosted_sign_in(url: String) -> void:
	var path := _directory.path_join(Book.Saves.SIGN_IN_FILE)
	var password := Client.random_id()
	var fields := book.find_children("*", "LineEdit", true, false)
	var remember: CheckBox = book.find_children("*", "CheckBox", true, false)[0]
	_check(not remember.button_pressed and not FileAccess.file_exists(path), "Remembering is opt-in")
	fields[0].text = url + "/"
	fields[1].text = "field-test"
	fields[2].text = password
	remember.button_pressed = true
	_press(I18n.t("career.pages.register"))
	await _page(Page.SAVES, "")
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_check(saved == {"server": url, "account": "field-test"}, "Only the server and account name are stored")
	_press(I18n.t("career.pages.logout"))
	await _page(Page.SIGN_IN, "")
	fields = book.find_children("*", "LineEdit", true, false)
	remember = book.find_children("*", "CheckBox", true, false)[0]
	_check(remember.button_pressed and fields[0].text == url and fields[1].text == "field-test"
			and fields[2].text.is_empty(), "Sign-out restores only the remembered fields")
	fields[1].text = "another-account"
	fields[2].text = Client.random_id()
	_press(I18n.t("career.pages.login"))
	while book.state == Book.State.WAITING:
		await process_frame
	_check(book.season.last_code == "Unauthorized" and JSON.parse_string(FileAccess.get_file_as_string(path)) == saved,
			"Rejected credentials leave the previous sign-in intact")
	_press(I18n.t("career.choose_save"))
	await _page(Page.SIGN_IN, "")
	fields = book.find_children("*", "LineEdit", true, false)
	remember = book.find_children("*", "CheckBox", true, false)[0]
	remember.button_pressed = false
	_check(not FileAccess.file_exists(path), "Unchecking forgets immediately")
	fields[2].text = password
	remember.button_pressed = true
	_press(I18n.t("career.pages.login"))
	await _page(Page.SAVES, "")
	_check(JSON.parse_string(FileAccess.get_file_as_string(path)) == saved, "Sign-in saves the selected fields")
	_press(I18n.t("career.pages.logout"))
	await _page(Page.SIGN_IN, "")
	fields = book.find_children("*", "LineEdit", true, false)
	remember = book.find_children("*", "CheckBox", true, false)[0]
	remember.button_pressed = false
	fields[2].text = password
	fields[2].text_submitted.emit(password)
	await _page(Page.SAVES, "")
	_check(not FileAccess.file_exists(path), "Signing in with Enter respects opt-out")


func _join(sport: String) -> int:
	for id: int in book.season.snapshot.runners:
		var plan := book.season.snapshot.runners[id].plan
		if plan != null and plan.activity == sport:
			book.training.join_partner(sport,id)
			return id
	return 0


func _field() -> void:
	await process_frame
	while book.state == Book.State.WAITING:
		await process_frame
	if book.state != Book.State.WORKOUT:
		return _die("Expected a campus workout. " + book.season.last_error)
	await _ticks(4)
	_check(player.visible and player.can_process() and player.orbit.looking,"on-map player controls enabled")
	_check(book.field.hud._clock == book.get_node("../Clock") and not book.field.hud._clock.fast, "workout shares campus time")


func _overview() -> void:
	while book.state in [Book.State.WORKOUT,Book.State.WAITING]:
		await process_frame
	await _page(Page.TODAY,"")


func _settled() -> void:
	for i in 720:
		if book.state != Book.State.WORKOUT:
			break
		await physics_frame
	if book.state == Book.State.WORKOUT:
		return _die("Workout stalled at %s  %s" % [player.position,book.field.exercise.headline])
	await _page(Page.RESULT,"manual-result")


# Full HTTP exercises, including a joint session. The same driver handles both preview and live tests.
func _sports() -> void:
	for sport: String in ["Sprint","Swimming","Cycling","Football"]:
		await book.perform(book.season.start.bind(100101),Page.TODAY)
		await _page(Page.TODAY,"")
		book.training.select(sport)
		var mate := _join(sport)
		_press(I18n.t("career.training.campus_train"))
		await _field()
		if mate != 0:
			var life: Life = book.get_parent().get_node("CampusLife")
			_check(not life.walkers[mate].visible,"partner left normal walker route")
		_tap(KEY_T)
		await _ticks(10)
		var e := book.field.exercise
		match sport:
			"Sprint": await _sprint(e,_pause_sprint)
			"Swimming": await _swim(e)
			"Cycling": await _ride(e)
			"Football": await _shoot(e)
		await _settled()
		var view := book.season.snapshot.view
		var report := view.latest.workout
		_check(view.turn == 2 and view.session == null and report.mode == "Manual",sport + " finished once")
		_check(report.score > .78, sport + " performance")
		_check(report.splits.size() == 5 and report.splits[0].elapsedMs > 0,"split report saved")
		if mate != 0:
			_check(int(report.partners[0]) == mate and book.season.snapshot.runners[mate].friendship == 10,"friendship persisted")
		print("Live %s, score %.3f, turn %d" % [sport,report.score,view.turn])


func _pause_sprint() -> Route:
	_tap(KEY_ESCAPE)
	await _overview()
	var paused: Vector3 = player.position
	_check(book.season.snapshot.view.session.progress == 2, "two sprint sections banked")
	_press(I18n.t("career.pages.resume_workout"))
	await _field()
	var e := book.field.exercise as Route
	_check(not e.active and e.index == 2, "resume does not award the interrupted section")
	_check((paused-player.position).length() < 1.5,"same runner on the straight")
	await _ticks(50)
	_check(await _step_to(e.destination,.08,true),"walk back to the actual split")
	_tap(KEY_E)
	await _ticks(3)
	_check(e._armed,"E re-arms the interrupted sprint")
	return e


func _page(expected: UI.Page, label: String) -> void:
	await process_frame
	while book.state == Book.State.WAITING:
		await process_frame
	if not book.season.last_error.is_empty():
		return _die(book.season.last_error)
	if book.page != expected:
		return _die("Expected screen %d, got %d" % [expected,book.page])
	_check(book.state == Book.State.OPEN,"open career page")
	for i in 3:
		await process_frame
	if not label.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://backend/target/" + label + ".png")


func _press(label: String) -> void:
	for button: Button in book.find_children("*","Button",true,false):
		if button.text == label and not button.disabled and button.is_visible_in_tree():
			button.pressed.emit()
			return
	_die("Missing button " + label)


func _die(what: String) -> void:
	push_error(what)
	if book:
		book.season.local.stop()
	quit(1)
