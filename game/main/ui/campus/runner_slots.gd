## A stable page of four adjacent roster entries. Updating the current
## highlight does not reorder the other three shortcuts.
extends VBoxContainer

signal selected(slot: int)
signal wardrobe_requested

const I18n := preload("res://game/main/i18n/i18n.gd")
const UI := preload("res://game/main/ui/shared/widgets.gd")
const WardrobePanel := preload("res://game/main/ui/wardrobe/wardrobe_panel.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Portrait := preload("res://game/main/ui/portraits/portrait.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const Player := preload("res://game/main/player/player.gd")
const Roster := preload("res://game/main/player/character_roster.gd")
const CAPACITY := 4

var _indices: Array[int] = []
var _current := -1
var _turn := -1
var _label := ""
var _language := ""
var _show_wardrobe := false


func _ready() -> void:
	name = "RunnerSlots"
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 7)
	set_anchors_preset(PRESET_CENTER_RIGHT)
	grow_vertical = GROW_DIRECTION_BOTH
	grow_horizontal = GROW_DIRECTION_BEGIN
	offset_right = -18
	offset_left = -208


func index_at(slot: int) -> int:
	return _indices[slot] if slot >= 0 and slot < _indices.size() else -1


func refresh(player: Player, studio: Portrait.Studio, turn: int, title: String) -> void:
	var free := not player.career_locked and turn == 0 and player.selected >= 0
	var indices: Array[int] = []
	if free:
		var first := floori(player.selected / float(CAPACITY)) * CAPACITY
		if player.selected in _indices:
			first = _indices.front()
		first = mini(first, maxi(0, player.roster.size() - CAPACITY))
		for i in mini(CAPACITY, player.roster.size()):
			indices.append(first + i)
	var wardrobe := not player.wardrobe_locked and player.wardrobe.choices.size() > 1 and player.selected >= 0
	if _indices == indices and _current == player.selected and _turn == turn and _label == title \
			and _show_wardrobe == wardrobe and _language == I18n.language():
		return
	_language = I18n.language()
	_show_wardrobe = wardrobe
	_indices = indices
	_current = player.selected
	_turn = turn
	_label = title
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if free:
		for i in indices.size():
			var index := indices[i]
			var slug := player.roster[index]
			_slot(studio, slug, Roster.display_name(slug), i, index == player.selected)
		var hint := _caption(self, I18n.t("campus.slots"), 13, Style.INK)
		hint.add_theme_color_override("font_outline_color", Style.WHITE)
		hint.add_theme_constant_override("outline_size", 4)
	else:
		var slug := player.roster[player.selected] if player.selected >= 0 else ""
		_slot(studio, slug, title.trim_suffix("  ·  " + I18n.t("campus.rig")), -1, true)
	if wardrobe:
		var hanger := UI.button(self, I18n.t("campus.wardrobe.title"), wardrobe_requested.emit, UI.Tone.SOFT, false,
				Style.vector(WardrobePanel.HANGER, 28), 28)
		hanger.name = "Wardrobe"
		hanger.tooltip_text = I18n.t("campus.wardrobe.shortcut")
		hanger.focus_mode = FOCUS_NONE
	# VBoxContainer grows to fit the new roster, also after leaving a career.
	offset_top = 0
	offset_bottom = 0


func _slot(studio: Portrait.Studio, slug: String, title: String, slot: int, active: bool) -> void:
	var item := Button.new()
	item.name = "Slot%d" % (slot + 1) if slot >= 0 else "Trainee"
	item.accessibility_name = title
	item.tooltip_text = title
	item.focus_mode = FOCUS_NONE
	item.custom_minimum_size = Vector2(190, 54 if slot >= 0 else 64)
	var base := Style.surface(Color("fffdeef2") if not active else Color("eaffbf"), 24)
	base.shadow_size = 3
	base.shadow_offset = Vector2(0, 2)
	base.border_color = Style.TURF if active else Style.WHITE
	item.add_theme_stylebox_override("normal", base)
	var hover := Style.surface(Color("fff3c8"), 24)
	hover.border_color = Color("ffac22")
	item.add_theme_stylebox_override("hover", hover)
	item.add_theme_stylebox_override("pressed", hover)
	if slot >= 0:
		item.pressed.connect(selected.emit.bind(slot))
		item.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	else:
		item.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(item)
	var portrait: Control
	if slug:
		portrait = Portrait.add(item, studio, slug, Portrait.Framing.AVATAR, 44)
	else:
		portrait = TextureRect.new()
		portrait.texture = Icons.CREST
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.mouse_filter = MOUSE_FILTER_IGNORE
		item.add_child(portrait)
	portrait.size = Vector2.ONE * 44
	portrait.position = Vector2(137, 5 if slot >= 0 else 10)
	var text := I18n.character(slug) if slug else title
	var width := 98 if slot >= 0 else 117
	var px := 15
	while px > 11 and Style.font(960).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	var who := _caption(item, text, px, Style.GREEN if active else Style.INK)
	if slot >= 0:
		who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		who.size = Vector2(width, 46)
		who.position = Vector2(34, 3)
	else:
		who.size = Vector2(width, 24)
		who.position = Vector2(14, 7)
	if slug and title != I18n.character(slug):
		var star := TextureRect.new()
		star.mouse_filter = MOUSE_FILTER_IGNORE
		star.texture = Icons.mark("star")
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.size = Vector2(20, 20)
		star.position = Vector2(130, 1)
		item.add_child(star)
	if slot >= 0:
		var key := _caption(item, str(slot + 1), 14, Style.GREEN if active else Style.INK)
		key.add_theme_stylebox_override("normal", Style.keycap(active))
		key.size = Vector2(24, 26)
		key.position = Vector2(7, 13)
		if active:
			var tick := TextureRect.new()
			tick.texture = Icons.mark("check")
			tick.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tick.mouse_filter = MOUSE_FILTER_IGNORE
			tick.position = Vector2(166, 31)
			tick.size = Vector2.ONE * 23
			item.add_child(tick)
	else:
		var badge := I18n.t("campus.turn", [_turn]) if _turn > 0 else I18n.t("campus.rig")
		var turn := _caption(item, badge, 14, Style.BROWN)
		turn.add_theme_stylebox_override("normal", Style.box(Color("ffe187"), 12))
		turn.size = Vector2(104, 23)
		turn.position = Vector2(20, 32)


func _caption(parent: Control, value: String, px: int, tint: Color) -> Label:
	var label := Label.new()
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.text = value
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", Style.font(960))
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label
