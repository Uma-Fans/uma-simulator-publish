extends CanvasLayer

const Portraits := preload("res://game/ui/character-portraits.gd")
const Style := preload("res://game/ui/meet-theme.gd")
const Grid := preload("res://game/ui/character-grid.gd")
const Lineup := preload("res://game/race/race-lineup.gd")
const Roster := preload("res://game/ui/character-roster.gd")
const Pace := preload("res://game/race/race-pace.gd")
const Profile := preload("res://game/race/race-profile.gd")

const STAT_KEYS := ["Speed", "Stamina", "Power", "Guts", "Wit"]

var _strategy_buttons: Array[Button] = []
var _strategy := Pace.Strategy.PACE
var _profile: Profile
var _profile_path := ""
var _player_portrait: TextureRect
var _player_name: Label
var _stat_ranks: Array[Label] = []
var _stat_rank_shells: Array[PanelContainer] = []
var _stat_values: Array[Label] = []
var _aptitude_box: HBoxContainer
var _strategy_hint: Label
var _create_race: Callable
var _restore_mouse := false
var _mudland := false
var _candidates: Array[Lineup.Rival] = []
var _last_picks: Array[Lineup.Rival] = []
var _grid := Grid.new()
var _lineup: VBoxContainer
var _count: Label
var _start_button: Button
var _grass_button: Button
var _mud_button: Button


func build(start: Callable, solo: Callable) -> void:
	_create_race = start
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	layer = 5
	hide()
	var screen := Control.new()
	screen.theme = Style.make()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(screen)
	screen.add_child(Style.scrim())
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(center)

	var content := Style.column(11)
	center.add_child(Style.card("Race entry", content, 960, 16, "Two laps  ·  Nine runners"))

	var columns := Style.row(14)
	content.add_child(columns)

	var rivals := Style.column(8)
	rivals.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(rivals)
	var tools := Style.row(7)
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	rivals.add_child(tools)
	var label := Style.label("Choose your rivals", 18, Style.INK)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tools.add_child(label)
	tools.add_child(Style.button("Clear", _clear))
	tools.add_child(Style.button("Auto-fill", _fill))
	_grid.configure(5, 108, 72, 236)
	_grid.select_mode = ItemList.SELECT_TOGGLE
	_grid.multi_selected.connect(_changed)
	rivals.add_child(_grid)

	var side := Style.column(6)
	var side_shell := PanelContainer.new()
	side_shell.custom_minimum_size.x = 266
	side_shell.add_theme_stylebox_override("panel", Style.box(Style.WHITE, Style.EDGE, 10, 12))
	side_shell.add_child(side)
	columns.add_child(side_shell)
	_count = Style.label("", 16, Style.GREEN_LIP)
	side.add_child(_count)
	_lineup = Style.column(4)
	side.add_child(_lineup)

	# Player stat strip modeled after Uma Musume trainee details
	content.add_child(_build_player_strip())

	var strategies := Style.row(7)
	strategies.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(strategies)
	strategies.add_child(Style.label("Style aptitude", 15, Style.TEXT))
	var styles := ButtonGroup.new()
	for index in Pace.NAMES.size():
		var button := Style.button(Pace.NAMES[index], _select_strategy.bind(index))
		button.toggle_mode = true
		button.button_group = styles
		button.theme_type_variation = &"ToggleButton"
		strategies.add_child(button)
		_strategy_buttons.append(button)
	_strategy_hint = Style.label("", 13, Style.MUTED)
	_strategy_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_strategy_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	strategies.add_child(_strategy_hint)

	var actions := Style.row(8)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(actions)
	var group := ButtonGroup.new()
	_grass_button = Style.button("Grassland", _set_surface.bind(false))
	_mud_button = Style.button("Mudland", _set_surface.bind(true))
	for pair in [[_grass_button, false], [_mud_button, true]]:
		var surface: Button = pair[0]
		surface.toggle_mode = true
		surface.button_group = group
		surface.theme_type_variation = &"ToggleButton"
		actions.add_child(surface)
		surface.set_pressed_no_signal(pair[1] == _mudland)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(spacer)
	actions.add_child(Style.button("Solo practice", _choose.bind(solo)))
	actions.add_child(Style.button("Cancel", close))
	_start_button = Style.button("Start race", _start, true)
	_start_button.custom_minimum_size.x = 128
	actions.add_child(_start_button)


func open(player_path: String) -> void:
	_restore_mouse = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _profile == null or _profile_path != player_path:
		_profile_path = player_path
		_profile = Profile.new(player_path, "Runner proxy")
		_strategy = _profile.preferred_style([0, 0, 0, 0]) as Pace.Strategy
	_refresh_player_strip(player_path)
	for index in Pace.NAMES.size():
		_strategy_buttons[index].text = "%s  %s" % [tr(Pace.NAMES[index]), _profile.styles[index]]
	_select_strategy(_strategy)
	_candidates = Lineup.available(player_path)
	_grid.clear()
	for rival in _candidates:
		_grid.add_profile(rival.display_title(), rival.path)
	for previous in _last_picks:
		for index in _candidates.size():
			if _candidates[index].title == previous.title and _candidates[index].path == previous.path:
				_grid.select(index, false)
				break
	_fill()
	show()
	get_tree().paused = true
	_grid.grab_focus()


func selected_rivals() -> Array[Lineup.Rival]:
	var rivals: Array[Lineup.Rival] = []
	for index in _grid.get_selected_items():
		rivals.append(_candidates[index])
	return rivals


func close() -> void:
	hide()
	get_tree().paused = false
	if _restore_mouse and get_window().has_focus():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _build_player_strip() -> PanelContainer:
	var strip := PanelContainer.new()
	strip.add_theme_stylebox_override("panel", Style.box(Style.WHITE, Style.EDGE, 9, 12))
	var line := Style.row(12)
	line.alignment = BoxContainer.ALIGNMENT_CENTER

	# Identity + turf/dirt/sprint chips
	var id_col := Style.column(5)
	id_col.custom_minimum_size.x = 240
	var name_row := Style.row(8)
	name_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_player_portrait = TextureRect.new()
	_player_portrait.custom_minimum_size = Vector2(34, 38)
	_player_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_player_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	name_row.add_child(Style.portrait_frame(_player_portrait, true))
	_player_name = Style.label("", 16, Style.INK)
	_player_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_player_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(_player_name)
	id_col.add_child(name_row)

	_aptitude_box = Style.row(5)
	id_col.add_child(_aptitude_box)
	line.add_child(id_col)

	# Green-header 5-stat table
	var table_frame := PanelContainer.new()
	table_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var frame_skin := Style.box(Style.WHITE, Style.ACCENT, 0, 9)
	frame_skin.set_border_width_all(2)
	table_frame.clip_contents = true
	table_frame.add_theme_stylebox_override("panel", frame_skin)

	var table := Style.column(0)
	var header_shell := PanelContainer.new()
	var header_skin := Style.box(Color("#67C728"), Color.TRANSPARENT, 0, 0)
	header_skin.content_margin_top = 3
	header_skin.content_margin_bottom = 3
	header_shell.add_theme_stylebox_override("panel", header_skin)
	var header_row := Style.row(0)
	for i in STAT_KEYS.size():
		if i > 0:
			var div := ColorRect.new()
			div.color = Color(1, 1, 1, 0.45)
			div.custom_minimum_size.x = 1
			header_row.add_child(div)
		var lbl := Style.label(STAT_KEYS[i], 12, Style.WHITE)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header_row.add_child(lbl)
	header_shell.add_child(header_row)
	table.add_child(header_shell)

	var val_row := Style.row(0)
	_stat_ranks.clear()
	_stat_rank_shells.clear()
	_stat_values.clear()
	for i in STAT_KEYS.size():
		if i > 0:
			var div := ColorRect.new()
			div.color = Color("#E6DDD0")
			div.custom_minimum_size.x = 1
			val_row.add_child(div)
		var cell := MarginContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("margin_left", 4)
		cell.add_theme_constant_override("margin_right", 4)
		cell.add_theme_constant_override("margin_top", 4)
		cell.add_theme_constant_override("margin_bottom", 4)
		var inner := Style.row(5)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER
		var rank_shell := PanelContainer.new()
		rank_shell.custom_minimum_size = Vector2(25, 25)
		rank_shell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var rank_lbl := Style.label("G+", 11, Style.WHITE)
		rank_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rank_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		rank_shell.add_child(rank_lbl)
		_stat_rank_shells.append(rank_shell)
		_stat_ranks.append(rank_lbl)
		inner.add_child(rank_shell)

		var nums := Style.column(-2)
		var v_lbl := Style.label("0", 15, Style.INK)
		var c_lbl := Style.label("/1200", 10, Style.MUTED)
		nums.add_child(v_lbl)
		nums.add_child(c_lbl)
		_stat_values.append(v_lbl)
		inner.add_child(nums)
		cell.add_child(inner)
		val_row.add_child(cell)
	table.add_child(val_row)
	table_frame.add_child(table)
	line.add_child(table_frame)
	strip.add_child(line)
	return strip


func _refresh_player_strip(player_path: String) -> void:
	_player_portrait.texture = Portraits.for_node(self, player_path)
	_player_name.text = Roster.display_name(player_path)
	for child in _aptitude_box.get_children():
		_aptitude_box.remove_child(child)
		child.queue_free()
	_aptitude_box.add_child(Style.aptitude_chip("Turf", _profile.surfaces[0], true))
	_aptitude_box.add_child(Style.aptitude_chip("Dirt", _profile.surfaces[1], true))
	_aptitude_box.add_child(Style.aptitude_chip("Sprint", _profile.sprint, true))

	var values := [_profile.speed, _profile.stamina, _profile.power, _profile.guts, _profile.wit]
	for i in values.size():
		var rank := Style.stat_rank(values[i])
		_stat_values[i].text = str(roundi(values[i]))
		_stat_ranks[i].text = rank
		var badge_skin := Style.box(Style.stat_rank_color(rank), Style.WHITE, 0, 6)
		badge_skin.set_border_width_all(1)
		_stat_rank_shells[i].add_theme_stylebox_override("panel", badge_skin)


func _changed(index: int, chosen: bool) -> void:
	if chosen and _grid.get_selected_items().size() > Lineup.RIVALS:
		_grid.deselect(index)
	_update_lineup()


func _update_lineup() -> void:
	for child in _lineup.get_children():
		_lineup.remove_child(child)
		child.queue_free()
	var picks := selected_rivals()
	_count.text = tr("%d / %d rivals") % [picks.size(), Lineup.RIVALS]
	for index in Lineup.RIVALS:
		var row_shell := PanelContainer.new()
		var entry := Style.row(7)
		entry.alignment = BoxContainer.ALIGNMENT_CENTER
		entry.custom_minimum_size.y = 24
		entry.add_child(Style.gate_badge(index + 2))
		if index >= picks.size():
			row_shell.add_theme_stylebox_override("panel", Style.box(Style.WELL, Style.EDGE, 2, 7))
			entry.add_child(Style.label("Open spot", 13, Style.MUTED))
			row_shell.add_child(entry)
			_lineup.add_child(row_shell)
			continue
		row_shell.add_theme_stylebox_override("panel", Style.box(Style.PANEL, Style.EDGE, 2, 7))
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(24, 26)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = Portraits.for_node(self, picks[index].path)
		entry.add_child(icon)
		var name_label := Style.label(picks[index].display_title(), 13, Style.TEXT)
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		entry.add_child(name_label)
		row_shell.add_child(entry)
		_lineup.add_child(row_shell)
	_start_button.disabled = picks.size() != Lineup.RIVALS


func _clear() -> void:
	_grid.deselect_all()
	_update_lineup()


func _fill() -> void:
	var remaining := Lineup.RIVALS - _grid.get_selected_items().size()
	for index in _candidates.size():
		if remaining <= 0:
			break
		if not _grid.is_selected(index):
			_grid.select(index, false)
			remaining -= 1
	_update_lineup()


func _select_strategy(value: Pace.Strategy) -> void:
	_strategy = value
	_strategy_buttons[value].set_pressed_no_signal(true)
	_strategy_hint.text = tr("%s.  This style is fixed for both laps.") % tr(Pace.PLAN[value])


func _set_surface(mudland: bool) -> void:
	_mudland = mudland
	if _grass_button != null:
		_grass_button.set_pressed_no_signal(not mudland)
	if _mud_button != null:
		_mud_button.set_pressed_no_signal(mudland)


func _start() -> void:
	var picks := selected_rivals()
	if picks.size() == Lineup.RIVALS:
		_last_picks = picks
		close()
		_create_race.call(_mudland, picks, _strategy)


func _choose(action: Callable) -> void:
	close()
	action.call()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()
