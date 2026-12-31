## Container, button, input and scrolling primitives shared across academy screens.
extends RefCounted

const Style := preload("res://game/main/ui/shared/style.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const INK := Style.INK
const GREY := Style.MUTED
const GREEN := Style.GREEN
const PALE := Style.PALE
const WHITE := Style.WHITE
const AMBER := Style.AMBER
const CREAM := Style.CREAM
const EDGE := Style.EDGE

enum Tone { ACTION, SOFT, LIGHT, ACTIVE, WARNING, PINK, GOLD, BLUE }
const BUTTON_COLOURS := [
	["9de82f", "5fbd10", "3e8a08", "ffffff"],
	["f9fff1", "e1f5c5", "9cc565", "437d0d"],
	["ffffff", "f7f3eb", "c8ae9a", "5a3b2e"],
	["96dd26", "58b213", "458902", "ffffff"],
	["fff6f0", "ffd6cc", "e89072", "b64127"],
	["ff6ea8", "ee347c", "bd205c", "ffffff"],
	["ffd64f", "f59316", "c96b09", "ffffff"],
	["5bc2ff", "208ad8", "176bb0", "ffffff"],
]


static func expand(item: Control, vertical := false) -> void:
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if vertical:
		item.size_flags_vertical = Control.SIZE_EXPAND_FILL


static func stretch(parent: Node) -> Control:
	var space := Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	expand(space, true)
	parent.add_child(space)
	return space


static func row(parent: Node, gap := 10) -> HBoxContainer:
	var container := HBoxContainer.new()
	container.add_theme_constant_override("separation", gap)
	parent.add_child(container)
	return container


static func column(parent: Node, gap := 10) -> VBoxContainer:
	var container := VBoxContainer.new()
	container.add_theme_constant_override("separation", gap)
	parent.add_child(container)
	return container


static func card(parent: Node, tint := WHITE, pad := 16, fill := false, gap := 8) -> VBoxContainer:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Style.surface(tint, 18, pad))
	if fill:
		expand(frame, true)
	parent.add_child(frame)
	return column(frame, gap)


static func text(parent: Node, title: String, size := 16, colour := INK, bold := false, wrap_words := false) -> Label:
	var label := Label.new()
	label.text = title
	label.add_theme_color_override("font_color", colour)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_font_override("font", Style.font(950 if bold else 710))
	label.add_theme_constant_override("line_spacing", -2)
	if wrap_words:
		# Keep natural CJK punctuation breaks, allowing very long words to wrap.
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		expand(label)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


static func centered(parent: Node, title: String, size := 16, colour := INK, bold := true) -> Label:
	var label := text(parent, title, size, colour, bold)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label


static func icon(parent: Node, texture: Texture2D, side: int) -> TextureRect:
	var art := TextureRect.new()
	art.texture = texture
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.custom_minimum_size = Vector2.ONE * side
	art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(art)
	return art


static func heading(parent: Node, texture: Texture2D, title: String, size := 20) -> HBoxContainer:
	var band := MarginContainer.new()
	band.add_theme_constant_override("margin_left", 10)
	band.add_theme_constant_override("margin_right", 8)
	parent.add_child(band)
	band.draw.connect(_heading_band.bind(band))
	var line := row(band, 7)
	line.custom_minimum_size.y = maxi(36, size + 16)
	icon(line, texture, size + 7)
	var label := text(line, title, size, WHITE, true)
	label.add_theme_constant_override("outline_size", 4)
	label.add_theme_color_override("font_outline_color", GREEN)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	label.custom_minimum_size.x = label.get_minimum_size().x + 8
	return line


static func _heading_band(band: Control) -> void:
	Style.ribbon(band, Rect2(Vector2.ZERO, band.size))


static func tag(parent: Node, title: String, colour := GREEN, tint := PALE) -> Label:
	var chip := PanelContainer.new()
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := Style.box(tint, 14, 3)
	style.set_border_width_all(1)
	style.border_color = tint.lerp(colour, .22)
	style.content_margin_left = 10
	style.content_margin_right = 10
	chip.add_theme_stylebox_override("panel", style)
	parent.add_child(chip)
	return centered(chip, title, 14, colour)


static func paint_button(item: Button, tone: Tone) -> void:
	var palette: Array = BUTTON_COLOURS[tone]
	var top := Color(palette[0])
	var bottom := Color(palette[1])
	var edge := Color(palette[2])
	var ink := Color(palette[3])
	item.add_theme_stylebox_override("normal", Style.gloss(top, bottom, edge))
	item.add_theme_stylebox_override("hover", Style.gloss(top.lightened(.3), bottom.lightened(.2), edge))
	item.add_theme_stylebox_override("pressed", Style.gloss(top.darkened(.1), bottom.darkened(.13), edge, true))
	item.add_theme_stylebox_override("disabled", Style.gloss(Color("f3efeb"), Color("e4deda"), Color("c4b7b1")))
	item.add_theme_stylebox_override("focus", Style.focus())
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		item.add_theme_color_override(state, ink)
	item.add_theme_color_override("font_disabled_color", Color("8b7b78"))
	item.add_theme_color_override("font_outline_color", edge.darkened(.16))
	item.add_theme_constant_override("outline_size", 4 if ink == WHITE and not item.disabled else 0)
	item.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	item.add_theme_font_override("font", Style.font(1000))
	item.add_theme_font_size_override("font_size", 17)
	item.add_theme_constant_override("h_separation", 7)


static func button(parent: Node, title: String, action: Callable, tone := Tone.LIGHT, wide := false,
		art: Texture2D = null, side := 24) -> Button:
	var item := Button.new()
	item.text = title
	item.accessibility_name = title
	item.custom_minimum_size.y = 44
	item.disabled = not action.is_valid()
	if not item.disabled:
		item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		item.pressed.connect(action)
	if art:
		item.icon = art
		item.add_theme_constant_override("icon_max_width", side)
	paint_button(item, tone)
	if wide:
		expand(item)
	parent.add_child(item)
	return item


static func cta(parent: Node, title: String, action: Callable, tone := Tone.ACTION,
		art: Texture2D = null) -> Button:
	var item := button(parent, title, action, tone, false, art, 31)
	item.add_theme_font_size_override("font_size", 21)
	item.custom_minimum_size.y = 54
	return item


static func edit(parent: Node, hint: String, secret := false) -> LineEdit:
	var input := LineEdit.new()
	input.placeholder_text = hint
	input.secret = secret
	input.max_length = 128
	input.custom_minimum_size.y = 42
	var well := Style.box(Color("fffaf4"), 12, 9)
	well.set_border_width_all(2)
	well.border_color = EDGE
	input.add_theme_stylebox_override("normal", well)
	input.add_theme_stylebox_override("focus", Style.focus())
	input.add_theme_font_override("font", Style.font())
	input.add_theme_color_override("font_color", INK)
	input.add_theme_color_override("font_placeholder_color", GREY)
	input.add_theme_color_override("caret_color", INK)
	input.add_theme_color_override("selection_color", Color("95d3ff"))
	input.add_theme_color_override("clear_button_color", GREY)
	parent.add_child(input)
	return input


static func pick(parent: Node, options: Array, selected: int, action: Callable, grow := true) -> OptionButton:
	var select := OptionButton.new()
	select.custom_minimum_size.y = 44
	select.fit_to_longest_item = false
	select.clip_text = true
	paint_button(select, Tone.LIGHT)
	select.add_theme_constant_override("modulate_arrow", 1)
	select.add_theme_constant_override("arrow_margin", 14)
	select.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var popup := select.get_popup()
	popup.add_theme_font_override("font", Style.font(800))
	popup.add_theme_stylebox_override("panel", Style.surface(WHITE, 12, 9))
	popup.add_theme_stylebox_override("hover", Style.box(PALE, 8, 4))
	popup.add_theme_color_override("font_color", INK)
	popup.add_theme_color_override("font_hover_color", GREEN)
	popup.add_theme_constant_override("v_separation", 10)
	for caption: String in options:
		select.add_item(caption)
	select.select(selected)
	select.item_selected.connect(action)
	if grow:
		expand(select)
	parent.add_child(select)
	return select


# The picker always uses native names so players can switch back from any locale.
static func language_picker(parent: Node, change: Callable) -> OptionButton:
	var selector := pick(parent, Style.I18n.NAMES, Style.I18n.LANGUAGES.find(Style.I18n.language()), change, false)
	selector.name = "Language"
	selector.custom_minimum_size.x = 154
	selector.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return selector


# Wait for nested boxes and the scrollbar to settle before locating a selected row.
static func reveal(scroll_view: ScrollContainer, choice: Control) -> void:
	var tree := scroll_view.get_tree()
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(choice) and choice.is_inside_tree() and is_instance_valid(scroll_view):
		scroll_view.ensure_control_visible(choice)


static func scroll(parent: Node, width := 0) -> VBoxContainer:
	var pane := ScrollContainer.new()
	pane.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pane.follow_focus = true
	pane.custom_minimum_size.x = width
	var bar := pane.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll", Style.box(Color("e7dfd6"), 5, 4))
	for state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(state, Style.box(Style.LIME if state == "grabber" else GREEN, 5, 4))
	if width > 0:
		pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		expand(pane, true)
	parent.add_child(pane)
	var contents := column(pane, 8)
	expand(contents)
	return contents


# Size a uniform gallery or list to show whole rows on first opening, including
# room for the lower bevel. ScrollContainer still handles arbitrary scroll offsets.
static func fit_rows(pane: ScrollContainer, items: Container, min_height: int, gap: int) -> void:
	var fit := func() -> void:
		var available := pane.size.y - 5 + gap
		var rows := clampi(floori(available / (min_height + gap)), 1, maxi(1, items.get_child_count()))
		var height := clampi(floori(available / rows) - gap, min_height, min_height + 26)
		for child: Control in items.get_children():
			child.custom_minimum_size.y = height
	pane.resized.connect(fit)
	fit.call()
