## The Career layer owns page changes and allows one pending save command at a time.
## The screen, training plan and race session live across page rebuilds.
extends CanvasLayer

const I18n := preload("res://game/main/i18n/i18n.gd")

signal page_opened(current: UI.Page)
signal page_closed
signal workout_started(activity: String)
signal race_opened(panel: RaceScreen)

const AcademyScreen := preload("res://game/main/career/academy_screen.gd")
const TrainingPlan := preload("res://game/main/career/training/training_plan.gd")
const RaceSession := preload("res://game/main/career/races/race_session.gd")
const UI := preload("res://game/main/career/desk_ui.gd")
const Layout := preload("res://game/main/career/book_layout.gd")
const Skills := preload("res://game/main/career/pages/skills.gd")
const PortraitStudio := preload("res://game/main/ui/portraits/portrait_studio.gd")
const WardrobePanel := preload("res://game/main/ui/wardrobe/wardrobe_panel.gd")
const Season := preload("res://game/main/career/state/season.gd")
const Saves := preload("res://game/main/career/pages/saves.gd")
const Today := preload("res://game/main/career/pages/today.gd")
const Roster := preload("res://game/main/career/pages/roster.gd")
const Training := preload("res://game/main/career/training/training.gd")
const Workout := preload("res://game/main/career/workouts/workout.gd")
const RaceResults := preload("res://game/main/career/races/race_results.gd")
const Meet := preload("res://game/main/career/races/meet.gd")
const RaceScreen := preload("res://game/main/racing/race_panel.gd")
const Player := preload("res://game/main/player/player.gd")
const Guide := preload("res://game/main/ui/hud.gd")
const State := AcademyScreen.State
const Page := UI.Page

@onready var player: Player = $"../Player"
@onready var guide: Guide = $"../HUD/Guide"
# The launcher can already have a signed-in account and an attached local
# service. Direct scene loads and tools still receive their own private session.
var season: Season:
	get:
		if not season:
			season = Season.new()
		return season
var portraits := PortraitStudio.new()
# Galleries pass a local model slug, never a profile or save ID.
var mount_wardrobe: Callable = _mount_wardrobe
var screen := AcademyScreen.new(self)
@onready var training := TrainingPlan.new(self)
@onready var races := RaceSession.new(self)
var state := State.CAMPUS
var page := Page.SIGN_IN
var profile_id := 100101
var rival := 1
var field: Workout
var settings_file := "user://settings.cfg"
var _paper := Control.new()
var _wardrobe_button: Button
var _wardrobe_slug := ""
var _waiting: Control
var _waiting_key := ""
var _problem := false
var _body: VBoxContainer
var confirmed_skills := 0
var requested_skills := 0
var _prior_character := 0
var _active_career := ""


func _ready() -> void:
	layer = 12
	var launched := season.is_inside_tree()
	if not launched:
		add_child(season)
	add_child(portraits)
	guide.theme = UI.Style.academy_theme()
	player.wardrobe_availability_changed.connect(_refresh_wardrobe)
	_paper.theme = UI.Style.academy_theme()
	add_child(_paper)
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper.hide()
	season.changed.connect(_load_roster)
	season.cleared.connect(_release_roster)
	screen.setup(_paper, launched)
	I18n.events.language_changed.connect(_translate)
	if launched and season.snapshot:
		_load_roster()
	guide.use_portraits(portraits)
	if launched and season.snapshot:
		screen.open_book()
		go(Page.TODAY)


func _exit_tree() -> void:
	if is_instance_valid(season) and season.get_parent() == get_tree().root:
		season.queue_free()
	if screen.suspended:
		get_viewport().disable_3d = screen.campus_3d_disabled


func trim_caches() -> void:
	portraits.trim()
	var life := get_node_or_null("../CampusLife")
	if life:
		life.trim_caches()


func _input(event: InputEvent) -> void:
	# A field workout restores player physics while the campus HUD is hidden.
	# Don't let its movement controls also trigger the free-roam outfit keys.
	if state == State.WORKOUT and event is InputEventKey and event.physical_keycode in [KEY_J, KEY_0] \
			and not get_viewport().gui_get_focus_owner() is LineEdit:
		get_viewport().set_input_as_handled()
		return
	screen.handle_input(event)


func show_roster() -> void:
	if not can_switch_runner():
		return
	screen.open_book()
	go(Page.SWITCH)


func can_switch_runner() -> bool:
	return not player.career_locked and not player.roster.is_empty()


func can_change_wardrobe(slug := "") -> bool:
	if player.wardrobe_locked:
		return false
	if state != State.CAMPUS and not (state == State.OPEN and page in [Page.SWITCH, Page.NEW]):
		return false
	if not slug.is_empty():
		return slug in player.roster
	return player.selected >= 0 and player.selected < player.roster.size()


func _mount_wardrobe(parent: Control, slug: String) -> void:
	if slug.is_empty() or slug not in player.roster:
		return
	_wardrobe_slug = slug
	_wardrobe_button = UI.button(parent, "", _open_wardrobe.bind(parent, slug),
			UI.Tone.SOFT, false, UI.Style.vector(WardrobePanel.HANGER, 28), 28)
	_wardrobe_button.name = "Wardrobe"
	_refresh_wardrobe()


func _refresh_wardrobe() -> void:
	if not is_instance_valid(_wardrobe_button):
		return
	_wardrobe_button.visible = not player.wardrobe_locked
	var original_only := player.wardrobe.catalogue(_wardrobe_slug).is_empty()
	_wardrobe_button.text = I18n.t("campus.wardrobe.only" if original_only else "career.wardrobe")
	_wardrobe_button.accessibility_name = _wardrobe_button.text
	_wardrobe_button.tooltip_text = I18n.t("campus.wardrobe.none" if original_only else "career.wardrobe_hint")


func _open_wardrobe(parent: Control, slug: String) -> void:
	if state == State.OPEN and can_change_wardrobe(slug) and parent.is_visible_in_tree() and not get_tree().paused:
		var panel := WardrobePanel.open(self, player, slug)
		# Rescan can change the available outfits even when the player cancels.
		panel.tree_exited.connect(_refresh_wardrobe)


func switch_runner(index: int) -> void:
	if state == State.OPEN and page == Page.SWITCH and can_switch_runner():
		if index != player.selected:
			player.select_character(index)
		hide_book()


func show_book() -> void:
	screen.open_book()
	var target := TrainingPlan.activity_here(player)
	if season.snapshot and not target.is_empty() and season.snapshot.view.status == "Exploring" and not season.goal_today():
		training.select(target)
	elif season.snapshot:
		go(Page.TODAY)
	elif not season.destination.is_empty():
		go(Page.SAVES)
	else:
		go(Page.SIGN_IN)


func close_page() -> void:
	clear_page()
	races.confirm_loss = false
	_paper.hide()
	page_closed.emit()


func hide_book() -> void:
	if state != State.OPEN:
		return
	close_page()
	screen.restore_campus()
	state = State.CAMPUS


func clear_page() -> void:
	for child in _paper.get_children():
		_paper.remove_child(child)
		child.queue_free()
	_waiting = null
	_problem = false
	_body = null


# A language preview can happen while settings covers the book. Repaint the
# current page without navigation signals, API calls or reselecting a save.
func _translate() -> void:
	_paper.theme = UI.Style.academy_theme()
	if state == State.WAITING:
		if is_instance_valid(_waiting):
			_waiting.hide()
			_waiting.queue_free()
			_waiting = Layout.waiting(_paper, I18n.t(_waiting_key))
		return
	if _problem:
		clear_page()
		_show_problem()
	elif _body:
		var prior := _body
		var focus := screen.focus_index()
		clear_page()
		_build_page(prior)
		screen.restore_focus(focus)


func go(next: UI.Page) -> void:
	if state != State.OPEN:
		return
	if next == Page.SWITCH and not can_switch_runner():
		return
	if next == Page.NEW and season.save_state not in [Season.SaveListState.READY, Season.SaveListState.EMPTY]:
		next = Page.SAVES
	if next == Page.SAVES and not season.available:
		next = Page.SIGN_IN
	clear_page()
	page = next
	if page != Page.RACES:
		races.confirm_loss = false
	_build_page()
	page_opened.emit(page)


func _build_page(prior: VBoxContainer = null) -> void:
	var body := Layout.build(self, _paper, season, page)
	_body = body
	match page:
		Page.SIGN_IN:
			var slug := player.roster[player.selected] if player.selected >= 0 else ""
			Saves.sign_in(self, body, season, prior, slug)
		Page.SAVES: Saves.list_saves(self, body, season)
		Page.NEW, Page.RIVALS, Page.SWITCH:
			var gallery := Roster.new()
			body.add_child(gallery)
			gallery.setup(self, page, mount_wardrobe)
			if prior:
				gallery.restore(prior.get_child(0) as Roster)
		Page.TODAY: Today.show(self, body, season)
		Page.RESULT: Today.result(self, body, season)
		Page.TRAINING: Training.show(self, body, season)
		Page.SKILLS:
			var skills := Skills.new()
			body.add_child(skills)
			skills.setup(self)
			if prior:
				skills.restore(prior.get_child(0) as Skills)
		Page.RACES:
			races.sync_course()
			Meet.show(self, body, season)
		Page.HISTORY:
			var records := RaceResults.new()
			body.add_child(records)
			records.history(self)
	if prior:
		var offsets := prior.find_children("*", "ScrollContainer", true, false)
		var panes := body.find_children("*", "ScrollContainer", true, false)
		for i in mini(offsets.size(), panes.size()):
			panes[i].set_deferred("scroll_vertical", offsets[i].scroll_vertical)


func start_workout() -> void:
	clear_page()
	_paper.hide()
	get_viewport().disable_3d = screen.campus_3d_disabled
	state = State.WORKOUT
	field = Workout.new()
	get_parent().add_child(field)
	field.closed.connect(_finish_workout)
	field.start(player, season)
	workout_started.emit(season.snapshot.view.session.activity)
	player.orbit.capture(true)
	player.process_mode = Node.PROCESS_MODE_INHERIT


func _finish_workout(reason: Workout.Exit) -> void:
	field = null
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.orbit.capture(false)
	state = State.OPEN
	get_viewport().disable_3d = true
	_paper.show()
	match reason:
		Workout.Exit.PAUSED: go(Page.TODAY)
		Workout.Exit.COMPLETE: perform(season.complete, Page.RESULT)
		Workout.Exit.ERROR: problem()


func show_race(panel: RaceScreen) -> void:
	state = State.RACING
	clear_page()
	_paper.add_child(panel)
	race_opened.emit(panel)


func lock(key := "career.saving") -> void:
	state = State.WAITING
	season.last_code = ""
	season.last_error = ""
	requested_skills = 0
	_waiting_key = key
	_waiting = Layout.waiting(_paper, I18n.t(key))


func unlock(ok: bool) -> bool:
	state = State.OPEN
	if _waiting:
		_waiting.queue_free()
		_waiting = null
	if not ok:
		problem()
	return ok


func problem() -> void:
	clear_page()
	page_closed.emit()
	_show_problem()


func _show_problem() -> void:
	_problem = true
	Layout.problem(self, _paper, season, page)


func perform(command: Callable, next: UI.Page) -> void:
	if state != State.OPEN:
		return
	lock("career.connecting" if page == Page.SIGN_IN else "career.updating")
	var ok: bool = await command.call()
	if unlock(ok):
		if next == Page.RESULT:
			training.reset_invites()
		go(next)


# Each purchase has its own server receipt and returns a fresh revision.
func learn_skills(ids: Array[int]) -> void:
	if state != State.OPEN or page != Page.SKILLS or ids.is_empty():
		return
	lock("career.learning")
	var learned := 0
	for id in ids:
		if not await season.learn(id):
			if season.snapshot and not season.unauthorized():
				confirmed_skills = learned
				requested_skills = ids.size()
			unlock(false)
			return
		learned += 1
	unlock(true)
	go(Page.SKILLS)


func change_server() -> void:
	if state != State.OPEN:
		return
	if season.hosted():
		lock("career.signing_out")
		if not unlock(await season.sign_out()):
			return
	else:
		season.clear_destination()
	go(Page.SIGN_IN)


func choose(id: int) -> void:
	profile_id = id
	go(Page.NEW)


func load_save(id: String) -> void:
	perform(season.resume.bind(id), Page.TODAY)


func start_save() -> void:
	perform(season.start.bind(profile_id), Page.TODAY)


func _release_roster() -> void:
	if _active_career.is_empty():
		return
	_active_career = ""
	player.career_locked = false
	if _prior_character >= 0 and _prior_character < player.roster.size():
		if player.selected != _prior_character:
			player.select_character(_prior_character)
	else:
		player.practice_model(0, "")
	guide.career_turn = 0
	guide.queue_redraw()
	training.reset_invites()


func _load_roster() -> void:
	var saved := season.campus_snapshot
	if not saved:
		_release_roster()
		rival = season.snapshot.view.trainee
		return
	var v := saved.view
	if v.careerId != _active_career:
		if _active_career.is_empty():
			_prior_character = player.selected
		_active_career = v.careerId
		player.career_locked = true
		var profile := saved.profile(v.trainee)
		var index := player.roster.find(profile.slug)
		if index >= 0 and (not player.model or player.selected != index):
			player.select_character(index)
		elif index < 0:
			player.practice_model(v.trainee, profile.slug)
		rival = v.trainee
		races.reset_for_save()
		training.reset_invites()
	guide.career_turn = v.turn
	guide.queue_redraw()


func guide_to(place: String) -> void:
	guide.destination = Guide.PLACES.keys().find(place)
	guide.show()
	hide_book()


func inspect_runner(id: int) -> void:
	rival = id
	go(Page.RIVALS)
