extends Control

signal campus_entering
signal campus_entered
signal entry_requested
signal career_requested
signal settings_requested
signal quit_requested

const I18n := preload("res://game/main/i18n/i18n.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const UI := preload("res://game/main/ui/shared/widgets.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const Emblem := preload("res://game/main/ui/shared/academy_emblem.gd")
const ART := preload("res://art/ui/summer-track.png")
const REVEAL := .29
const DURATION := .68

var _time := 0.0
var _parallax := Vector2.ZERO
var _target := Vector2.ZERO
var _entering := false
var _enter_time := 0.0
var _revealed := false
var _content := Control.new()
var _rail := VBoxContainer.new()
var _settings: Settings
var _settings_path: String
var _runner_count: int
var _begin: Button
var _hint: Label
var _roster: Label
var _language: OptionButton
var _save_error: Label
var _emblem := Emblem.new()
var _motes: Array[Vector4] = []
var _sun := GradientTexture2D.new()


func setup(runner_count: int, settings: Settings = null, settings_path := "") -> void:
	_settings = settings
	_settings_path = settings_path
	_runner_count = runner_count
	name = "TitleScreen"
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sun.fill = GradientTexture2D.FILL_RADIAL
	_sun.fill_from = Vector2(.5, .5)
	_sun.fill_to = Vector2(1, .5)
	_sun.width = 256
	_sun.height = 256
	_sun.gradient = Gradient.new()
	_sun.gradient.colors = PackedColorArray([Color("fffce9e0"), Color("ffffcc00")])
	var random := RandomNumberGenerator.new()
	random.seed = 7034
	for i in 48:
		_motes.append(Vector4(random.randf(), random.randf(), random.randf_range(.6, 1.5), random.randf() * TAU))
	add_child(_content)
	_content.mouse_filter = MOUSE_FILTER_IGNORE
	_content.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_content.add_child(_emblem)
	_rail.name = "ActionRail"
	_rail.mouse_filter = MOUSE_FILTER_IGNORE
	_rail.alignment = BoxContainer.ALIGNMENT_END
	_rail.add_theme_constant_override("separation", 10)
	_content.add_child(_rail)
	_action("title.career", Icons.BOOK, "B", career_requested.emit)
	_action("title.settings", Icons.mark("settings"), "O", settings_requested.emit)
	_action("title.quit", Icons.mark("quit"), "", quit_requested.emit)
	_begin = UI.cta(_content, "", begin_campus_entry, UI.Tone.ACTION)
	_begin.name = "Begin"
	_begin.add_theme_font_size_override("font_size", 30)
	_begin.add_theme_constant_override("outline_size", 6)
	for i in 2:
		var star := UI.icon(_begin, Icons.mark("star" if i == 0 else "play"), 32)
		star.position = Vector2(30 if i == 0 else 312, 17)
		star.size = Vector2.ONE * 32
	_hint = UI.centered(_begin, "", 16, Style.INK)
	_hint.add_theme_color_override("font_outline_color", Style.WHITE)
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_hint.offset_top = 4
	_hint.offset_bottom = 30
	_roster = UI.tag(_content, "", Style.BROWN, Color("fffdf7ee"))
	var badge := _roster.get_parent() as PanelContainer
	badge.mouse_filter = MOUSE_FILTER_IGNORE
	badge.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, 22)
	_language = UI.language_picker(_content, _choose_language)
	_language.set_anchors_preset(PRESET_TOP_RIGHT)
	_language.offset_right = -22
	_language.offset_left = -22 - _language.custom_minimum_size.x
	_language.offset_top = 22
	_language.offset_bottom = 22 + _language.custom_minimum_size.y
	_save_error = UI.tag(_content, "", Style.BERRY, Style.CREAM)
	_save_error.get_parent().set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 22)
	_save_error.get_parent().grow_horizontal = GROW_DIRECTION_BEGIN
	_save_error.get_parent().position.y = 75
	_save_error.get_parent().hide()
	I18n.events.language_changed.connect(_translate)
	_translate()
	resized.connect(_layout)
	_layout()


func _choose_language(index: int) -> void:
	var code: String = I18n.LANGUAGES[index]
	_save_error.get_parent().hide()
	if _settings:
		var saved := _settings.duplicate() as Settings
		saved.language = code
		if saved.save_file(_settings_path) != OK:
			_language.select(I18n.LANGUAGES.find(I18n.language()))
			_save_error.get_parent().show()
			return
		_settings.language = code
	I18n.set_language(code)


func _translate() -> void:
	_language.select(I18n.LANGUAGES.find(I18n.language()))
	_language.accessibility_name = I18n.t("settings.language")
	_language.tooltip_text = _language.accessibility_name
	_save_error.text = I18n.t("settings.failed")
	_begin.text = I18n.t("title.begin")
	_begin.accessibility_name = _begin.text
	_begin.tooltip_text = I18n.t("title.begin_tip")
	_hint.text = I18n.t("title.begin_keys")
	_roster.text = I18n.t("title.runners", [_runner_count]) if _runner_count else I18n.t("title.rig")
	for button: Button in _rail.get_children():
		var caption: String = button.get_meta("caption")
		button.text = I18n.t(caption)
		button.accessibility_name = button.text
		button.tooltip_text = I18n.t(caption + "_tip")


func _action(caption: String, art: Texture2D, shortcut: String, action: Callable) -> void:
	var button := UI.button(_rail, "", action, UI.Tone.LIGHT, false, art, 30)
	button.set_meta("caption", caption)
	button.custom_minimum_size = Vector2(190, 50)
	button.add_theme_constant_override("h_separation", 10)
	if not shortcut.is_empty():
		var key := UI.centered(button, shortcut, 14, Style.BROWN)
		key.set_anchors_preset(PRESET_CENTER_RIGHT)
		key.offset_left = -37
		key.offset_right = -12
		key.offset_top = -14
		key.offset_bottom = 10
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key.add_theme_stylebox_override("normal", Style.box(Color("f4e6d4"), 8))
		button.add_theme_constant_override("h_separation", 2)


func _layout() -> void:
	var width := minf(size.x * .48, minf(size.y * .85, 690.0))
	_emblem.size = Emblem.DESIGN * (width / Emblem.DESIGN.x)
	_emblem.position = (size * Vector2(.65, .308) - _emblem.size * .5).round()
	_rail.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_rail.grow_vertical = GROW_DIRECTION_BEGIN
	_rail.grow_horizontal = GROW_DIRECTION_BEGIN
	_rail.offset_left = -254
	_rail.offset_top = -198
	_rail.offset_right = -28
	_rail.offset_bottom = -28
	_begin.size = Vector2(374, 70)
	_begin.position = (Vector2(size.x / 2, size.y * .82) - _begin.size * .5).round()
	_begin.pivot_offset = _begin.size * .5


func begin_campus_entry() -> void:
	if _entering:
		return
	# A cold title owns no world yet. Let its launcher prepare the scene
	# before revealing it. Returning to an existing campus needs only the fade.
	if entry_requested.has_connections():
		entry_requested.emit()
		return
	_entering = true
	_content.mouse_behavior_recursive = MOUSE_BEHAVIOR_DISABLED
	_content.focus_behavior_recursive = FOCUS_BEHAVIOR_DISABLED
	if DisplayServer.get_name() == "headless":
		_revealed = true
		set_process(false)
		campus_entering.emit()
		campus_entered.emit()


func is_entering() -> bool:
	return _entering


func _gui_input(event: InputEvent) -> void:
	if _entering:
		return
	if event is InputEventMouseMotion:
		_target = (event.position / size * 2.0 - Vector2.ONE).clamp(-Vector2.ONE, Vector2.ONE)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		begin_campus_entry()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_parallax = _parallax.lerp(_target, 1.0 - exp(-5.0 * delta))
	if _entering:
		_enter_time += delta
		_content.modulate.a = 1.0 - smoothstep(0, .21, _enter_time)
		if not _revealed and _enter_time >= REVEAL:
			_revealed = true
			campus_entering.emit()
		if _enter_time >= DURATION:
			set_process(false)
			campus_entered.emit()
			return
	else:
		_begin.scale = Vector2.ONE * (1.0 + .017 * sin(_time * 2.7))
		_begin.get_child(1).modulate.a = .74 + .26 * sin(_time * 4)
	queue_redraw()


func _draw() -> void:
	var flash := smoothstep(0, REVEAL, _enter_time) - smoothstep(REVEAL, DURATION, _enter_time)
	if not _revealed:
		var zoom := 1.037 + .009 * sin(_time * .53) + .04 * flash
		var area := ART.get_size() * maxf(size.x / ART.get_width(), size.y / ART.get_height()) * zoom
		var drift := Vector2(sin(_time * .31) * 4, cos(_time * .25) * 2) - _parallax * Vector2(9, 5)
		draw_texture_rect(ART, Rect2((size - area) * .5 + drift, area), false)
		draw_texture_rect(_sun, Rect2(Vector2(size.x - 360, -330), Vector2.ONE * 660), false,
				Color(1, 1, 1, .44 + sin(_time) * .08))
		_particles()
	if flash > 0:
		draw_rect(Rect2(Vector2.ZERO, size), Color("dfffae", flash))
		draw_texture_rect(_sun, Rect2(size * .5 - Vector2.ONE * size.length(), Vector2.ONE * size.length() * 2),
				false, Color(1, 1, 1, flash))
		draw_rect(Rect2(Vector2.ZERO, size), Color(Style.WHITE, flash * flash))


func _particles() -> void:
	for i in _motes.size():
		var mote := _motes[i]
		var t := _time * mote.z
		var petal := i % 3 == 0
		var phase := t + mote.w
		var at := size * Vector2(fposmod(mote.x + t * .014, 1.0),
				fposmod(mote.y + t * (.035 if petal else -.012), 1.0))
		at.x += 19 * sin(phase)
		var side := (15 if petal else 13) * mote.z
		var tint: Color = [Style.WHITE, Style.GRASS, Style.GOLD, Style.WHITE][i % 4]
		tint.a = .75 if petal else .58 + .35 * sin(phase * 2.1)
		draw_set_transform(at, phase if petal else .1, Vector2(1, .68 + .3 * sin(phase)) if petal else Vector2.ONE)
		draw_texture_rect(Icons.mark("petal" if petal else "glint"), Rect2(-side/2, -side/2, side, side), false,
				Color(1, 1, 1, .86) if petal else tint)
	draw_set_transform(Vector2.ZERO)
