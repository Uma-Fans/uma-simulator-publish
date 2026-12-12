extends Control

# 比赛结果面板：采用原版赛马娘「着順」风格，展示金色冠军荣誉卡、9 人奖牌名次列表与“再来一局/返回赛道”操作。
const Portraits := preload("res://game/ui/character-portraits.gd")
const Style := preload("res://game/ui/meet-theme.gd")
const Result := preload("res://game/race/race-result.gd")

var _mode: String
var _retry_action: Callable
var _leave_action: Callable
var _retry: Button
var _finish_order: Array[Result] = []


func build(title: String, retry: Callable, leave: Callable) -> void:
	_mode = title
	_retry_action = retry
	_leave_action = leave
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func reveal(order: Array[Result]) -> void:
	_finish_order = order
	var dim := Style.scrim()
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var sheet := Style.column(12)
	var badge := tr("%s  ·  2 laps") % tr(_mode)
	var panel := Style.card("Race results", sheet, 880, 18, badge)
	center.add_child(panel)

	var columns := Style.row(16)
	sheet.add_child(columns)
	var winner := _winner(order[0])
	columns.add_child(winner)

	var scores := Style.column(5)
	scores.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(scores)
	var headings := Style.row(8)
	headings.add_child(Style.label("Place   Runner", 13, Style.MUTED))
	headings.add_spacer(false)
	headings.add_child(Style.label("Total time", 13, Style.MUTED))
	scores.add_child(headings)

	var entries: Array[Control] = []
	for index in order.size():
		var cell := _row(order[index], index + 1)
		scores.add_child(cell)
		entries.append(cell)

	var controls := Style.row(10)
	controls.alignment = BoxContainer.ALIGNMENT_END
	sheet.add_child(controls)
	controls.add_child(Style.button("Back to track", _leave_action))
	_retry = Style.button("Race again", _retry_action, true)
	_retry.custom_minimum_size.x = 136
	controls.add_child(_retry)
	show()
	_animate(dim, panel, winner, entries)


func _winner(result: Result) -> PanelContainer:
	var card := Style.column(10)
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	var block := PanelContainer.new()
	block.custom_minimum_size.x = 248
	var skin := Style.box(Style.GOLD_SOFT, Style.GOLD, 16, 14)
	skin.set_border_width_all(2)
	skin.border_width_bottom = 4
	block.add_theme_stylebox_override("panel", skin)
	block.add_child(card)

	card.add_child(Style.pill("1st place", Style.GOLD, Style.WHITE, Style.GOLD_DEEP))
	card.add_child(Style.portrait_frame(_photo(result.model, Vector2(194, 202)), true))

	var winner_name := Style.label(result.title, 22, Style.INK)
	winner_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	winner_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(winner_name)

	var time_shell := PanelContainer.new()
	var time_skin := Style.box(Style.WHITE, Style.GOLD, 0, 999)
	time_skin.set_border_width_all(2)
	time_skin.content_margin_left = 16
	time_skin.content_margin_right = 16
	time_skin.content_margin_top = 4
	time_skin.content_margin_bottom = 4
	time_shell.add_theme_stylebox_override("panel", time_skin)
	var time := Style.label(Result.clock(result.seconds), 22, Style.GOLD_DEEP)
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_shell.add_child(time)
	card.add_child(time_shell)
	return block


func _row(result: Result, rank: int) -> PanelContainer:
	var line := Style.row(9)
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.custom_minimum_size.y = 32

	var rank_bg := Style.WELL
	var rank_fg := Style.TEXT
	var rank_border := Style.EDGE
	if rank == 1:
		rank_bg = Style.GOLD
		rank_fg = Style.WHITE
		rank_border = Style.GOLD_DEEP
	elif rank == 2:
		rank_bg = Color("#AEB9C4")
		rank_fg = Style.WHITE
		rank_border = Color("#7E8B98")
	elif rank == 3:
		rank_bg = Color("#D68954")
		rank_fg = Style.WHITE
		rank_border = Color("#A55B2B")

	var rank_badge := PanelContainer.new()
	rank_badge.custom_minimum_size = Vector2(26, 26)
	var r_skin := Style.box(rank_bg, rank_border, 0, 7)
	r_skin.set_border_width_all(1)
	rank_badge.add_theme_stylebox_override("panel", r_skin)
	var number := Style.label(str(rank), 14, rank_fg)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rank_badge.add_child(number)
	line.add_child(rank_badge)

	line.add_child(_photo(result.model, Vector2(30, 32)))
	var runner := Style.label(result.title, 15, Style.INK if result.is_player else Style.TEXT)
	runner.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	runner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(runner)
	if result.is_player:
		line.add_child(Style.pill("You", Style.PINK, Style.WHITE))

	var time := Style.label(Result.clock(result.seconds), 16, Style.INK)
	time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	time.custom_minimum_size.x = 80
	line.add_child(time)

	var cell := PanelContainer.new()
	var row_bg := Style.TURF_SOFT if result.is_player else (Style.GOLD_SOFT if rank == 1 else Style.WHITE)
	var row_border := Style.ACCENT if result.is_player else (Style.GOLD if rank == 1 else Style.EDGE)
	var row_skin := Style.box(row_bg, row_border, 4, 9)
	row_skin.set_border_width_all(2 if result.is_player else 1)
	cell.add_theme_stylebox_override("panel", row_skin)
	cell.add_child(line)
	return cell


func _photo(model: String, dimensions: Vector2) -> TextureRect:
	var image := TextureRect.new()
	image.custom_minimum_size = dimensions
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture = Portraits.for_node(self, model)
	return image


func _animate(dim: ColorRect, panel: Control, winner: Control, entries: Array[Control]) -> void:
	dim.modulate.a = 0.0
	panel.modulate.a = 0.0
	winner.modulate.a = 0.0
	winner.scale = Vector2(0.92, 0.92)
	for entry in entries:
		entry.modulate.a = 0.0
	var motion := create_tween().set_parallel()
	motion.tween_property(dim, "modulate:a", 1.0, 0.28)
	motion.tween_property(panel, "modulate:a", 1.0, 0.32).set_delay(0.16)
	motion.tween_property(winner, "modulate:a", 1.0, 0.42).set_delay(0.38)
	motion.tween_property(winner, "scale", Vector2.ONE, 0.56).set_delay(0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for index in entries.size():
		motion.tween_property(entries[index], "modulate:a", 1.0, 0.23).set_delay(0.58 + index * 0.065)
	_retry.grab_focus()
