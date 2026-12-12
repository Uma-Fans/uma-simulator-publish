extends CanvasLayer

const Style := preload("res://game/ui/meet-theme.gd")
const Result := preload("res://game/race/race-result.gd")
const Results := preload("res://game/race/race-results.gd")
const Pace := preload("res://game/race/race-pace.gd")

var _pace: Label
var _limits: Label
var _effort: Label
var _effort_shell: PanelContainer
var _energy_bar: ProgressBar
var _energy_fill: StyleBoxFlat
var _energy_pct: Label
var _stage_pills: Array[PanelContainer] = []
var _stage_labels: Array[Label] = []
var _summary: Label
var _time: Label
var _cue: Label
var _waiting: Label
var _finish: Results
var _live: Control


func build(title: String, retry: Callable, leave: Callable) -> void:
	var screen := Control.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.theme = Style.make()
	add_child(screen)

	_live = Control.new()
	_live.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(_live)

	# Top-left Uma broadcast telemetry card
	var body := Style.column(7)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var top_card := PanelContainer.new()
	top_card.custom_minimum_size.x = 276
	top_card.position = Vector2(20, 20)
	top_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shell_skin := Style.box(Style.WHITE, Style.WHITE, 0, 14)
	shell_skin.set_border_width_all(2)
	shell_skin.shadow_color = Color(0.35, 0.20, 0.10, 0.22)
	shell_skin.shadow_size = 10
	shell_skin.shadow_offset = Vector2(0, 4)
	top_card.add_theme_stylebox_override("panel", shell_skin)

	var card_stack := Style.column(0)
	card_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Green header strip with surface + running style/stage
	var ribbon := PanelContainer.new()
	ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ribbon_skin := Style.box(Style.ACCENT, Style.GREEN_LIP, 0, 0)
	ribbon_skin.corner_radius_top_left = 12
	ribbon_skin.corner_radius_top_right = 12
	ribbon_skin.border_width_bottom = 3
	ribbon_skin.content_margin_left = 12
	ribbon_skin.content_margin_right = 12
	ribbon_skin.content_margin_top = 6
	ribbon_skin.content_margin_bottom = 6
	ribbon.add_theme_stylebox_override("panel", ribbon_skin)

	var ribbon_row := Style.row(8)
	ribbon_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ribbon_row.add_child(Style.pill(title, Style.WHITE, Style.GREEN_LIP))
	_pace = Style.label("", 13, Style.WHITE)
	_pace.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pace.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ribbon_row.add_child(_pace)
	ribbon.add_child(ribbon_row)
	card_stack.add_child(ribbon)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	margin.add_child(body)
	card_stack.add_child(margin)
	top_card.add_child(card_stack)
	_live.add_child(top_card)

	var header_metrics := Style.row(8)
	header_metrics.alignment = BoxContainer.ALIGNMENT_CENTER
	header_metrics.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_summary = Style.label("", 15, Style.INK)
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time = Style.label("00:00.00", 24, Style.INK)
	header_metrics.add_child(_summary)
	header_metrics.add_child(_time)
	body.add_child(header_metrics)

	# Visual energy bar with 18% fatigue notch
	var energy_head := Style.row(6)
	energy_head.alignment = BoxContainer.ALIGNMENT_CENTER
	energy_head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_energy_pct = Style.label("Energy 100%", 13, Style.TEXT)
	_energy_pct.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	energy_head.add_child(_energy_pct)
	_effort_shell = PanelContainer.new()
	_effort_shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_effort = Style.label("", 11, Style.WHITE)
	_effort_shell.add_child(_effort)
	energy_head.add_child(_effort_shell)
	body.add_child(energy_head)

	var bar_wrap := Control.new()
	bar_wrap.custom_minimum_size = Vector2(0, 14)
	bar_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_energy_bar = ProgressBar.new()
	_energy_bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_energy_bar.show_percentage = false
	_energy_bar.value = 100.0
	_energy_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_energy_bar.add_theme_stylebox_override("background", Style.box(Style.WELL, Style.EDGE, 0, 7))
	_energy_fill = Style.box(Style.ACCENT, Color.TRANSPARENT, 0, 7)
	_energy_bar.add_theme_stylebox_override("fill", _energy_fill)
	bar_wrap.add_child(_energy_bar)

	var notch := ColorRect.new()
	notch.color = Color(0.35, 0.20, 0.10, 0.72)
	notch.anchor_left = 0.18
	notch.anchor_right = 0.18
	notch.anchor_bottom = 1.0
	notch.offset_right = 2.0
	notch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_wrap.add_child(notch)
	body.add_child(bar_wrap)

	_limits = Style.label("", 12, Style.MUTED)
	body.add_child(_limits)

	_waiting = Style.label("", 13, Style.PINK_DEEP)
	_waiting.hide()
	body.add_child(_waiting)

	# Top-center 4-stage race progress strip
	var stage_bar := PanelContainer.new()
	stage_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_bar.add_theme_stylebox_override("panel", Style.box(Style.WHITE, Style.EDGE, 6, 999))
	stage_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	stage_bar.offset_left = -195.0
	stage_bar.offset_right = 195.0
	stage_bar.offset_top = 20.0
	var stage_row := Style.row(4)
	stage_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for stage_name in Pace.STAGES:
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lbl := Style.label(stage_name, 12, Style.MUTED)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.add_child(lbl)
		_stage_pills.append(chip)
		_stage_labels.append(lbl)
		stage_row.add_child(chip)
	stage_bar.add_child(stage_row)
	_live.add_child(stage_bar)

	# Center broadcast cue
	_cue = Style.label("", 58, Style.WHITE)
	_cue.add_theme_color_override("font_outline_color", Style.GREEN_LIP)
	_cue.add_theme_constant_override("outline_size", 12)
	_cue.add_theme_color_override("font_shadow_color", Color(0.22, 0.14, 0.08, 0.45))
	_cue.add_theme_constant_override("shadow_offset_y", 4)
	_cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cue.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_cue.offset_left = -220.0
	_cue.offset_right = 220.0
	_cue.offset_top = 136.0
	_cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_live.add_child(_cue)

	_finish = Results.new()
	screen.add_child(_finish)
	_finish.build(title, retry, leave)


func update_pace(pace: Pace) -> void:
	_pace.text = "%s  ·  %s" % [tr(Pace.NAMES[pace.strategy]), tr(Pace.STAGES[pace.stage])]
	var pct := clampi(roundi(100.0 * pace.energy / pace.capacity), 0, 100)
	_energy_bar.value = pct
	_energy_pct.text = "%s %d%%" % [tr("Energy"), pct]
	_limits.text = "%s %.2f m/s    %s %.2f m/s²" % [
		tr("Cap"), pace.speed_cap, tr("Accel"), pace.acceleration]

	var effort := "Pushing" if pace.pushing else "Saving energy"
	var effort_bg := Style.ACCENT if pace.pushing else Style.SKY
	_energy_fill.bg_color = Style.ACCENT if pct >= 45 else Style.GOLD
	if pace.freshness < 1.0:
		effort = "Fatigued"
		effort_bg = Style.PINK_DEEP
		_energy_fill.bg_color = Style.PINK
	elif pace.spurt >= 0.5:
		effort = "Final spurt"
		effort_bg = Style.ORANGE
	_effort.text = effort
	var effort_skin := Style.box(effort_bg, Color.TRANSPARENT, 0, 999)
	effort_skin.content_margin_left = 9
	effort_skin.content_margin_right = 9
	effort_skin.content_margin_top = 2
	effort_skin.content_margin_bottom = 2
	_effort_shell.add_theme_stylebox_override("panel", effort_skin)

	for i in _stage_pills.size():
		var active := i == pace.stage
		var pill_skin := Style.box(Style.ACCENT if active else Style.WELL, Color.TRANSPARENT, 0, 999)
		pill_skin.content_margin_left = 8
		pill_skin.content_margin_right = 8
		pill_skin.content_margin_top = 3
		pill_skin.content_margin_bottom = 3
		_stage_pills[i].add_theme_stylebox_override("panel", pill_skin)
		_stage_labels[i].add_theme_color_override("font_color", Style.WHITE if active else Style.MUTED)


func update_countdown(gate: int, count: int, seconds: int) -> void:
	_summary.text = tr("Starting gate %d / %d") % [gate, count]
	_cue.text = str(seconds)


func update_race(lap: int, rank: int, count: int, elapsed: float, cue: String) -> void:
	_summary.text = tr("Lap %d / 2     Position %d / %d") % [lap, rank, count]
	_time.text = Result.clock(elapsed)
	_cue.text = cue


func wait_for_field(rank: int, seconds: float, finished: int, count: int) -> void:
	_summary.text = tr("Finished  ·  Position %d / %d") % [rank, count]
	_time.text = Result.clock(seconds)
	_cue.text = ""
	_waiting.text = tr("%d / %d runners finished") % [finished, count]
	_waiting.show()


func show_results(order: Array[Result]) -> void:
	_live.hide()
	_finish.reveal(order)
