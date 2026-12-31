## A separate, server-free check. Run with --fixed-fps 60. On Metal it also
## saves the title, campus, interactions and settings in backend/target/ui/.
extends "res://tools/walk/walk_driver.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")
const Book := preload("res://game/main/career/book.gd")
const Life := preload("res://game/main/npc/campus_life.gd")
const Overlay := preload("res://game/main/ui/shared/overlay.gd")
const OUTPUT := "res://backend/target/ui/"
var book: Book
var guide: Book.Guide
var life: Life
var _visual := DisplayServer.get_name() != "headless"


func _run() -> void:
	var game := _start_game()
	book = game.get_node("Career")
	guide = book.guide
	life = game.get_node("CampusLife")
	book.settings_file = "user://hud-check-%s.cfg" % OS.get_process_id()
	book.season.save_root = book.settings_file + "-unused"
	if _visual:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	await _ticks(8)
	_check(book.state == Book.State.CAMPUS, "Tools bypass the title")
	_clock_marks(game)
	await _title()
	await _ticks(15)
	await _capture("walk")
	await _typing()
	await _pointers()
	await _runners()
	await _targets()
	await _confirmation()
	_check(not FileAccess.file_exists(book.settings_file), "No saved settings changed")
	print("Campus HUD: %d/%d passed" % [checks - failed, checks])
	quit(int(failed > 0))


func _clock_marks(game: Node) -> void:
	var weather := game.get_node("Weather")
	_check(guide._weather == weather, "Campus clock reads the local weather")
	var previous = weather.state
	weather.state = weather.WeatherState.new()
	_check(Overlay._clock_mark(14, weather) == "sun" and Overlay._clock_mark(18, weather) == "twilight"
			and Overlay._clock_mark(22, weather) == "moon", "Dry skies retain time-of-day icons")
	weather.state.cloud = .67
	_check(Overlay._clock_mark(14, weather) == "cloudy", "Clouds replace the sun")
	weather.state.rain = .64
	_check(Overlay._clock_mark(18, weather) == "rain", "Rain takes priority over clouds")
	weather.state.snow = .71
	_check(Overlay._clock_mark(22, weather) == "snow", "The stronger storm wins a transition")
	weather.state = previous
	for key in ["cloudy", "rain", "snow"]:
		_check(Overlay.Icons.mark(key).get_width() > 0, "Weather art for " + key)


func _title() -> void:
	book.screen.show_title()
	await _capture("title")
	_isolated(Book.State.TITLE)
	var options := book.screen.title._rail.get_child(1) as Button
	options.grab_focus()
	_tap(KEY_ENTER)
	_check(book.state == Book.State.SETTINGS, "Focused title action takes priority over entry")
	_tap(KEY_ESCAPE)
	_tap(KEY_O)
	_check(book.state == Book.State.SETTINGS, "O on title")
	_tap(KEY_ESCAPE)
	_check(book.state == Book.State.TITLE and book.screen.title.visible, "Settings returns to title")
	_tap(KEY_B)
	_check(book.state == Book.State.OPEN and book.page == Book.Page.SIGN_IN, "B on title")
	var edit := book.find_children("*", "LineEdit", true, false)[0] as LineEdit
	edit.grab_focus()
	_tap(KEY_O)
	_tap(KEY_B)
	_isolated(Book.State.OPEN)
	edit.release_focus()
	book.lock()
	_isolated(Book.State.WAITING)
	book.unlock(true)
	book.screen.show_title()
	await process_frame
	_tap(KEY_SPACE)
	if _visual:
		_tap(KEY_B)
		_tap(KEY_O)
		_check(book.state == Book.State.TITLE, "No menu during the entry transition")
		await _ticks(45)
	_check(book.state == Book.State.CAMPUS and player.orbit.looking and not root.disable_3d,
			"Space enters a live campus exactly once")
	for trigger in ["Enter", "Click"]:
		book.screen.show_title()
		await process_frame
		if trigger == "Enter":
			_tap(KEY_ENTER)
		else:
			_click_at(Vector2(180, 220))
		if _visual:
			await _ticks(45)
		_check(book.state == Book.State.CAMPUS and player.orbit.looking and not root.disable_3d,
				trigger + " on the artwork enters campus")


func _isolated(origin: Book.State) -> void:
	var before: int = player.selected
	var goal := guide.destination
	var looking: bool = player.orbit.looking
	for key in [KEY_ALT, KEY_2, KEY_F1, KEY_V, KEY_H, KEY_F, KEY_G]:
		_tap(key)
	_check(book.state == origin and player.selected == before and guide.destination == goal
			and not guide.help_open and guide.visible and player.orbit.looking == looking,
			"No campus shortcuts through " + Book.State.keys()[origin])


func _typing() -> void:
	var edit := LineEdit.new()
	guide.add_child(edit)
	edit.grab_focus()
	var origin: Vector3 = player.position
	_isolated(Book.State.CAMPUS)
	for key in [KEY_B, KEY_O, KEY_P, KEY_R, KEY_E, KEY_C, KEY_SPACE, KEY_1, KEY_3, KEY_4]:
		_tap(key)
	_key(KEY_T, true)
	_key(KEY_W, true)
	await _ticks(5)
	_check(book.state == Book.State.CAMPUS and edit.has_focus() and not life.clock.fast
			and player.position.distance_to(origin) < .02 and not player.ground.airborne
			and player.selected == (0 if player.roster.size() else -1), "Typing cannot move or switch runners")
	_key(KEY_W, false)
	_key(KEY_T, false)
	edit.release_focus()
	edit.queue_free()


func _pointers() -> void:
	_alt(KEY_LOCATION_LEFT, true)
	_check(not player.orbit.looking, "Left Alt shows cursor")
	_alt(KEY_LOCATION_RIGHT, true)
	_alt(KEY_LOCATION_LEFT, false)
	_check(not player.orbit.looking, "Right Alt keeps cursor")
	_click(guide.get_node("Guide"))
	_check(guide.destination == 0, "Click starts the tracker")
	_alt(KEY_LOCATION_RIGHT, false)
	_check(player.orbit.looking, "Last Alt release recaptures")
	_tap(KEY_G)
	_tap(KEY_V)
	_check(guide.destination == -1, "V hides the tracker")
	_tap(KEY_V)
	_check(guide.destination == 1, "V recalls the second goal")
	_tap(KEY_G, true)
	_check(guide.destination == 0, "Shift+G steps back")
	_tap(KEY_G)
	_key(KEY_T, true)
	await _ticks(4)
	await _capture("guide")
	_key(KEY_T, false)
	_tap(KEY_ESCAPE)
	_key(KEY_ALT, true)
	_click(guide.get_node("Controls"))
	_key(KEY_ALT, false)
	_check(guide.help_open and not player.orbit.looking, "Help owns the visible cursor")
	var time := life.clock.minutes
	_tap(KEY_G)
	_tap(KEY_B)
	_key(KEY_T, true)
	await _ticks(3)
	_key(KEY_T, false)
	_check(life.clock.minutes == time and guide.destination == 1 and book.state == Book.State.CAMPUS,
			"Controls sheet consumes campus commands")
	await _capture("controls")
	_tap(KEY_ESCAPE)
	_check(not guide.help_open and not player.orbit.looking, "Esc closes help without recapture")
	_tap(KEY_ESCAPE)
	_tap(KEY_F1)
	_tap(KEY_F1)
	_check(not guide.help_open and player.orbit.looking, "F1 toggles and restores capture")
	_alt(KEY_LOCATION_LEFT, true)
	_tap(KEY_F1)
	_tap(KEY_ESCAPE)
	_check(not guide.help_open and not player.orbit.looking, "Alt keeps cursor after closing help")
	_alt(KEY_LOCATION_LEFT, false)
	_check(player.orbit.looking, "Esc did not change the pre-Alt mode")
	_key(KEY_ALT, true)
	_click(guide.get_node("Settings"))
	_key(KEY_ALT, false)
	_check(book.state == Book.State.SETTINGS and not player.orbit.looking, "Alt release cannot capture a menu")
	_isolated(Book.State.SETTINGS)
	await _capture("settings")
	_tap(KEY_ESCAPE)
	_check(book.state == Book.State.CAMPUS and player.orbit.looking, "Restore pre-Alt mode after closing menu")
	_tap(KEY_H)
	_tap(KEY_F1)
	_tap(KEY_ESCAPE)
	_check(not guide.visible and not guide.help_open, "Help restores a hidden HUD")
	_tap(KEY_H)
	_tap(KEY_V)


func _runners() -> void:
	var count: int = mini(4, player.roster.size())
	if count == 0:
		_check(guide.get_node("Roster").disabled and guide.slot_index(0) == -1, "Rig has no slots")
		return
	for i in range(count - 1, -1, -1):
		_tap((KEY_1 + i) as Key)
		_check(player.selected == i and guide.slot_index(i) == i, "Stable slot " + str(i + 1))
	_tap(KEY_TAB, true)
	_check(player.selected == player.roster.size() - 1 and guide.slot_index(count - 1) == player.selected, "Final group")
	_tap(KEY_TAB)
	await process_frame
	_key(KEY_ALT, true)
	_click(guide.get_node("RunnerSlots/Slot%d" % count))
	_check(player.selected == count - 1 and not player.orbit.looking, "Click the last shown runner")
	_click(guide.get_node("Roster"))
	_key(KEY_ALT, false)
	_check(book.state == Book.State.OPEN and book.page == Book.Page.SWITCH, "Click the roster")
	_tap(KEY_ESCAPE)
	_tap(KEY_1)
	_key(KEY_ALT, true)
	_click(guide.get_node("Career"))
	_key(KEY_ALT, false)
	_check(book.state == Book.State.OPEN and book.page == Book.Page.SIGN_IN, "Click career")
	_tap(KEY_ESCAPE)
	player.career_locked = true
	guide.career_turn = 3
	_tap(KEY_2)
	_tap(KEY_TAB)
	_tap(KEY_P)
	_check(player.selected == 0 and guide.slot_index(0) == -1 and guide.get_node("Roster").disabled
			and book.state == Book.State.CAMPUS, "Locked trainee ignores all switches")
	await _capture("trainee")
	player.career_locked = false
	guide.career_turn = 0


func _targets() -> void:
	_tap(KEY_R)
	_key(KEY_W, true)
	_accelerate(true)
	await _ticks(42)
	await _capture("running")
	_key(KEY_W, false)
	_accelerate(false)
	_tap(KEY_R)
	player.global_position = Vector3(6.36, .105, -68.3)
	player.facing.rotation.y = -PI * .5
	player.orbit.rotation.y = PI * .5
	await _ticks(10)
	_check(player.activity.prompt() == I18n.t("campus.action.sit") and not life.nearby, "Courtyard bench selected")
	await _capture("object")
	_tap(KEY_F)
	await _ticks(3)
	_check(player.activity.mode == Book.Player.Mode.FURNITURE, "F uses the actual bench")
	_tap(KEY_R)
	player.global_position = Vector3(6.36, .105, -68.3)
	player.facing.rotation.y = -PI * .5
	player.orbit.rotation.y = PI * .5
	# Put one real walker in conversation range, beside the same seat.
	var friend := life.walkers[1]
	friend.position = player.position + Vector3(-.75, 0, -1.45)
	await _ticks(6)
	_check(life.nearby == 1 and player.activity.prompt() == I18n.t("campus.action.sit"), "Two simultaneous targets")
	await _capture("prompts")
	_tap(KEY_F)
	await _ticks(14)
	_check(not guide.prompts.greeting.is_empty() and player.activity.mode == Book.Player.Mode.GROUND,
			"F greets without using the bench")
	await _capture("greeting")
	_tap(KEY_E)
	await _ticks(4)
	_check(player.activity.mode == Book.Player.Mode.FURNITURE, "E uses bench during the greeting")
	_tap(KEY_R)


func _confirmation() -> void:
	if DisplayServer.get_name() in ["headless", "embedded"]:
		# A mode change exercises the real dialog without resizing the
		# embedded viewport. check_settings.gd separately tests sizes.
		_tap(KEY_O)
		await process_frame
		var page := book.screen.settings
		var before := root.size
		page._draft.window_mode = Window.MODE_MAXIMIZED
		page._apply()
		_check(page._confirm != null, "Display confirmation")
		await _capture("display-confirm")
		_check(root.size == before, "Confirmation preserves the test viewport")
		_tap(KEY_ESCAPE)
		_tap(KEY_ESCAPE)


func _alt(location: KeyLocation, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_ALT
	event.keycode = KEY_ALT
	event.location = location
	event.pressed = down
	root.push_input(event, true)


func _click(item: Control) -> void:
	_click_at(item.get_global_rect().get_center())


func _click_at(at: Vector2) -> void:
	for down in [true, false]:
		var mouse := InputEventMouseButton.new()
		mouse.position = at
		mouse.button_index = MOUSE_BUTTON_LEFT
		mouse.pressed = down
		root.push_input(mouse, true)


func _capture(label: String) -> void:
	if not _visual:
		return
	while book.portraits.is_processing():
		await process_frame
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(OUTPUT + label + ".png") == OK, "Saved " + label)
