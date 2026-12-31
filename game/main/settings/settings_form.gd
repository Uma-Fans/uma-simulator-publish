extends HBoxContainer

signal memory_changed

const I18n := preload("res://game/main/i18n/i18n.gd")
const UI := preload("res://game/main/ui/shared/widgets.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const Preview := preload("res://game/main/settings/camera_preview.gd")

var _draft: Settings
var _sizes: Array[Vector2i] = []
var _mode_pick: OptionButton
var _size_pick: OptionButton
var _resolution: Label
var _render_slider: HSlider
var _updating_limit := false
var _preview: Preview
var _display_options: VBoxContainer
var _graphics: VBoxContainer
var _aa: OptionButton
var _scaling: OptionButton
var _shadows: OptionButton
var _lights: OptionButton
var _mirrors: OptionButton
var _note: Label
var _advanced: Button


# The picker lives in the header, always available on both graphics panels.
static func language_picker(header: Control) -> OptionButton:
	return UI.language_picker(header, func(index: int) -> void:
		I18n.set_language(I18n.LANGUAGES[index]))


func setup(orbit: SpringArm3D, draft: Settings) -> void:
	_draft = draft
	add_theme_constant_override("separation", 20)
	var controls := UI.card(self, UI.WHITE, 16, true, 7)
	var display := UI.card(self, UI.WHITE, 16, true, 7)
	_camera(controls, orbit)
	_music(controls)
	_weather(controls)
	_display(display)


func restore_preview(previous: HBoxContainer) -> void:
	if previous._graphics.visible:
		_switch_panel()
	if _preview:
		_preview._arm.transform = previous._preview._arm.transform
		_preview._arm.spring_length = previous._preview._arm.spring_length


func _camera(body: Control, orbit: SpringArm3D) -> void:
	var header := UI.heading(body, Icons.mark("mouse"), I18n.t("settings.camera"), 25)
	if orbit:
		UI.stretch(header)
		UI.tag(header, I18n.t("settings.preview"), UI.GREEN, UI.WHITE)
		_preview = Preview.new()
		body.add_child(_preview)
		UI.expand(_preview, true)
		_preview.setup(orbit, _draft)
	else:
		# Title settings share the existing artwork. The 3D preview needs a
		# live campus and is created only after entry.
		var illustration := TextureRect.new()
		illustration.texture = preload("res://art/ui/summer-track.png")
		illustration.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		illustration.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		UI.expand(illustration, true)
		body.add_child(illustration)
		var tip := UI.tag(illustration, I18n.t("settings.preview_campus"), UI.INK, UI.CREAM)
		tip.get_parent().set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, 10)
	var speeds := UI.row(body, 18)
	_slider(speeds, I18n.t("settings.sensitivity"), _draft.sensitivity, Settings.MIN_SENSITIVITY,
			Settings.MAX_SENSITIVITY, 1, func(value: int) -> void: _draft.sensitivity = value)
	_slider(speeds, I18n.t("settings.zoom"), _draft.zoom_speed, 25, 200, 5,
			func(value: int) -> void: _draft.zoom_speed = value)
	var toggles := UI.row(body, 18)
	_toggle(toggles, I18n.t("settings.invert"), _draft.invert_y, func(on: bool) -> void: _draft.invert_y = on)
	_toggle(toggles, I18n.t("settings.lightning"), _draft.lightning, func(on: bool) -> void: _draft.lightning = on)


func _music(body: Control) -> void:
	var music := UI.row(body, 18)
	_slider(music, I18n.t("settings.volume"), roundi(_draft.music_volume * 100), 0, 100, 1,
			func(percent: int) -> void:
				_draft.music_volume = percent / 100.0
				_draft.apply_music(get_viewport()))
	_toggle(music, I18n.t("settings.mute"), _draft.music_muted, func(on: bool) -> void:
		_draft.music_muted = on
		_draft.apply_music(get_viewport()))


func _weather(body: Control) -> void:
	var row := UI.row(body, 18)
	_slider(row, I18n.t("settings.weather_volume"), roundi(_draft.weather_volume * 100), 0, 100, 1,
			func(percent: int) -> void:
				_draft.weather_volume = percent / 100.0
				_draft.apply_weather_volume(get_viewport()))
	var mode := UI.column(row, 2)
	UI.expand(mode)
	var title := I18n.t("settings.campus_weather")
	UI.text(mode, title, 18, UI.INK, true)
	var choices := [I18n.t("settings.weather_auto"), I18n.t("settings.weather_clear"),
			I18n.t("settings.weather_cloudy"), I18n.t("settings.weather_rain"), I18n.t("settings.weather_snow")]
	var pick := UI.pick(mode, choices, _draft.campus_weather, func(index: int) -> void:
		_draft.campus_weather = index as Settings.CampusWeather)
	pick.accessibility_name = title


func _display(panel: Control) -> void:
	var presets := [I18n.t("settings.high"), I18n.t("settings.balanced"), I18n.t("settings.performance")]
	var heading := UI.heading(panel, Icons.mark("display"), I18n.t("settings.display"), 25)
	UI.stretch(heading)
	_advanced = UI.button(heading, I18n.t("settings.graphics"), _switch_panel)
	_select(panel, I18n.t("settings.memory"), [I18n.t("settings.high"), I18n.t("settings.memory_low"),
			I18n.t("settings.memory_experimental")], _draft.requested_memory_tier, _memory_changed)
	_select(panel, I18n.t("settings.quality"), presets, _draft.quality, _preset_changed)
	_display_options = UI.column(panel, 6)
	UI.expand(_display_options, true)
	_graphics = UI.column(panel, 9)
	UI.expand(_graphics, true)
	_graphics.hide()
	_scaling = _select(_graphics, I18n.t("settings.scaling"), [I18n.t("settings.bilinear"), "FSR2"], _draft.scaling,
			func(i: int) -> void:
				_draft.scaling = i as Settings.Scaling
				_update_preview())
	_aa = _select(_graphics, I18n.t("settings.aa"), ["TAA", "FXAA"], _draft.aa,
			func(i: int) -> void:
				_draft.aa = i as Settings.AA
				_update_preview())
	_shadows = _select(_graphics, I18n.t("settings.shadows"), presets, _draft.shadows,
			func(i: int) -> void: _draft.shadows = i as Settings.Quality)
	_lights = _select(_graphics, I18n.t("settings.lights"), presets, _draft.lighting,
			func(i: int) -> void: _draft.lighting = i as Settings.Quality)
	_mirrors = _select(_graphics, I18n.t("settings.mirrors"), presets, _draft.mirrors,
			func(i: int) -> void: _draft.mirrors = i as Settings.Quality)
	_note = UI.text(_graphics, "", 16, UI.GREY, false, true)
	_update_preview()
	_window_options(_display_options)


static func _select(parent: Control, title: String, choices: Array, index: int, change: Callable) -> OptionButton:
	var pick := UI.pick(_option_row(parent, title), choices, index, change)
	pick.accessibility_name = title
	return pick


func _switch_panel() -> void:
	_graphics.visible = not _graphics.visible
	_display_options.visible = not _graphics.visible
	_advanced.text = I18n.t("settings.window") if _graphics.visible else I18n.t("settings.graphics")
	_advanced.accessibility_name = _advanced.text


func _preset_changed(index: int) -> void:
	_draft.set_preset(index as Settings.Quality)
	_shadows.select(_draft.shadows)
	_lights.select(_draft.lighting)
	_mirrors.select(_draft.mirrors)
	_update_preview()


func _memory_changed(index: int) -> void:
	_draft.requested_memory_tier = index as Settings.MemoryTier
	# Show effective values without overwriting a higher saved preference.
	_updating_limit = true
	_render_slider.max_value = Settings.render_limit(index)
	_render_slider.value = _draft.render_percent
	_updating_limit = false
	_update_resolution()
	_update_preview()
	memory_changed.emit()


func _update_preview() -> void:
	var tier := _draft.requested_memory_tier
	if _preview:
		_draft.apply_viewport(_preview.viewport, tier)
	var limited := tier == Settings.MemoryTier.EXPERIMENTAL
	var temporal := _draft.use_fsr2(tier)
	_scaling.select(Settings.Scaling.BILINEAR if limited else _draft.scaling)
	_scaling.disabled = limited
	_aa.select(Settings.AA.FXAA if limited else _draft.aa)
	_aa.disabled = limited or temporal
	_note.text = I18n.t("settings.fsr_enabled" if temporal else "settings.fsr_info")
	if limited:
		_note.text = I18n.t("settings.memory_scaling")


func _window_options(body: Control) -> void:
	var modes := [I18n.t("settings.windowed"), I18n.t("settings.maximized"), I18n.t("settings.fullscreen")]
	_mode_pick = _select(body, I18n.t("settings.mode"), modes, -1, _mode_changed)
	_size_pick = _select(body, I18n.t("settings.size"), [], -1, _size_changed)
	UI.stretch(body)
	var quality := UI.card(body, Color("f0faff"), 11, false, 4)
	var limit := Settings.render_limit(_draft.requested_memory_tier)
	_render_slider = _slider(quality, I18n.t("settings.resolution"), mini(_draft.render_percent, limit),
			50, limit, 5, _render_changed)
	var detail := UI.row(quality)
	_resolution = UI.text(detail, "", 16, UI.INK, true)
	UI.stretch(detail)
	UI.text(detail, I18n.t("settings.menus"), 15, UI.GREY)
	refresh_window()
	UI.stretch(body)
	var choices := []
	for limit_fps: int in Settings.FRAME_LIMITS:
		choices.append("%d FPS" % limit_fps if limit_fps else I18n.t("settings.unlimited"))
	_select(body, I18n.t("settings.limit"), choices,
			Settings.FRAME_LIMITS.find(_draft.frame_limit),
			func(index: int) -> void: _draft.frame_limit = Settings.FRAME_LIMITS[index])
	_toggle(body, I18n.t("settings.sync"), _draft.vsync, func(on: bool) -> void: _draft.vsync = on)
	UI.text(body, I18n.t("settings.sync_info"), 15, UI.GREY)


func refresh_window() -> void:
	var limit := Settings.available_size(get_window())
	_draft.fit_window_size(limit)
	_sizes.clear()
	for pixels: Vector2i in Settings.SIZES:
		if pixels.x <= limit.x and pixels.y <= limit.y:
			_sizes.append(pixels)
	if _draft.window_size not in _sizes:
		_sizes.append(_draft.window_size)
	_mode_pick.select(Settings.MODES.find(_draft.window_mode))
	_mode_changed(_mode_pick.selected)


func _mode_changed(index: int) -> void:
	_draft.window_mode = Settings.MODES[index]
	_size_pick.clear()
	_size_pick.disabled = _draft.window_mode != Window.MODE_WINDOWED
	if _size_pick.disabled:
		_size_pick.add_item(I18n.t("settings.desktop") if _draft.window_mode == Window.MODE_MAXIMIZED else I18n.t("settings.screen"))
	else:
		for pixels in _sizes:
			_size_pick.add_item("%d × %d" % [pixels.x, pixels.y])
		_size_pick.select(_sizes.find(_draft.window_size))
	_update_resolution()


func _size_changed(index: int) -> void:
	_draft.window_size = _sizes[index]
	_update_resolution()


func _render_changed(percent: int) -> void:
	if _updating_limit:
		return
	_draft.render_percent = percent
	_update_preview()
	_update_resolution()


func _update_resolution() -> void:
	var pixels := _draft.window_size
	var window := get_window()
	if _draft.window_mode == window.mode and window.mode != Window.MODE_WINDOWED:
		pixels = window.size
	elif _draft.window_mode == Window.MODE_MAXIMIZED:
		pixels = Settings.available_size(window)
	elif _draft.window_mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
		# macOS keeps the area reserved for the menu bar when switching modes.
		pixels = DisplayServer.screen_get_usable_rect(window.current_screen).size if OS.get_name() == "macOS" \
				else DisplayServer.screen_get_size(window.current_screen)
	var scale := _draft.render_scale(pixels, _draft.requested_memory_tier)
	var scaled := Vector2i(Vector2(pixels) * scale)
	_resolution.text = I18n.t("settings.pixels", [scaled.x, scaled.y])
	if scale * 100 < _render_slider.value - .01:
		_resolution.text += " (%.1f%%)" % (scale * 100)


static func _option_row(body: Control, title: String) -> HBoxContainer:
	var line := UI.row(body)
	UI.text(line, title, 18, UI.INK, true).custom_minimum_size.x = 200
	return line


static func _toggle(body: Control, title: String, initial: bool, change: Callable) -> void:
	var line := UI.row(body)
	UI.expand(line)
	line.size_flags_vertical = SIZE_SHRINK_END
	UI.text(line, title, 18, UI.INK, true)
	UI.stretch(line)
	var item := Button.new()
	item.toggle_mode = true
	item.accessibility_name = title
	item.custom_minimum_size = Vector2(96, 42)
	item.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	line.add_child(item)
	var paint := func(on: bool) -> void:
		item.text = I18n.t("settings.on") if on else I18n.t("settings.off")
		item.icon = Icons.mark("check") if on else null
		item.add_theme_constant_override("icon_max_width", 22)
		UI.paint_button(item, UI.Tone.ACTION if on else UI.Tone.LIGHT)
	item.button_pressed = initial
	paint.call(initial)
	item.toggled.connect(paint)
	item.toggled.connect(change)


static func _slider(body: Control, title: String, initial: int, low: int, high: int, step: int, change: Callable) -> HSlider:
	var group := UI.column(body, 2)
	UI.expand(group)
	var label := UI.row(group)
	UI.text(label, title, 18, UI.INK, true)
	UI.stretch(label)
	var amount := UI.tag(label, "%d%%" % initial, UI.GREEN, UI.PALE)
	amount.add_theme_font_size_override("font_size", 17)
	var line := UI.row(group, 13)
	var slider := HSlider.new()
	slider.accessibility_name = title
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.value = initial
	slider.custom_minimum_size.y = 40
	slider.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	slider.add_theme_stylebox_override("slider", Style.box(Color("ebdfd8"), 6, 6))
	slider.add_theme_stylebox_override("grabber_area", Style.box(Style.LIME, 6, 6))
	slider.add_theme_stylebox_override("grabber_area_highlight", Style.box(Color("75bb10"), 6, 6))
	slider.add_theme_stylebox_override("focus", Style.focus())
	var thumb := '<circle cx="32" cy="32" r="28" fill="white" stroke="#%s" stroke-width="6"/><circle cx="32" cy="32" r="15" fill="#%s"/>'
	slider.add_theme_icon_override("grabber", Style.vector(thumb % ["62a818", "97da29"], 17))
	slider.add_theme_icon_override("grabber_highlight", Style.vector(thumb % ["43860a", "75bf0c"], 17))
	slider.value_changed.connect(func(value: float) -> void:
		amount.text = "%d%%" % value
		change.call(int(value)))
	var less := UI.button(line, "−", func() -> void: slider.value -= step)
	less.accessibility_name = I18n.t("settings.minus", [title.to_lower()])
	UI.expand(slider)
	line.add_child(slider)
	var more := UI.button(line, "+", func() -> void: slider.value += step)
	more.accessibility_name = I18n.t("settings.plus", [title.to_lower()])
	for button: Button in [less, more]:
		button.custom_minimum_size = Vector2(46, 39)
		button.add_theme_font_size_override("font_size", 20)
	return slider
