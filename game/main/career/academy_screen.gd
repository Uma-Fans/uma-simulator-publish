## Route clicks and keys through the same state gate. Full-screen menus suspend
## campus rendering and input without discarding the book's current page.
extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")
const Book := preload("res://game/main/career/book.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Player := preload("res://game/main/player/player.gd")
const Guide := preload("res://game/main/ui/hud.gd")
const SettingsPage := preload("res://game/main/settings/settings_page.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const TitleScreen := preload("res://game/main/ui/title_screen.gd")

enum State { CAMPUS, OPEN, WAITING, WORKOUT, RACING, SETTINGS, TITLE }

var title: TitleScreen
var settings: SettingsPage
var suspended := false
var campus_3d_disabled := false
var _capture_mouse := true
var _book: Book
var _paper: Control
var player: Player
var guide: Guide


func _init(book: Book) -> void:
	_book = book


func setup(paper: Control, launched := false) -> void:
	_paper = paper
	player = _book.player
	guide = _book.guide
	# Tools also instantiate the campus inside their own viewports. Only the
	# actual game owns the desktop window, restores preferences and opens on the title screen.
	var standalone := not launched and _book.get_parent() == _book.get_tree().current_scene
	if standalone and player.orbit.settings.read_file(_book.settings_file):
		player.orbit.settings.apply_window(_book.get_window())
		player.orbit.settings.apply_graphics(_book.get_window())
	if standalone:
		I18n.set_language(player.orbit.settings.language)
	guide.settings_requested.connect(_campus_shortcut.bind(KEY_O))
	guide.shortcut_requested.connect(_campus_shortcut)
	if standalone:
		show_title()


func handle_input(event: InputEvent) -> void:
	if _book.state == State.RACING or not event is InputEventKey or event.echo:
		return
	var viewport := _book.get_viewport()
	var typing := viewport.gui_get_focus_owner() is LineEdit
	if _book.state == State.CAMPUS and event.physical_keycode == KEY_ALT:
		if not typing or not event.pressed:
			player.orbit.hold_pointer(event.location, event.pressed)
			viewport.set_input_as_handled()
		return
	if not event.pressed or (typing and event.physical_keycode != KEY_ESCAPE):
		return
	if _book.state == State.WAITING:
		viewport.set_input_as_handled()
		return
	if _book.state == State.TITLE:
		if not title or title.is_entering():
			viewport.set_input_as_handled()
			return
		match event.physical_keycode:
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				if viewport.gui_get_focus_owner() is Button:
					return
				viewport.set_input_as_handled()
				title.begin_campus_entry()
			KEY_B:
				viewport.set_input_as_handled()
				_open_career_from_title()
			KEY_O:
				viewport.set_input_as_handled()
				open_settings()
		return
	if _book.state == State.SETTINGS:
		if event.physical_keycode in [KEY_ESCAPE, KEY_O]:
			viewport.set_input_as_handled()
			settings.cancel()
		return
	if _book.state == State.WORKOUT:
		match event.physical_keycode:
			KEY_B, KEY_ESCAPE:
				viewport.set_input_as_handled()
				_book.field.pause()
			KEY_E:
				if _book.field.use_mark():
					viewport.set_input_as_handled()
			KEY_G:
				viewport.set_input_as_handled()
				_book.field.toggle_guide()
			KEY_T:
				viewport.set_input_as_handled()
				_book.field.travel()
		return
	if _book.state == State.CAMPUS:
		if guide.help_open or event.physical_keycode in [KEY_B, KEY_O, KEY_P, KEY_G, KEY_V,
				KEY_H, KEY_F1, KEY_TAB, KEY_1, KEY_2, KEY_3, KEY_4, KEY_R]:
			viewport.set_input_as_handled()
			_campus_shortcut(event.physical_keycode, event.shift_pressed)
		return
	if event.physical_keycode in [KEY_B, KEY_ESCAPE, KEY_O]:
		viewport.set_input_as_handled()
		if event.physical_keycode == KEY_O:
			open_settings()
		else:
			_book.hide_book()


# E and F are handled by the interaction owners after GUI routing.
func _campus_shortcut(key: Key, reverse := false) -> void:
	if _book.state != State.CAMPUS or _book.get_viewport().gui_get_focus_owner() is LineEdit:
		return
	if key == KEY_F1 or (guide.help_open and key in [KEY_ESCAPE, KEY_H]):
		guide.toggle_help()
		player.orbit.hold_pointer(player.orbit.HELP_POINTER, guide.help_open)
		player.process_mode = Node.PROCESS_MODE_DISABLED if guide.help_open else Node.PROCESS_MODE_INHERIT
		if key == KEY_H:
			guide.hide()
		return
	if guide.help_open:
		return
	match key:
		KEY_B: _book.show_book()
		KEY_O: open_settings()
		KEY_H: guide.visible = not guide.visible
		KEY_G: guide.step_destination(-1 if reverse else 1)
		KEY_V: guide.toggle_destination()
		KEY_R: player.reset_position()
		KEY_P, KEY_TAB, KEY_1, KEY_2, KEY_3, KEY_4:
			if not _book.can_switch_runner():
				return
			if key == KEY_P:
				_book.show_roster()
			elif key == KEY_TAB and player.roster.size() > 1:
				player.select_character(player.selected + (-1 if reverse else 1))
			elif key >= KEY_1 and key <= KEY_4:
				var index := guide.slot_index(key - KEY_1)
				if index >= 0 and index != player.selected:
					player.select_character(index)


func _suspend_campus() -> void:
	if suspended:
		return
	suspended = true
	campus_3d_disabled = _book.get_viewport().disable_3d
	_capture_mouse = player.orbit.release_for_menu()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	guide.get_parent().hide()
	# Full-screen menus cover the campus. Race and portrait viewports render independently.
	_book.get_viewport().disable_3d = true


func restore_campus(capture_cursor := _capture_mouse) -> void:
	if not suspended:
		return
	suspended = false
	_book.get_viewport().disable_3d = campus_3d_disabled
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.orbit.capture(capture_cursor)
	guide.get_parent().show()


func show_title() -> void:
	if _book.state == State.TITLE and is_instance_valid(title):
		title.show()
		return
	if _book.state == State.OPEN:
		_book.close_page()
	_suspend_campus()
	_book.state = State.TITLE
	title = TitleScreen.new()
	title.theme = Style.academy_theme()
	_book.add_child(title)
	title.setup(player.roster.size(), player.orbit.settings, _book.settings_file)
	title.campus_entering.connect(_on_title_entering)
	title.campus_entered.connect(_on_title_entered)
	title.career_requested.connect(_open_career_from_title)
	title.settings_requested.connect(open_settings)
	title.quit_requested.connect(func() -> void: _book.get_tree().quit())


func _drop_title() -> void:
	if is_instance_valid(title):
		title.hide()
		title.queue_free()
	title = null


func _on_title_entering() -> void:
	if _book.state != State.TITLE:
		return
	# Reveal the live 3D campus beneath the dissolving sunlit transition.
	_book.get_viewport().disable_3d = campus_3d_disabled
	guide.get_parent().show()


func _on_title_entered() -> void:
	if _book.state != State.TITLE:
		return
	_drop_title()
	restore_campus(true)
	_book.state = State.CAMPUS


func _open_career_from_title() -> void:
	if _book.state != State.TITLE:
		return
	_drop_title()
	_book.show_book()


func open_book() -> void:
	_suspend_campus()
	# Release the covered scene before the first live portrait creates
	# its render targets. Waiting for the race leaves both resident.
	if Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL:
		_book.trim_caches()
		var campus := _book.get_node_or_null("../Campus")
		if campus:
			campus.release_hidden_scenery()
	_book.state = State.OPEN
	_paper.show()


# Controls are rebuilt in the same order when the language changes.
func focus_index() -> int:
	var focus := _book.get_viewport().gui_get_focus_owner()
	return _paper.find_children("*", "Control", true, false).find(focus) if focus else -1


func restore_focus(index: int) -> void:
	if index < 0 or not _paper.is_visible_in_tree():
		return
	var controls := _paper.find_children("*", "Control", true, false)
	if index < controls.size() and controls[index].is_visible_in_tree() and controls[index].focus_mode != Control.FOCUS_NONE:
		controls[index].grab_focus()


func open_settings() -> void:
	if _book.state not in [State.TITLE, State.CAMPUS, State.OPEN]:
		return
	var origin := _book.state
	var index := focus_index()
	var prior := _book.get_viewport().gui_get_focus_owner()
	var prior_focus: WeakRef = weakref(prior) if prior else null
	if origin == State.CAMPUS:
		open_book()
	elif origin == State.TITLE and is_instance_valid(title):
		title.hide()
	# Hide the book intact so a draft skill purchase, search or sign-in survives.
	_paper.hide()
	_book.state = State.SETTINGS
	settings = SettingsPage.new()
	settings.theme = Style.academy_theme()
	_book.add_child(settings)
	settings.setup(player.orbit, _book.settings_file, player.orbit.settings)
	settings.closed.connect(func() -> void:
		settings.hide()
		settings.queue_free()
		settings = null
		if origin == State.TITLE:
			_book.state = State.TITLE
			if is_instance_valid(title):
				title.show()
		elif origin == State.CAMPUS:
			_book.state = State.OPEN
			_book.hide_book()
		else:
			_book.state = State.OPEN
			_paper.show()
			var focus: Control = prior_focus.get_ref() if prior_focus else null
			if focus and focus.is_visible_in_tree():
				focus.grab_focus()
			else:
				restore_focus(index))
