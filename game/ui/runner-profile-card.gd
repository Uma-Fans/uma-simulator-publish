extends VBoxContainer

# 赛马娘能力与适性详情卡：参考原版《赛马娘》详情页结构，展示立绘金框横幅、
# 绿底五维能力表（含评级徽标与 /1200 上限）以及场地/距离/跑法三行适应性矩阵。
const Portraits := preload("res://game/ui/character-portraits.gd")
const Profile := preload("res://game/race/race-profile.gd")
const Pace := preload("res://game/race/race-pace.gd")
const Roster := preload("res://game/ui/character-roster.gd")
const Style := preload("res://game/ui/meet-theme.gd")

const STAT_KEYS := ["Speed", "Stamina", "Power", "Guts", "Wit"]

var _compact := false
var _current_path := ""
var _portrait: TextureRect
var _name_label: Label
var _slug_label: Label
var _best_style_box: HBoxContainer
var _stat_ranks: Array[Label] = []
var _stat_rank_shells: Array[PanelContainer] = []
var _stat_values: Array[Label] = []
var _surface_chips: HBoxContainer
var _distance_chips: HBoxContainer
var _style_chips: HBoxContainer


func setup(compact := false) -> void:
	_compact = compact
	add_theme_constant_override("separation", 10 if compact else 12)
	if not compact:
		add_child(_build_hero_banner())
	else:
		add_child(_build_compact_header())
	add_child(_build_stat_table())
	add_child(_build_aptitude_matrix())


func display(character_path: String) -> void:
	_current_path = character_path
	if _name_label == null:
		return
	var profile := Profile.new(character_path, "Runner proxy")
	if get_tree() != null:
		_portrait.texture = Portraits.for_node(self, character_path)
	_name_label.text = Roster.display_name(character_path)
	if _slug_label != null:
		var slug := character_path.get_file().get_basename()
		var sub: String = Roster.DISPLAY_NAMES.get(slug, slug.capitalize()) if not slug.is_empty() else "Academy Proxy"
		_slug_label.text = sub
		_slug_label.visible = _slug_label.text != _name_label.text

	if _best_style_box != null:
		_clear_children(_best_style_box)
		var best := profile.preferred_style([0, 0, 0, 0])
		_best_style_box.add_child(Style.aptitude_chip(Pace.NAMES[best], profile.styles[best], true))

	var values := [profile.speed, profile.stamina, profile.power, profile.guts, profile.wit]
	for i in values.size():
		var val := roundi(values[i])
		var rank := Style.stat_rank(values[i])
		_stat_values[i].text = str(val)
		_stat_ranks[i].text = rank
		var badge_skin := Style.box(Style.stat_rank_color(rank), Color("#FFFFFF"), 0, 6)
		badge_skin.set_border_width_all(1)
		_stat_rank_shells[i].add_theme_stylebox_override("panel", badge_skin)

	_clear_children(_surface_chips)
	_surface_chips.add_child(Style.aptitude_chip("Turf", profile.surfaces[0], _compact))
	_surface_chips.add_child(Style.aptitude_chip("Dirt", profile.surfaces[1], _compact))

	_clear_children(_distance_chips)
	_distance_chips.add_child(Style.aptitude_chip("Sprint", profile.sprint, _compact))

	_clear_children(_style_chips)
	for i in Pace.NAMES.size():
		var chip := Style.aptitude_chip(Pace.NAMES[i], profile.styles[i], _compact)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_style_chips.add_child(chip)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _name_label != null:
		display(_current_path)


func _build_hero_banner() -> PanelContainer:
	var banner := PanelContainer.new()
	var skin := Style.box(Color("#EAF7EC"), Color("#D2E7D3"), 12, 12)
	skin.set_border_width_all(1)
	banner.add_theme_stylebox_override("panel", skin)

	var line := Style.row(14)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(92, 100)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	line.add_child(Style.portrait_frame(_portrait, true))

	var info := Style.column(5)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	_slug_label = Style.label("", 12, Style.PINK)
	_name_label = Style.label("", 24, Style.INK)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_best_style_box = Style.row(6)
	info.add_child(_slug_label)
	info.add_child(_name_label)
	info.add_child(_best_style_box)
	line.add_child(info)
	banner.add_child(line)
	return banner


func _build_compact_header() -> HBoxContainer:
	var line := Style.row(10)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(54, 60)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	line.add_child(Style.portrait_frame(_portrait, true))

	var info := Style.column(3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_label = Style.label("", 19, Style.INK)
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_best_style_box = Style.row(6)
	info.add_child(_name_label)
	info.add_child(_best_style_box)
	line.add_child(info)
	return line


func _build_stat_table() -> PanelContainer:
	var frame := PanelContainer.new()
	var frame_skin := Style.box(Style.WHITE, Style.ACCENT, 0, 10)
	frame_skin.set_border_width_all(2)
	frame.clip_contents = true
	frame.add_theme_stylebox_override("panel", frame_skin)

	var table := Style.column(0)

	# Green 5-column header strip matching the Uma Musume trainee card
	var header_shell := PanelContainer.new()
	var header_skin := Style.box(Color("#67C728"), Color.TRANSPARENT, 0, 0)
	header_skin.content_margin_top = 4
	header_skin.content_margin_bottom = 4
	header_shell.add_theme_stylebox_override("panel", header_skin)
	var header_row := Style.row(0)
	for i in STAT_KEYS.size():
		if i > 0:
			header_row.add_child(_v_divider(Color(1, 1, 1, 0.45)))
		var title := Style.label(STAT_KEYS[i], 12 if _compact else 13, Style.WHITE)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header_row.add_child(title)
	header_shell.add_child(header_row)
	table.add_child(header_shell)

	# White 5-column values strip with rank badge + value /1200
	var value_row := Style.row(0)
	_stat_ranks.clear()
	_stat_rank_shells.clear()
	_stat_values.clear()
	for i in STAT_KEYS.size():
		if i > 0:
			value_row.add_child(_v_divider(Color("#E6DDD0")))
		var cell := MarginContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("margin_left", 4)
		cell.add_theme_constant_override("margin_right", 4)
		cell.add_theme_constant_override("margin_top", 5 if _compact else 7)
		cell.add_theme_constant_override("margin_bottom", 5 if _compact else 7)

		var inner := Style.row(5)
		inner.alignment = BoxContainer.ALIGNMENT_CENTER

		var rank_shell := PanelContainer.new()
		rank_shell.custom_minimum_size = Vector2(26 if _compact else 30, 26 if _compact else 30)
		rank_shell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var rank_label := Style.label("G+", 12 if _compact else 13, Style.WHITE)
		rank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rank_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		rank_shell.add_child(rank_label)
		_stat_rank_shells.append(rank_shell)
		_stat_ranks.append(rank_label)
		inner.add_child(rank_shell)

		var nums := Style.column(-2)
		nums.alignment = BoxContainer.ALIGNMENT_CENTER
		var val_label := Style.label("0", 16 if _compact else 18, Style.INK)
		val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var cap_label := Style.label("/1200", 10, Style.MUTED)
		cap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		nums.add_child(val_label)
		nums.add_child(cap_label)
		_stat_values.append(val_label)
		inner.add_child(nums)

		cell.add_child(inner)
		value_row.add_child(cell)
	table.add_child(value_row)
	frame.add_child(table)
	return frame


func _build_aptitude_matrix() -> PanelContainer:
	var shell := PanelContainer.new()
	shell.add_theme_stylebox_override("panel", Style.box(Style.WELL, Style.EDGE, 10 if _compact else 12, 11))
	var rows := Style.column(7 if _compact else 8)

	_surface_chips = Style.row(6)
	_distance_chips = Style.row(6)
	_style_chips = Style.row(5)

	rows.add_child(_aptitude_row("Surface aptitude", _surface_chips))
	rows.add_child(_h_divider())
	rows.add_child(_aptitude_row("Distance aptitude", _distance_chips))
	rows.add_child(_h_divider())
	rows.add_child(_aptitude_row("Style aptitude", _style_chips))

	shell.add_child(rows)
	return shell


func _aptitude_row(label_key: String, chips: HBoxContainer) -> HBoxContainer:
	var line := Style.row(8)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	var heading := Style.label(label_key, 12 if _compact else 13, Style.TEXT)
	heading.custom_minimum_size.x = 74 if _compact else 86
	line.add_child(heading)
	chips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(chips)
	return line


func _v_divider(color: Color) -> ColorRect:
	var sep := ColorRect.new()
	sep.color = color
	sep.custom_minimum_size.x = 1
	sep.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return sep


func _h_divider() -> ColorRect:
	var sep := ColorRect.new()
	sep.color = Color("#E4DACD")
	sep.custom_minimum_size.y = 1
	return sep


func _clear_children(container: Node) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
