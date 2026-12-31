## Entry and retry share course validation. A replay never settles a turn.
extends RefCounted

const Aptitudes := preload("res://game/main/apis/catalog/models/Aptitudes.gd")
const Book := preload("res://game/main/career/book.gd")
const UI := preload("res://game/main/career/desk_ui.gd")
const Catalog := preload("res://game/main/apis/catalog/contracts.gd")
const Attempt := preload("res://game/main/apis/race/models/RaceAttemptView.gd")
const RaceExit := preload("res://game/main/apis/race_exit.gd")
const RaceScreen := preload("res://game/main/racing/race_panel.gd")
const Kit := preload("res://game/main/racing/course/academy_kit.gd")
const Season := preload("res://game/main/career/state/season.gd")
const Page := UI.Page
const STYLES: Array = Catalog.TYPES.Style

var course: int
var strategy: int
var confirm_loss := false
var record_attempt := ""
var active: RaceScreen
var _book: Book
var _season: Season


func _init(book: Book) -> void:
	_book = book
	_season = book.season


func reset_for_save() -> void:
	course = int(_season.snapshot.view.goals[0].courseId)
	strategy = preferred_style(_season.snapshot.me.record.aptitudes)


# The service lists grades strongest first. Equal grades keep the first style.
static func preferred_style(aptitudes: Aptitudes) -> int:
	var best := 0
	var grade: int = Catalog.TYPES.Grade.size()
	for i in STYLES.size():
		var candidate: int = Catalog.TYPES.Grade.find(aptitudes[STYLES[i].to_camel_case()])
		if candidate < grade:
			grade = candidate
			best = i
	return best


func sync_course() -> void:
	if _season.snapshot.view.status in ["Racing", "AwaitingRetry"]:
		course = int(_season.snapshot.view.race.courseId)
	elif _season.goal_today():
		course = int(_season.snapshot.me.goal.courseId)


func history() -> void:
	record_attempt = ""
	_book.perform(_season.list_history, Page.HISTORY)


func choose_venue(venue: String) -> void:
	for item in _season.catalog.info.courses:
		if item.venue == venue:
			choose_course(int(item.courseId))
			break


func choose_course(id: int) -> void:
	course = id
	_book.go(Page.RACES)


func warn_loss() -> void:
	confirm_loss = true
	_book.go(Page.RACES)


func start(retry: bool) -> void:
	if _book.state != Book.State.OPEN:
		return
	_book.lock("career.races.preparing")
	confirm_loss = false
	var version: String = _season.snapshot.view.race.pathVersion if retry else _season.catalog.courses[course].pathVersion
	var path := await _season.course_path(course, version)
	# Verify the actual venue before committing an entry or retry to the save.
	var kit := await _prepare_venue() if path else null
	if not kit:
		_book.unlock(false)
		return
	var ok: bool
	if retry:
		ok = await _season.retry(STYLES[strategy])
	else:
		ok = await _season.enter(course, STYLES[strategy])
	if _book.unlock(ok):
		_show_race(_season.snapshot.view.race, false, kit)


func resume() -> void:
	if _book.state != Book.State.OPEN:
		return
	_show_race(_season.snapshot.view.race, false)


func replay(id: String) -> void:
	if _book.state != Book.State.OPEN:
		return
	record_attempt = id
	_book.lock("career.races.opening")
	var past := await _season.review(id)
	if _book.unlock(past != null):
		_show_race(past, true)


func _prepare_venue() -> Kit:
	_book.trim_caches()
	var campus := _book.get_parent().get_node_or_null("Campus") as Node3D
	if campus:
		campus.release_hidden_scenery()
		# Collect pending requests and let the GPU retire evicted geometry
		# before uploading the track. The career has already hidden the world.
		while campus.regions and campus.get_viewport().disable_3d and not campus.regions.settled():
			await _book.get_tree().process_frame
	var kit: Kit
	var path := Kit.venue_path()
	if not Kit.Regions.available():
		kit = Kit.new(campus)
	elif ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await _book.get_tree().process_frame
		var venue := ResourceLoader.load_threaded_get(path)
		if venue:
			kit = Kit.new(campus, venue)
	if kit and kit.complete():
		return kit
	_season.report_error(Season.ErrorCode.Value.INCOMPATIBLE, "career.server.race_assets")
	return null


func _show_race(attempt: Attempt, watch: bool, kit: Kit = null) -> void:
	_book.lock("career.races.building")
	var path := await _season.course_path(attempt.courseId, attempt.pathVersion)
	if path and not kit:
		kit = await _prepare_venue()
	if not _book.unlock(path != null and kit != null):
		return
	active = RaceScreen.new()
	active.world.arena.kit = kit
	active.world.settings = _book.player.orbit.settings
	_book.show_race(active)
	# Resolve one saved style at entry. The campus actor and NPCs keep their own rigs.
	var slug := _season.snapshot.profile(attempt.controlled).slug
	var wardrobe := _book.player.wardrobe
	var style_id := wardrobe.resolve(slug)
	var model := wardrobe.instantiate(slug, style_id, true) if not style_id.is_empty() else null
	var catalog := _season.catalog
	active.setup(path, catalog.courses[attempt.courseId], catalog.profiles, attempt.field,
			attempt.controlled, attempt.weather, catalog.info.skillNames, watch, model, attempt.condition)
	active.world.weather_system.start_attempt(attempt.attemptId)
	active.hud.set_conditions(attempt.weather, attempt.season, attempt.condition)
	active.stream.expect_field(attempt)
	active.closed.connect(_after_race.bind(watch))
	active.enter(_season.client, _season.snapshot.view.careerId, attempt.attemptId,
			attempt.pathVersion, 0 if watch else attempt.tick)


func _after_race(reason: RaceExit, watch: bool) -> void:
	_book.clear_page()
	active = null
	if not _season.snapshot:
		_book.state = Book.State.OPEN
		_book.go(Page.SIGN_IN)
		return
	_book.lock("career.races.checking")
	if watch:
		if _exit_ok(reason):
			_book.unlock(true)
			_book.go(Page.HISTORY)
		else:
			_book.unlock(false)
		return
	var attempt: String = _season.snapshot.view.race.attemptId
	if not _book.unlock(await _season.resume(_season.snapshot.view.careerId)):
		return
	var v := _season.snapshot.view
	if v.status == "AwaitingRetry":
		_book.go(Page.RACES)
	elif v.latest != null and v.latest.race != null and v.latest.race.attemptId == attempt:
		_book.training.reset_invites()
		_book.go(Page.RESULT)
	elif not _exit_ok(reason):
		_book.problem()
	else:
		_book.go(Page.TODAY)


func _exit_ok(reason: RaceExit) -> bool:
	if reason.kind in [RaceExit.Kind.COMPLETED, RaceExit.Kind.CANCELLED]:
		return true
	_season.report_error(reason.code, reason.message)
	return false
