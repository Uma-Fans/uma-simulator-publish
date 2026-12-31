extends "res://game/main/ui/shared/backdrop.gd"

signal closed

const I18n := preload("res://game/main/i18n/i18n.gd")
const UI := preload("res://game/main/ui/shared/widgets.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const Form := preload("res://game/main/settings/settings_form.gd")
const CONFIRM_SECONDS := 15

var _orbit: SpringArm3D
var _current: Settings
var _path: String
var _previous: Settings
var _previous_position: Vector2i
var _draft: Settings
var _form: Form
var _content := Control.new()
var _dock: HBoxContainer
var _language: OptionButton
var _language_label: Label
var _reset: Button
var _cancel: Button
var _apply_button: Button
var _status: Label
var _status_key := "settings.pending"
var _confirm_title: Label
var _revert_button: Button
var _keep: Button
var _confirm: CenterContainer
var _countdown: Label
var _time_left: ProgressBar
var _deadline: int


func setup(orbit: SpringArm3D, path: String, current: Settings) -> void:
	name = "SettingsPage"
	navigation = true
	wash = .31
	_orbit = orbit
	_current = current
	_path = path
	_previous = current.duplicate()
	_previous.language = I18n.language()
	_previous.sync_window(get_window())
	_previous_position = get_window().position
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_content)
	_content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var header := UI.row(_content)
	header.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	header.offset_bottom = TOP - 3
	header.offset_right = -26
	header.alignment = BoxContainer.ALIGNMENT_END
	_language_label = UI.text(header, "", 18, UI.INK, true)
	_language = Form.language_picker(header)
	_reset = UI.button(header, "", _defaults, UI.Tone.LIGHT, false, Icons.mark("reset"))
	_reset.size_flags_vertical = SIZE_SHRINK_CENTER
	_dock = UI.row(_content, 12)
	_dock.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_dock.offset_top = -DOCK + 11
	_dock.offset_bottom = -15
	UI.icon(_dock, Icons.mark("local"), 31)
	_status = UI.text(_dock, "", 16, UI.GREY, true, true)
	_cancel = UI.button(_dock, "", cancel, UI.Tone.LIGHT, false, Icons.mark("back"), 18)
	_apply_button = UI.cta(_dock, "", _apply, UI.Tone.ACTION, Icons.mark("check"))
	_apply_button.custom_minimum_size.x = 212
	_draft = _previous.duplicate()
	I18n.events.language_changed.connect(_translate)
	_translate()
	resized.connect(_fit)
	get_window().size_changed.connect(_window_resized)
	set_process(false)


static func _caption(button: Button, key: String) -> void:
	button.text = I18n.t(key)
	button.accessibility_name = button.text


func _translate() -> void:
	_draft.language = I18n.language()
	title = I18n.t("title.settings")
	_language.select(I18n.LANGUAGES.find(_draft.language))
	_language_label.text = I18n.t("settings.language")
	_language.accessibility_name = _language_label.text
	_caption(_reset, "settings.defaults")
	_caption(_cancel, "settings.cancel")
	_cancel.tooltip_text = _cancel.text + "  (Esc)"
	_caption(_apply_button, "settings.apply")
	_status.text = I18n.t(_status_key)
	if _confirm:
		_confirm_title.text = I18n.t("settings.confirm")
		_caption(_revert_button, "settings.revert")
		_caption(_keep, "settings.keep")
	else:
		_edit()
	queue_redraw()


func _fit() -> void:
	var margin := maxf(36, floorf((size.x - 1160) / 2.0))
	_dock.offset_left = margin
	_dock.offset_right = -margin
	_form.offset_left = margin
	_form.offset_right = -margin
	var gap := maxf(12, floorf((size.y - TOP - DOCK - 595) / 2.0))
	_form.offset_top = TOP + gap
	_form.offset_bottom = -DOCK - gap


func _edit() -> void:
	var previous := _form
	if _form:
		_form.hide()
		_form.queue_free()
	_form = Form.new()
	_content.add_child(_form)
	_form.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_form.setup(_orbit, _draft)
	_form.memory_changed.connect(_memory_notice)
	_memory_notice()
	if previous:
		_form.restore_preview(previous)
	_fit()


func _defaults() -> void:
	_draft = Settings.new()
	_draft.requested_memory_tier = Settings.suggested_tier(RenderingServer.get_video_adapter_name())
	if _draft.language == I18n.language():
		_edit()
	else:
		I18n.set_language(_draft.language)
	_draft.apply_music(get_viewport())
	_draft.apply_weather_volume(get_viewport())
	_memory_notice("settings.reset")


func _memory_notice(otherwise := "settings.pending") -> void:
	var restart := _orbit and _draft.requested_memory_tier != Settings.memory_tier
	if _draft.requested_memory_tier == Settings.MemoryTier.EXPERIMENTAL:
		_message("settings.memory_limits_restart" if restart else "settings.memory_limits")
	elif restart:
		_message("settings.memory_restart")
	else:
		_message(otherwise)


func _window_changed() -> bool:
	return _draft.window_mode != _previous.window_mode or (
			_draft.window_mode == Window.MODE_WINDOWED and _draft.window_size != _previous.window_size)


func _window_resized() -> void:
	# Follow a manual resize without losing a resolution chosen in the dropdown.
	if not _content.visible or not is_visible_in_tree():
		return
	var pending := _window_changed()
	_previous.sync_window(get_window())
	if not pending:
		_draft.sync_window(get_window())
	_form.refresh_window()


func _message(key: String, error := false) -> void:
	_status_key = key
	_status.text = I18n.t(key)
	_status.add_theme_color_override("font_color", Color("b64127") if error else UI.GREY)


func cancel() -> void:
	if _confirm:
		_revert()
	else:
		I18n.events.language_changed.disconnect(_translate)
		I18n.set_language(_previous.language)
		_previous.apply_music(get_viewport())
		_previous.apply_weather_volume(get_viewport())
		closed.emit()


func _apply() -> void:
	if not _window_changed():
		_save()
		return
	_previous_position = get_window().position
	_content.hide()
	navigation = false
	queue_redraw()
	_draft.apply_window(get_window())
	_confirm = CenterContainer.new()
	_confirm.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_confirm)
	var sheet := UI.card(_confirm, UI.CREAM, 17, false, 16)
	sheet.custom_minimum_size.x = 496
	var title_bar := UI.heading(sheet, Icons.mark("display"), I18n.t("settings.confirm"), 25)
	_confirm_title = title_bar.get_child(1)
	title_bar.custom_minimum_size.y = 52
	title_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	var info := UI.row(sheet)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.icon(info, Icons.mark("clock"), 33)
	_countdown = UI.centered(info, "", 19, UI.INK)
	_time_left = ProgressBar.new()
	_time_left.max_value = CONFIRM_SECONDS
	_time_left.step = .01
	_time_left.show_percentage = false
	_time_left.custom_minimum_size.y = 9
	_time_left.add_theme_stylebox_override("background", Style.box(Style.EDGE, 5))
	_time_left.add_theme_stylebox_override("fill", Style.box(Style.LIME, 5))
	sheet.add_child(_time_left)
	var buttons := UI.row(sheet, 14)
	_revert_button = UI.button(buttons, I18n.t("settings.revert"), _revert, UI.Tone.LIGHT, true)
	_keep = UI.button(buttons, I18n.t("settings.keep"), _save, UI.Tone.ACTION, true)
	_keep.grab_focus()
	_deadline = Time.get_ticks_msec() + CONFIRM_SECONDS * 1000
	set_process(true)
	_process(0.0)


func _process(_delta: float) -> void:
	var seconds := (_deadline - Time.get_ticks_msec()) / 1000.0
	_time_left.value = maxf(seconds, 0)
	var left := ceili(seconds)
	if left <= 0:
		_revert()
		return
	var pixels := get_window().size
	_countdown.add_theme_color_override("font_color", Style.BERRY if left <= 5 else UI.INK)
	_countdown.text = I18n.t("settings.countdown", [pixels.x, pixels.y, left])


func _revert() -> void:
	set_process(false)
	_confirm.hide()
	_confirm.queue_free()
	_confirm = null
	_previous.apply_window(get_window())
	if _previous.window_mode == Window.MODE_WINDOWED:
		get_window().position = _previous_position
	_draft.window_mode = _previous.window_mode
	_draft.window_size = _previous.window_size
	_edit()
	navigation = true
	queue_redraw()
	_content.show()
	_memory_notice("settings.restored")


func _save() -> void:
	if _confirm:
		_draft.sync_window(get_window())
	if _draft.save_file(_path) != OK:
		if _confirm:
			_revert()
		_message("settings.failed", true)
		return
	set_process(false)
	I18n.events.language_changed.disconnect(_translate)
	_current.copy_from_resource(_draft)
	_draft.apply_music(get_viewport())
	if _orbit:
		_current.apply_graphics(get_window())
	else:
		Settings.memory_tier = _current.requested_memory_tier
		_current.apply_frame_limits()
	closed.emit()
