extends RefCounted

# 原版赛马娘风格 UI 主题与组件工厂：提供草坪绿立体按钮、可可棕字体、奶白卡片、
# 适性/属性评级徽标、1~9 号闸位枠番色及按键胶囊。
const INK := Color("#5A341A")
const PANEL := Color("#FCFAF6")
const WELL := Color("#F3EEE7")
const EDGE := Color("#DFD6CA")
const TEXT := Color("#6E4223")
const MUTED := Color("#917764")
const GREEN_TOP := Color("#84DE38")
const ACCENT := Color("#63C429")
const GREEN_DARK := Color("#4CA61B")
const GREEN_LIP := Color("#3A8512")
const TURF_SOFT := Color("#E9FBE0")
const LAVENDER := Color("#E8F7EE")
const MINT := Color("#E9FBE0")
const GOLD := Color("#FFB81C")
const GOLD_DEEP := Color("#D98700")
const GOLD_SOFT := Color("#FFF6DA")
const GOLD_FRAME := Color("#D8B45E")
const PINK := Color("#FF4384")
const PINK_DEEP := Color("#C21B57")
const PINK_SOFT := Color("#FFF0F6")
const SKY := Color("#2AAAE8")
const SKY_SOFT := Color("#E8F7FE")
const ORANGE := Color("#F07A18")
const DIRT_SOFT := Color("#FFF2E3")
const WHITE := Color("#FFFFFF")
const SCRIM := Color(0.22, 0.14, 0.08, 0.42)

const GATE_BG := [
	Color("#FFFFFF"),
	Color("#2F2F35"),
	Color("#E53935"),
	Color("#2563EB"),
	Color("#FACC15"),
	Color("#24A148"),
	Color("#F97316"),
	Color("#F472B6"),
	Color("#14B8A6"),
]
const GATE_FG := [
	Color("#5A341A"),
	Color("#FFFFFF"),
	Color("#FFFFFF"),
	Color("#FFFFFF"),
	Color("#5A341A"),
	Color("#FFFFFF"),
	Color("#FFFFFF"),
	Color("#FFFFFF"),
	Color("#FFFFFF"),
]

static var _theme: Theme
static var _heading: SystemFont


static func make() -> Theme:
	if _theme != null:
		return _theme
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray([
		"Hiragino Maru Gothic ProN",
		"SF Pro Rounded",
		"PingFang SC",
		"Arial Rounded MT Bold",
		"Microsoft YaHei",
		"Noto Sans CJK SC",
	])
	_heading = font.duplicate() as SystemFont
	_heading.font_weight = 800
	theme.default_font = font
	theme.default_font_size = 15
	theme.set_color("font_color", "Label", TEXT)

	_button_styles(theme, "Button", WHITE, TEXT)
	theme.set_type_variation("PrimaryButton", "Button")
	_primary_button_styles(theme, "PrimaryButton", ACCENT, GREEN_LIP, Color("#76D639"), GREEN_DARK)
	theme.set_type_variation("PinkButton", "Button")
	_primary_button_styles(theme, "PinkButton", PINK, PINK_DEEP, Color("#FF649B"), PINK_DEEP)
	theme.set_type_variation("ToggleButton", "Button")
	_toggle_button_styles(theme, "ToggleButton")

	theme.set_stylebox("normal", "LineEdit", box(WHITE, EDGE, 10, 10))
	theme.set_stylebox("focus", "LineEdit", box(WHITE, ACCENT, 10, 10))
	theme.set_color("font_color", "LineEdit", TEXT)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)

	theme.set_color("font_color", "CheckBox", TEXT)
	theme.set_color("font_hover_color", "CheckBox", INK)
	theme.set_color("font_pressed_color", "CheckBox", TEXT)
	theme.set_color("font_focus_color", "CheckBox", TEXT)

	theme.set_color("font_color", "ItemList", TEXT)
	theme.set_color("font_selected_color", "ItemList", GREEN_LIP)
	theme.set_color("font_hovered_color", "ItemList", INK)
	theme.set_stylebox("panel", "ItemList", box(WELL, EDGE, 10, 12))
	var selected := bevel_box(TURF_SOFT, ACCENT, 3, 4, 4, 10)
	selected.set_border_width_all(2)
	selected.border_width_bottom = 4
	theme.set_stylebox("selected", "ItemList", selected)
	theme.set_stylebox("selected_focus", "ItemList", selected)
	theme.set_stylebox("hovered_selected", "ItemList", selected)
	theme.set_stylebox("hovered_selected_focus", "ItemList", selected)
	var hovered := box(PINK_SOFT, Color("#F2A2C1"), 4, 10)
	hovered.set_border_width_all(2)
	theme.set_stylebox("hovered", "ItemList", hovered)
	theme.set_stylebox("focus", "ItemList", box(Color.TRANSPARENT, ACCENT, 0, 10))
	theme.set_constant("h_separation", "ItemList", 8)
	theme.set_constant("v_separation", "ItemList", 8)

	_theme = theme
	return theme


static func _button_styles(theme: Theme, type: String, fill: Color, text_color: Color) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, type, text_color)
	theme.set_color("font_disabled_color", type, MUTED)
	theme.set_stylebox("normal", type, bevel_box(fill, Color("#CFC3B4"), 3, 12, 8, 11))
	theme.set_stylebox("hover", type, bevel_box(PINK_SOFT, Color("#EA9AB8"), 3, 12, 8, 11))
	theme.set_stylebox("pressed", type, bevel_box(WELL, Color("#CFC3B4"), 1, 12, 8, 11))
	theme.set_stylebox("disabled", type, box(Color("#EAE5DE"), EDGE, 8, 11))
	theme.set_stylebox("focus", type, box(Color.TRANSPARENT, ACCENT, 8, 11))


static func _primary_button_styles(
	theme: Theme, type: String, fill: Color, lip: Color, hover_fill: Color, press_fill: Color
) -> void:
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, type, WHITE)
	theme.set_color("font_disabled_color", type, Color("#F2EFEA"))
	theme.set_stylebox("normal", type, bevel_box(fill, lip, 4, 14, 9, 12))
	theme.set_stylebox("hover", type, bevel_box(hover_fill, lip, 4, 14, 9, 12))
	theme.set_stylebox("pressed", type, bevel_box(press_fill, lip, 2, 14, 9, 12))
	theme.set_stylebox("disabled", type, bevel_box(Color("#C9C4BD"), Color("#A7A199"), 3, 14, 9, 12))
	theme.set_stylebox("focus", type, box(Color.TRANSPARENT, GOLD, 9, 12))


static func _toggle_button_styles(theme: Theme, type: String) -> void:
	theme.set_color("font_color", type, TEXT)
	theme.set_color("font_hover_color", type, INK)
	theme.set_color("font_pressed_color", type, WHITE)
	theme.set_color("font_hover_pressed_color", type, WHITE)
	theme.set_color("font_focus_color", type, TEXT)
	theme.set_stylebox("normal", type, bevel_box(WHITE, Color("#CFC3B4"), 3, 12, 7, 11))
	theme.set_stylebox("hover", type, bevel_box(TURF_SOFT, ACCENT, 3, 12, 7, 11))
	var active := bevel_box(ACCENT, GREEN_LIP, 3, 12, 7, 11)
	theme.set_stylebox("pressed", type, active)
	theme.set_stylebox("hover_pressed", type, active)
	theme.set_stylebox("focus", type, box(Color.TRANSPARENT, ACCENT, 7, 11))


static func bevel_box(
	fill: Color, border: Color, lip_height: int, pad_h: int, pad_v: int, corners := 11
) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(2)
	style.border_width_bottom = maxi(2, lip_height)
	style.set_corner_radius_all(corners)
	style.content_margin_left = pad_h
	style.content_margin_right = pad_h
	style.content_margin_top = pad_v
	style.content_margin_bottom = pad_v
	return style


static func box(fill: Color, border: Color, padding: int, corners := 10) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1 if border != Color.TRANSPARENT else 0)
	style.set_corner_radius_all(corners)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style


static func panel(content: Control, width := 0.0, padding := 18) -> PanelContainer:
	var shell := PanelContainer.new()
	shell.custom_minimum_size.x = width
	var skin := box(PANEL, WHITE, padding, 16)
	skin.set_border_width_all(2)
	skin.shadow_color = Color(0.35, 0.20, 0.10, 0.22)
	skin.shadow_size = 12
	skin.shadow_offset = Vector2(0, 5)
	shell.add_theme_stylebox_override("panel", skin)
	shell.add_child(content)
	return shell


static func header_bar(title_text: String, badge_text := "") -> PanelContainer:
	var bar := PanelContainer.new()
	var skin := StyleBoxFlat.new()
	skin.bg_color = ACCENT
	skin.border_color = GREEN_LIP
	skin.border_width_bottom = 3
	skin.corner_radius_top_left = 14
	skin.corner_radius_top_right = 14
	skin.content_margin_left = 16
	skin.content_margin_right = 16
	skin.content_margin_top = 8
	skin.content_margin_bottom = 8
	bar.add_theme_stylebox_override("panel", skin)

	var line := row(10)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := label(title_text, 20, WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_shadow_color", Color(0.18, 0.43, 0.05, 0.7))
	title.add_theme_constant_override("shadow_offset_y", 2)
	line.add_child(title)
	if not badge_text.is_empty():
		line.add_child(pill(badge_text, WHITE, GREEN_LIP, Color("#B9E89C")))
	bar.add_child(line)
	return bar


static func card(title_text: String, body: Control, width := 0.0, padding := 16, badge_text := "") -> PanelContainer:
	var shell := PanelContainer.new()
	shell.custom_minimum_size.x = width
	var skin := box(PANEL, WHITE, 0, 16)
	skin.set_border_width_all(2)
	skin.shadow_color = Color(0.35, 0.20, 0.10, 0.24)
	skin.shadow_size = 14
	skin.shadow_offset = Vector2(0, 6)
	shell.add_theme_stylebox_override("panel", skin)

	var stack := column(0)
	stack.add_child(header_bar(title_text, badge_text))
	var padded := MarginContainer.new()
	padded.add_theme_constant_override("margin_left", padding)
	padded.add_theme_constant_override("margin_right", padding)
	padded.add_theme_constant_override("margin_top", padding)
	padded.add_theme_constant_override("margin_bottom", padding)
	padded.size_flags_vertical = Control.SIZE_EXPAND_FILL
	padded.add_child(body)
	stack.add_child(padded)
	shell.add_child(stack)
	return shell


static func portrait_frame(photo: TextureRect, gold := false) -> PanelContainer:
	var frame := PanelContainer.new()
	var skin := box(
		Color("#EFFBF2") if not gold else Color("#FFFDF7"),
		GOLD_FRAME if gold else Color("#BBE3B6"),
		3,
		12
	)
	skin.set_border_width_all(3 if gold else 2)
	frame.add_theme_stylebox_override("panel", skin)
	frame.add_child(photo)
	return frame


static func scrim(opacity := 0.42) -> ColorRect:
	var shade := ColorRect.new()
	shade.color = Color(SCRIM, opacity)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return shade


static func label(value: String, size_value: int, color := TEXT) -> Label:
	var text := Label.new()
	text.text = value
	text.add_theme_font_size_override("font_size", size_value)
	text.add_theme_color_override("font_color", color)
	if size_value >= 19:
		make()
		text.add_theme_font_override("font", _heading)
	return text


static func column(spacing: int) -> VBoxContainer:
	var container := VBoxContainer.new()
	container.add_theme_constant_override("separation", spacing)
	return container


static func row(spacing: int) -> HBoxContainer:
	var container := HBoxContainer.new()
	container.add_theme_constant_override("separation", spacing)
	return container


static func button(title: String, action: Callable, primary := false) -> Button:
	var control := Button.new()
	control.text = title
	if primary:
		control.theme_type_variation = &"PrimaryButton"
	control.pressed.connect(action)
	return control


static func pill(text_value: String, bg: Color, text_color: Color, border := Color.TRANSPARENT) -> PanelContainer:
	var chip := PanelContainer.new()
	var skin := box(bg, border, 0, 999)
	skin.content_margin_left = 10
	skin.content_margin_right = 10
	skin.content_margin_top = 3
	skin.content_margin_bottom = 3
	chip.add_theme_stylebox_override("panel", skin)
	var text := label(text_value, 12, text_color)
	make()
	text.add_theme_font_override("font", _heading)
	chip.add_child(text)
	return chip


static func keycap(key_text: String) -> PanelContainer:
	var cap := PanelContainer.new()
	var skin := bevel_box(WHITE, ACCENT, 3, 8, 3, 7)
	cap.add_theme_stylebox_override("panel", skin)
	var text := label(key_text, 12, GREEN_LIP)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	make()
	text.add_theme_font_override("font", _heading)
	cap.add_child(text)
	return cap


static func gate_badge(gate: int) -> PanelContainer:
	var idx := clampi(gate - 1, 0, GATE_BG.size() - 1)
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(24, 24)
	var border: Color = Color("#CFC3B4") if idx == 0 else (GATE_BG[idx] as Color).darkened(0.25)
	var skin := box(GATE_BG[idx], border, 0, 6)
	skin.set_border_width_all(2)
	skin.content_margin_left = 4
	skin.content_margin_right = 4
	skin.content_margin_top = 1
	skin.content_margin_bottom = 1
	badge.add_theme_stylebox_override("panel", skin)
	var num := label(str(gate), 12, GATE_FG[idx])
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	make()
	num.add_theme_font_override("font", _heading)
	badge.add_child(num)
	return badge


static func grade_color(grade: String) -> Color:
	match grade:
		"S":
			return GOLD
		"A":
			return ORANGE
		"B":
			return Color("#EC4E89")
		"C":
			return Color("#55B826")
		"D":
			return SKY
		"E":
			return Color("#9567D6")
		"F":
			return Color("#6C73BA")
		_:
			return Color("#8F939B")


static func stat_rank(value: float) -> String:
	if value < 50.0:
		return "G"
	if value < 100.0:
		return "G+"
	if value < 150.0:
		return "F"
	if value < 200.0:
		return "F+"
	if value < 250.0:
		return "E"
	if value < 300.0:
		return "E+"
	if value < 400.0:
		return "D"
	if value < 500.0:
		return "D+"
	if value < 600.0:
		return "C"
	if value < 700.0:
		return "C+"
	if value < 800.0:
		return "B"
	if value < 900.0:
		return "B+"
	if value < 1000.0:
		return "A"
	if value < 1100.0:
		return "A+"
	return "S"


static func stat_rank_color(rank: String) -> Color:
	return grade_color(rank.left(1))


static func aptitude_chip(title_key: String, grade: String, compact := false) -> PanelContainer:
	var chip := PanelContainer.new()
	var skin := box(WHITE, Color("#D8CFC2"), 0, 7)
	skin.set_border_width_all(1)
	skin.content_margin_left = 7 if compact else 9
	skin.content_margin_right = 7 if compact else 9
	skin.content_margin_top = 2 if compact else 3
	skin.content_margin_bottom = 2 if compact else 3
	chip.add_theme_stylebox_override("panel", skin)

	var line := row(6 if compact else 8)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var name_label := label(title_key, 12 if compact else 13, TEXT)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(name_label)
	var grade_label := label(grade, 14 if compact else 16, grade_color(grade))
	make()
	grade_label.add_theme_font_override("font", _heading)
	grade_label.add_theme_color_override("font_outline_color", Color(1, 1, 1, 0.85))
	grade_label.add_theme_constant_override("outline_size", 2)
	line.add_child(grade_label)
	chip.add_child(line)
	return chip
