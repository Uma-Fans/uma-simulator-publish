extends Control

# 游戏入口主菜单（run/main_scene）：拆分为「登录界面（特雷森学园）」与「赛马娘角色选择界面」两步流程。
const Language := preload("res://game/app/game-language.gd")
const Session := preload("res://game/app/game-session.gd")
const Style := preload("res://game/ui/meet-theme.gd")
const Roster := preload("res://game/ui/character-roster.gd")
const AccountForm := preload("res://game/ui/account-form.gd")
const CharacterGrid := preload("res://game/ui/character-grid.gd")
const RunnerProfileCard := preload("res://game/ui/runner-profile-card.gd")
const Background := preload("res://art/race/meet-background.jpg")
const CAMPUS := "res://game/campus/campus-walk.tscn"

var _character_path := ""
var _paths: Array[String] = []
var _login_view: CenterContainer
var _runner_view: CenterContainer
var _roster_grid: CharacterGrid
var _profile_card: RunnerProfileCard
var _account_label: Label


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	theme = Style.make()
	var backdrop := TextureRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.texture = Background
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	add_child(Style.scrim(0.32))

	_build_login_view()
	_build_runner_view()
	_show_login_view()

	_paths = Roster.paths()
	for path in _paths:
		_roster_grid.add_profile(Roster.display_name(path), path)
	_roster_grid.add_profile(Roster.display_name(""), "")
	var initial := Session.character_path if Session.character_selected else (_paths[0] if not _paths.is_empty() else "")
	_set_character(initial)


func _build_login_view() -> void:
	_login_view = CenterContainer.new()
	_login_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_login_view)

	var layout := Style.column(18)
	layout.alignment = BoxContainer.ALIGNMENT_CENTER
	_login_view.add_child(layout)

	var title := Style.label("TRACEN ACADEMY", 54, Style.WHITE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_outline_color", Color("#4A2B13"))
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_shadow_color", Color(0.25, 0.14, 0.06, 0.55))
	title.add_theme_constant_override("shadow_offset_y", 4)
	layout.add_child(title)

	var account_form := AccountForm.new()
	account_form.continue_requested.connect(_show_runner_view)
	layout.add_child(Style.card("Player account", account_form, 420, 18))


func _build_runner_view() -> void:
	_runner_view = CenterContainer.new()
	_runner_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_runner_view)

	var shell := Style.column(12)
	shell.custom_minimum_size.x = 1040
	_runner_view.add_child(shell)

	# Top navigation strip
	var top_bar := Style.row(10)
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	var back_btn := Style.button("Back to login", _show_login_view)
	top_bar.add_child(back_btn)

	var academy_badge := Style.pill("TRACEN ACADEMY", Style.WHITE, Style.GREEN_LIP, Style.ACCENT)
	top_bar.add_child(academy_badge)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(spacer)

	var account_chip := PanelContainer.new()
	var chip_skin := Style.box(Style.WHITE, Style.EDGE, 0, 999)
	chip_skin.content_margin_left = 12
	chip_skin.content_margin_right = 12
	chip_skin.content_margin_top = 4
	chip_skin.content_margin_bottom = 4
	account_chip.add_theme_stylebox_override("panel", chip_skin)
	_account_label = Style.label("", 12, Style.TEXT)
	account_chip.add_child(_account_label)
	top_bar.add_child(account_chip)
	top_bar.add_child(Style.button("中文 / EN", Language.toggle))
	shell.add_child(top_bar)

	# Two-column runner selection + detailed profile card
	var columns := Style.row(16)
	shell.add_child(columns)

	var left_col := Style.column(10)
	_roster_grid = CharacterGrid.new()
	_roster_grid.configure(4, 114, 82, 430)
	_roster_grid.item_selected.connect(_on_grid_selected)
	_roster_grid.item_activated.connect(_on_grid_activated)
	left_col.add_child(_roster_grid)
	columns.add_child(Style.card("Choose your runner", left_col, 505, 14))

	var right_col := Style.column(12)
	_profile_card = RunnerProfileCard.new()
	_profile_card.setup(false)
	right_col.add_child(_profile_card)

	var hint := Style.label("Find the training oval on campus and press G at the start line.", 13, Style.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right_col.add_child(hint)

	var enter_btn := Style.button("Enter Academy", _enter, true)
	enter_btn.custom_minimum_size.y = 46
	right_col.add_child(enter_btn)
	columns.add_child(Style.card("Runner profile", right_col, 515, 16))


func _show_login_view() -> void:
	_login_view.show()
	_runner_view.hide()


func _show_runner_view() -> void:
	_refresh_account_badge()
	_login_view.hide()
	_runner_view.show()
	_roster_grid.grab_focus()
	_roster_grid.ensure_current_is_visible()


func _refresh_account_badge() -> void:
	if _account_label == null:
		return
	_account_label.text = tr("Guest") if Session.account_name.is_empty() else (tr("Signed in as %s") % Session.account_name)


func _on_grid_selected(index: int) -> void:
	var path := _path_at(index)
	_set_character(path)


func _on_grid_activated(index: int) -> void:
	_set_character(_path_at(index))
	_enter()


func _path_at(index: int) -> String:
	if index >= 0 and index < _paths.size():
		return _paths[index]
	return ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _roster_grid != null:
		for index in _paths.size():
			_roster_grid.set_item_text(index, Roster.display_name(_paths[index]))
		if _roster_grid.item_count > _paths.size():
			_roster_grid.set_item_text(_paths.size(), Roster.display_name(""))
		_refresh_account_badge()


func _set_character(path: String) -> void:
	_character_path = path
	if _roster_grid != null:
		var idx := _paths.find(path)
		if idx < 0:
			idx = _paths.size()
		if idx >= 0 and idx < _roster_grid.item_count:
			_roster_grid.select(idx)
	if _profile_card != null:
		_profile_card.display(path)


func _enter() -> void:
	Session.character_path = _character_path
	Session.character_selected = true
	get_tree().change_scene_to_file(CAMPUS)
