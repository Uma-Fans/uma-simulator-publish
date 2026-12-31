## The playable scene is deliberately a path, never a preload. The title
## and account pages work even if the campus installation is incomplete.
extends Control

signal world_ready(academy: Node)
signal entry_failed(error: Error)
signal entry_cancelled

const ACADEMY := "res://game/main/academy.tscn"
const ACCOUNT := "res://game/main/startup/career_entry.gd"
const Regions := preload("res://game/main/campus/region_index.gd")
const I18n := preload("res://game/main/i18n/i18n.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const SettingsPage := preload("res://game/main/settings/settings_page.gd")
const Title := preload("res://game/main/ui/title_screen.gd")
const UI := preload("res://game/main/ui/shared/widgets.gd")
const Backdrop := preload("res://game/main/ui/shared/backdrop.gd")
const Roster := preload("res://game/main/player/character_roster.gd")
const Season := preload("res://game/main/career/state/season.gd")
const Catalog := preload("res://game/main/audio/music_catalog.gd")
const Deck := preload("res://game/main/audio/music_deck.gd")

enum Stage { BASE, SCENE, START_CAREER, OPEN_SAVE, INSTANTIATE }

var title := Title.new()
var settings := Settings.new()
var settings_file := "user://settings.cfg"
var settings_page: SettingsPage
var season := Season.new()
var career: CanvasLayer
var loading := false
var _roster: PackedStringArray
var _music := Deck.new()
var _catalog := Catalog.new()
var _status: Backdrop
var _message: Label
var _cancel: Button
var _cancelled := false
var _quit_after_cancel := false
var _stage := Stage.BASE
var _transferred := false
var _restore_taa := false
var _worker: Thread


func _ready() -> void:
	var saved := settings.read_file(settings_file)
	Settings.memory_tier = settings.requested_memory_tier
	if saved:
		settings.apply_window(get_window())
		settings.apply_frame_limits()
	I18n.set_language(settings.language)
	theme = UI.Style.academy_theme()
	_roster = Roster.discover()
	add_child(title)
	title.setup(_roster.size(), settings, settings_file)
	title.entry_requested.connect(begin_entry)
	title.career_requested.connect(open_career)
	title.settings_requested.connect(open_settings)
	title.quit_requested.connect(get_tree().quit)
	# The local service stops on tree exit. Keep its parent alive across the
	# scene swap and transfer responsibility for closing it to the game.
	season.name = "CareerSession"
	get_tree().root.add_child.call_deferred(season)
	add_child(_music)
	add_to_group(Settings.MUSIC_GROUP)
	set_music_mix(settings.music_volume, settings.music_muted)
	_music.finished.connect(_ambient)
	_ambient()


func _ambient() -> void:
	_music.start(_catalog.next_ambient(14 * 60), 0.0)
	if _music.stream:
		_music.fade(db_to_linear(-12.0), .65)


func set_music_mix(volume: float, muted: bool) -> void:
	_music.mix = 0.0 if muted else clampf(volume, 0.0, 1.0)


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST or not loading or _stage not in [Stage.BASE, Stage.SCENE]:
		return
	# Loading can wait on the main thread. Keep processing frames until
	# the worker finishes instead of blocking on it during tree shutdown.
	if get_tree().auto_accept_quit:
		get_tree().auto_accept_quit = false
		_quit_after_cancel = true
		cancel_entry()


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode
	if settings_page:
		if key not in [KEY_ESCAPE, KEY_O]:
			return
		settings_page.cancel()
	elif loading or _status:
		if key == KEY_ESCAPE:
			cancel_entry()
		elif not loading and key == KEY_O:
			open_settings()
		else:
			return
	elif career:
		if career.busy:
			get_viewport().set_input_as_handled()
			return
		if get_viewport().gui_get_focus_owner() is LineEdit and key != KEY_ESCAPE:
			return
		match key:
			KEY_ESCAPE, KEY_B: show_title()
			KEY_O: open_settings()
			_: return
	else:
		match key:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if get_viewport().gui_get_focus_owner() is Button:
					return
				begin_entry()
			KEY_B: open_career()
			KEY_O: open_settings()
			_: return
	get_viewport().set_input_as_handled()


func show_title() -> void:
	if loading or settings_page or (career and career.busy):
		return
	if career:
		career.hide()
		career.queue_free()
		career = null
	title.show()


func open_career() -> void:
	if loading or settings_page or career or _status:
		return
	title.hide()
	career = load(ACCOUNT).new()
	add_child(career)
	career.setup(self, season, _roster)


func open_settings() -> void:
	if loading or settings_page or (career and career.busy):
		return
	_clear_status()
	var origin: Node = title
	if career:
		origin = career
	var focus := get_viewport().gui_get_focus_owner()
	var index := origin.find_children("*", "Control", true, false).find(focus) if focus else -1
	var prior_tier := settings.requested_memory_tier
	if career:
		career.hide()
	title.hide()
	settings_page = SettingsPage.new()
	add_child(settings_page)
	settings_page.setup(null, settings_file, settings)
	settings_page.closed.connect(func() -> void:
		if prior_tier != settings.requested_memory_tier:
			settings.memory_source = "manual"
		settings_page.hide()
		settings_page.queue_free()
		settings_page = null
		_restore()
		if index >= 0:
			# Changing language may have rebuilt the controls in place.
			var controls := origin.find_children("*", "Control", true, false)
			if index < controls.size() and controls[index].is_visible_in_tree() and controls[index].focus_mode != FOCUS_NONE:
				controls[index].grab_focus())


func _clear_status() -> void:
	if _status:
		_status.hide()
		_status.queue_free()
		_status = null


func _restore() -> void:
	_clear_status()
	if career:
		career.restore_gallery()
		career.show()
	else:
		title.show()


func _panel() -> VBoxContainer:
	_clear_status()
	title.hide()
	if career:
		career.suspend_gallery()
		career.hide()
	_status = Backdrop.new()
	_status.title = I18n.t("title.window")
	_status.wash = .18
	add_child(_status)
	_status.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	_status.add_child(centre)
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var card := UI.card(centre, UI.WHITE, 26, false, 16)
	card.custom_minimum_size.x = 480
	return card


func cancel_entry() -> void:
	if loading:
		if _stage in [Stage.BASE, Stage.SCENE]:
			_cancelled = true
			_cancel.disabled = true
			_message.text = I18n.t("entry.cancelling")
	elif _status:
		_restore()


func _failure(error: Error, save_id: String, profile: int) -> void:
	_worker = null
	Regions.release()
	if _restore_taa:
		get_window().use_taa = true
		_restore_taa = false
	loading = false
	if _cancelled:
		print("Campus entry cancelled at ", Stage.find_key(_stage))
		if _quit_after_cancel:
			get_tree().auto_accept_quit = true
			get_tree().quit()
			return
		_restore()
		entry_cancelled.emit()
		return
	print("Campus entry failed at ", Stage.find_key(_stage), " (", error_string(error), ")")
	# Failure after a successful creation can only retry Resume. Leaving
	# the retry screen must not reopen the already-confirmed gallery.
	if career and season.snapshot and career.page == career.Page.NEW:
		season.save_state = Season.SaveListState.FAILED
		career.go(career.Page.SAVES)
	if _stage in [Stage.START_CAREER, Stage.OPEN_SAVE] and career:
		# Until the server confirms the save list, re-opening the book must
		# not accidentally expose a second Start after a dropped reply.
		if profile and season.available:
			season.save_state = Season.SaveListState.FAILED
		career.problem()
		_restore()
	else:
		var card := _panel()
		UI.heading(card, UI.Icons.CREST, I18n.t("entry.failed"))
		var unsupported := _stage == Stage.BASE and error == ERR_UNAVAILABLE and Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL
		UI.text(card, I18n.t("entry.format" if unsupported else "entry.help"), 18, UI.GREY, false, true)
		var row := UI.row(card)
		UI.button(row, I18n.t("settings.cancel"), cancel_entry, UI.Tone.LIGHT, true)
		UI.button(row, I18n.t("title.settings"), open_settings, UI.Tone.SOFT, true)
		UI.cta(row, I18n.t("entry.retry"), begin_entry.bind(save_id, profile)).grab_focus()
	entry_failed.emit(error)


func begin_entry(save_id := "", profile := 0) -> void:
	if loading or settings_page or _transferred or (career and career.busy):
		return
	loading = true
	_cancelled = false
	_stage = Stage.BASE
	Settings.memory_tier = settings.requested_memory_tier
	print("Campus graphics memory ", Settings.MemoryTier.find_key(Settings.memory_tier), " (", settings.memory_source, ")")
	var card := _panel()
	_message = UI.centered(card, I18n.t("entry.loading"), 24)
	var progress := ProgressBar.new()
	progress.indeterminate = true
	progress.show_percentage = false
	progress.custom_minimum_size.y = 9
	progress.add_theme_stylebox_override("background", UI.Style.box(UI.Style.EDGE, 5))
	progress.add_theme_stylebox_override("fill", UI.Style.box(UI.Style.LIME, 5))
	card.add_child(progress)
	_cancel = UI.button(card, I18n.t("settings.cancel"), cancel_entry, UI.Tone.LIGHT)
	# Draw the waiting panel before touching any part of the world.
	await get_tree().process_frame
	if _cancelled:
		_failure(ERR_SKIP, save_id, profile)
		return
	# TAA can allocate motion buffers as soon as geometry loads. Disable
	# it before reading the base, and restore it if entry is cancelled.
	_restore_taa = Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL and get_window().use_taa
	if _restore_taa:
		get_window().use_taa = false
	# In Godot 4.8, nested load() calls in a pool task can retain textures
	# after cancellation. An owned thread releases them when it is joined.
	_worker = Thread.new()
	var error := _worker.start(Regions.prepare)
	if error != OK:
		_failure(error, save_id, profile)
		return
	while _worker.is_alive():
		await get_tree().process_frame
	error = _worker.wait_to_finish()
	if _cancelled or error != OK:
		_failure(error, save_id, profile)
		return
	_stage = Stage.SCENE
	error = _worker.start(ResourceLoader.load.bind(ACADEMY, "PackedScene"))
	if error != OK:
		_failure(error, save_id, profile)
		return
	while _worker.is_alive():
		await get_tree().process_frame
	var packed := _worker.wait_to_finish() as PackedScene
	_worker = null # Thread keeps its last return value alive.
	if _cancelled or not packed or not packed.can_instantiate():
		_failure(ERR_FILE_CORRUPT, save_id, profile)
		return
	# Validate assets before a server mutation. Once submitted, finish that
	# operation exactly once. A lost reply returns to the refresh-saves UI.
	_cancel.hide()
	if profile or not save_id.is_empty():
		_stage = Stage.START_CAREER if profile else Stage.OPEN_SAVE
		_message.text = I18n.t("career.updating")
		var accepted := await season.start(profile) if profile else await season.resume(save_id)
		if not accepted:
			_failure(ERR_UNAUTHORIZED if season.unauthorized() else FAILED, save_id, profile)
			return
		save_id = season.snapshot.view.careerId
		profile = 0
	_stage = Stage.INSTANTIATE
	var academy := packed.instantiate()
	if not academy:
		_failure(ERR_CANT_CREATE, save_id, profile)
		return
	var tree := get_tree()
	var book := academy.get_node("Career")
	book.season = season
	book.settings_file = settings_file
	academy.get_node("Player").defer_initial_model = season.campus_snapshot != null
	academy.get_node("Player/Orbit").settings = settings
	academy.get_node("Music").inherit_ambient(_catalog, _music)
	# The Player, camera and music director check current_scene in _ready().
	# Set it after parenting but before any child's ready notification.
	academy.tree_entered.connect(func() -> void: tree.current_scene = academy, CONNECT_ONE_SHOT)
	_transferred = true
	tree.root.add_child(academy)
	settings.apply_graphics(tree.root)
	loading = false
	world_ready.emit(academy)
	queue_free()


func _exit_tree() -> void:
	if _transferred:
		return
	if _worker and _worker.is_started():
		_worker.wait_to_finish()
	if loading:
		Regions.release()
	if is_instance_valid(season):
		season.queue_free()
