extends "res://game/main/ui/shared/overlay.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")
const CourseSummary := preload("res://game/main/apis/catalog/models/CourseSummary.gd")
const RaceConstants := preload("res://game/main/apis/race/RaceConstants.gd")
const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const RunnerSnapshot := preload("res://game/main/apis/race/models/RunnerSnapshot.gd")
const RacePhase := preload("res://game/main/apis/race/models/RacePhase.gd")
const SkillIcon := preload("res://game/main/ui/skills/skill_icon.gd")
const Layer := preload("res://game/main/ui/shared/overlay.gd")
const Feedback := preload("res://game/main/racing/skills/race_skill_feedback.gd")
const RaceCues := preload("res://game/main/racing/race_cues.gd")
const WARNING_TICK := RaceConstants.MAX_TICKS - 30 * RaceConstants.TICK_RATE
const SILKS := [Color("fffdf5"), Color("665047"), Color("ed5367"), Color("398eed"),
		Color("ffdd4b"), Color("42b378"), Color("fe9232"), Color("ef74ac"), Color("a877df")]

var course: CourseSummary
var race_title: String:
	get:
		if not course:
			return ""
		return "%s   ·   %d m   %s" % [I18n.venue(course.venue), course.length, I18n.term("surface", course.surface)]
var controlled := 0
var slugs: Dictionary[int, String] = {}
var gates: Dictionary[int, int] = {}
var cues := RaceCues.new()
var feedback := Feedback.new()
var frame: RaceSnapshot
var runner: RunnerSnapshot
var length := 0.0
var replay := false
var countdown := "":
	get:
		return I18n.t(countdown) if countdown.begins_with("race.") else countdown
# The retained layers have independent invalidation rates. A mouse turn
# only transforms two already drawn nodes. It never re-lays out the field.
var order_layer := Layer.new()
var skill_layer := Layer.new()
var streak_layer := Control.new()
var nav_layer := Node2D.new()
var _marker := Node2D.new()
var _chrome := Layer.new()
var _boxes: Dictionary[Vector3i, StyleBoxFlat] = {}
var _tags: Dictionary[Color, StyleBoxFlat] = {}
var _weather := 0
var _season := 0
var _condition := ""
var _forward := false
var _effort := false
var _easing := false
var _track_relative := false
var _looking := false
var _streak_phase := 0.0
var _streaks := false


func _ready() -> void:
	super._ready()
	streak_layer.mouse_filter = MOUSE_FILTER_IGNORE
	streak_layer.show_behind_parent = true
	streak_layer.draw.connect(_periphery)
	add_child(streak_layer)
	streak_layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_chrome.draw.connect(_draw_chrome)
	add_child(_chrome)
	order_layer.draw.connect(_order)
	add_child(order_layer)
	skill_layer.draw.connect(_skills)
	add_child(skill_layer)
	nav_layer.draw.connect(_draw_needle)
	nav_layer.visible = false
	add_child(nav_layer)
	_marker.draw.connect(_draw_marker)
	_marker.visible = false
	add_child(_marker)
	I18n.events.language_changed.connect(_redraw_all)


func _exit_tree() -> void:
	if I18n.events.language_changed.is_connected(_redraw_all):
		I18n.events.language_changed.disconnect(_redraw_all)


func _redraw_all() -> void:
	_chrome.queue_redraw()
	order_layer.queue_redraw()
	skill_layer.queue_redraw()
	queue_redraw()


func set_conditions(weather: int, season: int, condition: String) -> void:
	_weather = weather
	_season = season
	_condition = condition
	_chrome.queue_redraw()


func race_subtitle() -> String:
	var series := I18n.t("race.replay") if replay else I18n.t("race.series")
	if _condition.is_empty():
		return series
	var details := " · ".join([I18n.term("season", _season), I18n.term("weather", _weather),
			I18n.term("condition", _condition)])
	return series + " · " + details if replay else details


func camera_mode(track_relative: bool, looking: bool) -> void:
	if _track_relative != track_relative or _looking != looking:
		_track_relative = track_relative
		_looking = looking
		_chrome.queue_redraw()


func _process(delta: float) -> void:
	var notices := feedback.visible_count()
	if notices > 0 and feedback.advance(delta):
		# Between the pop and slide-out, only authoritative ticks change
		# the duration bar. Leave the shaped text and stripe in place.
		if notices != feedback.visible_count():
			skill_layer.queue_redraw()
		else:
			for notice in feedback.notices:
				if notice.age < .72 or (notice.age >= Feedback.BANNER_SECONDS - .19 \
						and notice.age - delta < Feedback.BANNER_SECONDS):
					skill_layer.queue_redraw()
					break
	var streaks := runner != null and frame.tick >= 8 and not frame.finished and runner.finishTime == null \
			and runner.speed >= 5 and not cues.blocked and (cues.spurt or cues.draft > 0.0)
	if streaks or _streaks:
		if streaks:
			_streak_phase = fposmod(_streak_phase + delta * 1.95, 1.0)
		_streaks = streaks
		streak_layer.queue_redraw()


func controls(forward: bool, pedal: int) -> void:
	if _forward != forward or _effort != (pedal > 0) or _easing != (pedal < 0):
		_forward = forward
		_effort = pedal > 0
		_easing = pedal < 0
		_chrome.queue_redraw()
		queue_redraw()


func mode_name() -> String:
	if runner and runner.spurt:
		return I18n.t("race.mode.sprint")
	if replay:
		return I18n.t("race.mode.running")
	if cues.pushing:
		return I18n.t("race.mode.push")
	return I18n.t("race.mode.ease") if _easing else I18n.t("race.mode.style_cruise")


func navigation(marker: Vector2, bearing: float) -> void:
	if not runner or frame.tick < 8 or frame.finished or runner.finishTime != null:
		return
	if not replay:
		nav_layer.position = Vector2((310 + size.x - 389 - 246) * .5 + 31, size.y - 45)
		nav_layer.rotation = bearing
		nav_layer.visible = true
	var arrow := marker * size
	_marker.visible = arrow.y >= 112 and Rect2(Vector2.ZERO, size).has_point(arrow)
	_marker.position = arrow


func _draw_needle() -> void:
	nav_layer.draw_colored_polygon(PackedVector2Array([Vector2(0, -15), Vector2(-9, 10),
			Vector2(0, 5), Vector2(9, 10)]), GREEN)


func _draw_marker() -> void:
	var chevron := PackedVector2Array([Vector2(-11, -9), Vector2.ZERO, Vector2(11, -9)])
	_marker.draw_polyline(chevron, WHITE, 9, true)
	_marker.draw_polyline(chevron, Style.PINK, 5, true)


func _order_changed(data: RaceSnapshot) -> bool:
	if not frame or frame.finished != data.finished or (frame.tick < 8) != (data.tick < 8) \
			or data.field.size() != frame.field.size():
		return true
	for i in data.field.size():
		if data.field[i].runnerId != frame.field[i].runnerId:
			return true
	return false


func apply_frame(data: RaceSnapshot) -> void:
	if _order_changed(data):
		order_layer.queue_redraw()
	if not frame or frame.finished != data.finished or (frame.tick < 8) != (data.tick < 8):
		_chrome.queue_redraw()
	frame = data
	for item in data.field:
		if item.runnerId == controlled:
			if not runner or runner.finishTime != item.finishTime or (runner.hp <= 0) != (item.hp <= 0):
				_chrome.queue_redraw()
			runner = item
			feedback.observe(data.tick, item, length)
			if feedback.visible_count() > 0:
				skill_layer.queue_redraw()
			break
	if frame.finished or runner.finishTime != null:
		_marker.visible = false
		nav_layer.visible = false
	queue_redraw()


func _draw_chrome() -> void:
	_chrome._capsule(18, 16, 294, 63)
	_chrome._icon(Icons.CUP, 27, 24, 46)
	_chrome._text(81, 40, race_subtitle(), 13, GREEN, true, 216)
	_chrome._text(81, 64, race_title, 18, INK, true, 216)
	_controls()
	if runner and frame.tick >= 8 and not replay and not frame.finished and runner.finishTime == null:
		_course_compass()


func _draw() -> void:
	if not runner:
		_center(countdown, 44, .8)
		return
	if frame.tick < 8:
		_center(I18n.t("race.go"), 42, .8)
		return
	_progress()
	_runner_status()
	if frame.finished:
		_center(I18n.t("race.dnf") if runner.finishTime == null else I18n.t("race.finish", [runner.rank]), 34, .80 if runner.finishTime != null else .30)


# Only palette, corner radius and border colour vary. Progress and HP
# change the destination rect, never the shared paint resources.
func _box(fill: Color, radius: int, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var key := Vector3i(fill.to_rgba32(), radius, edge.to_rgba32())
	if not _boxes.has(key):
		var paint := Style.box(fill, radius)
		if edge.a > 0:
			paint.set_border_width_all(1)
			paint.border_color = edge
		_boxes[key] = paint
	return _boxes[key]


func style_count() -> int:
	return _boxes.size() + _tags.size()


func _strip(layer: CanvasItem, rect: Rect2, fraction: float, tint: Color) -> void:
	var radius := ceili(rect.size.y * .5)
	layer.draw_style_box(_box(Color("ecdfd4"), radius), rect)
	if fraction <= 0:
		return
	rect.size.x = clampf(rect.size.x * fraction, 2, rect.size.x)
	layer.draw_style_box(_box(tint, radius, tint.darkened(.15)), rect)
	if rect.size.x > 8 and rect.size.y >= 7:
		layer.draw_line(rect.position + Vector2(4, 2.5), Vector2(rect.end.x - 4, rect.position.y + 2.5),
				Color("ffffff87"), 1.6, true)


func _hp(rect: Rect2, fraction: float) -> void:
	var colour := Style.LIME if fraction > .5 else Style.GOLD if fraction > .2 else Style.PINK
	draw_style_box(_box(Color("e8ded3"), 9, Color("c7b5a5")), rect)
	var fill := rect.grow(-2)
	fill.size.x = roundf(fill.size.x * fraction)
	if fill.size.x >= 1:
		draw_style_box(_box(colour, 9, colour.darkened(.21)), fill)
		if fill.size.x > 8:
			var shine := fill.grow(-2)
			shine.size.y = fill.size.y * .28
			draw_style_box(_box(Color("ffffff66"), 9), shine)
	for i in range(1, 10):
		var x := roundf(rect.position.x + 2 + (rect.size.x - 4) * i / 10)
		draw_line(Vector2(x, rect.position.y + 2), Vector2(x, rect.end.y - 2),
				Color("ffffffe6") if i == 5 else Color("ffffffa8"), 2 if i == 5 else 1)


func _progress() -> void:
	var span := clampf(size.x - 650, 280, 500)
	var left := (size.x - span) * .5
	_card(left, 16, span, 75)
	var distance := ceili(maxf(0, length - runner.metres))
	var caption := I18n.t("race.remaining", [distance])
	var time := _clock(float(frame.tick) / RaceConstants.TICK_RATE)
	if runner.finishTime != null:
		caption = I18n.t("race.time")
		time = "%.3f s" % runner.finishTime
	_text(left + 18, 45, caption, 21, GREEN if distance > 200 else BERRY, true, span - 158)
	_icon(Icons.mark("clock"), left + span - 137, 24, 26)
	_text(left + span - 106, 44, time, 18, INK, true, 91, HORIZONTAL_ALIGNMENT_RIGHT)
	var fraction := clampf(runner.metres / maxf(length, 1.0), 0, 1)
	var width := span - 74
	_strip(self, Rect2(left + 24, 61, width, 13), fraction, Style.LIME if distance > 200 else Style.GOLD)
	for phase: float in [1.0 / 6, 2.0 / 3, 5.0 / 6]:
		var tick := roundf(left + 24 + width * phase)
		draw_line(Vector2(tick, 61), Vector2(tick, 74), WHITE, 2)
	_icon(Icons.mark("flag"), left + span - 36, 51, 29)
	var pin := Vector2(left + 24 + width * fraction, 67).round()
	draw_circle(pin, 16, Style.PINK, true, -1, true)
	draw_circle(pin, 14, WHITE, true, -1, true)
	_icon(Icons.SHOE, pin.x - 13, pin.y - 13, 26)


func _order() -> void:
	if not runner or frame.tick < 8:
		return
	var x := size.x - 264
	var count: int = frame.field.size()
	var step := minf(27, floorf((size.y - 170) / maxi(1, count)))
	order_layer._card(x, 16, 246, 50 + count * step)
	Style.ribbon(order_layer, Rect2(x + 6, 21, 234, 32))
	order_layer._icon(Icons.mark("flag"), x + 14, 23, 27)
	Style.outlined(order_layer, Vector2(x + 47, 42), I18n.t("race.order") if frame.finished else I18n.t("race.live"), 15)
	Style.outlined(order_layer, Vector2(x + 172, 42), "#%d / %d" % [runner.rank, count], 15, GREEN, WHITE, 60)
	for i: int in frame.field.size():
		var r := frame.field[i]
		var id := r.runnerId
		var mine := id == controlled
		var y := 57 + i * step
		if mine or i % 2 == 0:
			var tint := Color("dafa9b") if mine else Style.BISCUIT
			order_layer.draw_style_box(_box(tint, 9), Rect2(x + 6, y, 234, step - 1))
		order_layer._text(x + 9, y + 18, str(r.rank), 15, AMBER if i < 3 else MUTED, true, 23, HORIZONTAL_ALIGNMENT_CENTER)
		var gate: int = gates[id]
		var silk: Color = SILKS[(gate - 1) % SILKS.size()]
		var block := _box(silk, 5, silk.darkened(.19))
		order_layer.draw_style_box(block, Rect2(x + 36, y + 2, 24, 22))
		var digit := INK if gate in [1, 5] else WHITE
		Style.outlined(order_layer, Vector2(x + 36, y + 18), str(gate), 14, silk.darkened(.2), digit, 24, 2)
		order_layer._text(x + 68, y + 18, I18n.character(slugs[id]), 15, GREEN if mine else INK, mine, 165)


func _runner_status() -> void:
	var show_reserve: bool = not frame.finished and runner.finishTime == null
	var height := 167 if show_reserve else 120
	var y := size.y - height - 19
	_card(18, y, 292, height)
	_icon(Icons.SHOE, 29, y + 5, 36)
	_text(71, y + 32, "%.1f" % (runner.speed * 3.6), 26, INK, true, 66)
	_text(140, y + 32, "km/h", 15, MUTED, true)
	Style.ribbon(self, Rect2(201, y + 8, 96, 30))
	var phase := I18n.term("phase", RacePhase.label(runner.phase)).to_upper()
	Style.outlined(self, Vector2(201, y + 28), phase, 12 if _span(phase, 14, true) > 90 else 14, GREEN, WHITE, 96)
	var hp := clampf(runner.hp / maxf(.001, runner.maxHp), 0, 1)
	_icon(Icons.mark("heart"), 30, y + 46, 25)
	_text(59, y + 64, "HP", 15, INK, true)
	_hp(Rect2(86, y + 49, 162, 18), hp)
	_text(250, y + 64, "%d%%" % roundi(hp * 100), 15, INK, true, 46, HORIZONTAL_ALIGNMENT_RIGHT)
	var state := mode_name()
	var colour := AMBER if runner.spurt or cues.pushing else GREEN
	if runner.finishTime != null:
		state = I18n.t("race.finished")
	elif frame.finished:
		state = I18n.t("race.dnf")
		colour = BERRY
	elif frame.tick >= WARNING_TICK:
		state = I18n.t("race.time_left", [_clock(float(RaceConstants.MAX_TICKS - frame.tick) / RaceConstants.TICK_RATE)])
		colour = BERRY
	elif cues.blocked:
		state = I18n.t("race.blocked")
		colour = AMBER
	elif runner.speed < .01:
		state = I18n.t("race.standing") if replay else I18n.t("race.move")
	elif runner.hp <= 0:
		state = I18n.t("race.exhausted")
		colour = BERRY
	elif cues.draft > 0.0:
		state = I18n.t("race.wake", [state, 4.0 * cues.draft])
		colour = Color("037782")
	var tint := Color("daf9fa") if colour == Color("037782") else Style.PALE if colour == GREEN else Color("fff0c4") if colour == AMBER else Color("ffdfeb")
	var chip := _box(tint, 15, tint.lerp(colour, .32))
	draw_style_box(chip, Rect2(30, y + 78, 267, 31))
	_text(30, y + 99, state, 16, colour, true, 267, HORIZONTAL_ALIGNMENT_CENTER)
	if show_reserve:
		_reserve(y + 131)


func _reserve(y: float) -> void:
	var caption := I18n.t("race.reserve", [roundi(cues.sprint_metres)])
	var tint := GREEN
	if cues.sprint_metres < 1:
		caption = I18n.t("race.save")
		tint = BERRY
	elif runner.phase in [RacePhase.Value.LATE, RacePhase.Value.FINAL] and not runner.spurt and not replay:
		caption += "  ·  " + I18n.t("race.control.rmb_accel")
	_text(30, y, caption, 15, tint, true, 267, HORIZONTAL_ALIGNMENT_CENTER)
	var drive := I18n.t("race.drive_rate", [roundi(100 * cues.efficiency), cues.hp_per_second]) if cues.hp_per_second >= 0 \
			else I18n.t("race.drive", [roundi(100 * cues.efficiency), roundi(cues.push_cost)])
	var colour := BERRY if cues.efficiency < .5 else AMBER if cues.efficiency < .99 else MUTED
	_text(30, y + 23, drive, 14, colour, true, 267, HORIZONTAL_ALIGNMENT_CENTER)


# Lightweight peripheral speed/wake lines without a full-screen post-process.
func _periphery() -> void:
	if not _streaks:
		return
	for side in [-1.0, 1.0]:
		var edge := size.x if side > 0 else 0.0
		for i in 5:
			var u := fposmod(_streak_phase + i * .41, 1.0)
			var y := size.y * (.4 + i * .055)
			var at := Vector2(edge - side * (1.0 - u) * 68, y)
			var alpha := .44 * sin(PI * u)
			if cues.spurt:
				streak_layer.draw_line(at, at + Vector2(side * 45, (i - 2) * 7), Color(1, .89, .56, alpha), 2)
			if cues.draft > 0:
				var start := at + Vector2(0, 12)
				var end := start + Vector2(side * 30, 7)
				streak_layer.draw_line(start, end, Color(.3, 1, 1, alpha * cues.draft), 3)


func _skills() -> void:
	var expanded := 0
	var compact := 0
	for notice in feedback.notices:
		if notice.age < Feedback.BANNER_SECONDS and expanded < 2:
			_banner(notice, 102 + 78 * expanded)
			expanded += 1
		else:
			if compact < 6:
				var x := 18 + 45 * compact
				var y := 102 + 78 * expanded
				skill_layer._card(x, y, 43, 49)
				skill_layer._icon(_skill_icon(notice.id), x + 3, y + 2, 37)
				if notice.remaining > 0:
					_strip(skill_layer, Rect2(x + 4, y + 40, 35, 5), float(notice.remaining) / notice.duration, SkillIcon.tint(notice.id))
			compact += 1
	if compact > 6:
		var y := 110 + 78 * expanded
		skill_layer._capsule(290, y, 47, 33)
		skill_layer._text(290, y + 22, "+%d" % (compact - 6), 15, GREEN, true, 47, HORIZONTAL_ALIGNMENT_CENTER)


func _skill_icon(id: int) -> Texture2D:
	return Icons.mark("heart") if id == 0 else SkillIcon.texture(id)


func _banner(notice: Feedback.Notice, y: float) -> void:
	var id := notice.id
	var tint := SkillIcon.tint(id) if id else Color("42c996")
	var detail := SkillIcon.effect_label(id) if id else I18n.t("skill.kind.recovery")
	if notice.incoming:
		tint = Color("fc4867")
		detail = I18n.t("skill.hit", [I18n.t("skill.effect.slowdown") if id == 110581 else detail])
	if notice.net_hp > 0:
		detail += I18n.t("skill.gain", [notice.net_hp])
	var title: String = I18n.skill_name(id) if id else I18n.t("skill.restored")
	var edge := minf(notice.age, Feedback.BANNER_SECONDS - notice.age)
	var x := 18.0 - 340.0 * pow(maxf(0.0, 1.0 - edge / .19), 3.0)
	if not _tags.has(tint):
		var tag := Style.surface(tint.lerp(WHITE, .88), 17)
		tag.border_color = tint
		tag.shadow_size = 3
		tag.shadow_offset = Vector2(0, 2)
		_tags[tint] = tag
	skill_layer.draw_style_box(_tags[tint], Rect2(x, y, 320, 70))
	if id:
		SkillIcon.stripe(skill_layer, Rect2(x + 6, y + 9, 6, 52), id)
	var spring := 1.0 - exp(-9.0 * notice.age) * cos(19.0 * notice.age)
	var side := 56 * spring
	skill_layer._icon(_skill_icon(id), x + 43 - side / 2, y + 35 - side / 2, side)
	skill_layer._text(x + 79, y + 27, title, 18, INK, true, 228)
	skill_layer._text(x + 79, y + 50, detail, 14, BERRY if notice.incoming else INK, true, 175 if notice.remaining > 0 else 228)
	if notice.remaining > 0:
		var seconds := notice.remaining / Feedback.HZ
		skill_layer._text(x + 257, y + 50, "~%.1f s" % seconds, 13, MUTED, true, 50, HORIZONTAL_ALIGNMENT_RIGHT)
		_strip(skill_layer, Rect2(x + 79, y + 56, 228, 6), float(notice.remaining) / notice.duration, tint)
	var shine := 25.0 * sin(PI * clampf(notice.age / .55, 0, 1))
	if shine > 1:
		skill_layer._icon(Icons.mark("glint"), x + 69 - shine / 2, y + 7 - shine / 2, shine)


func _controls() -> void:
	var x := size.x - 389
	var y := size.y - 66
	if replay:
		_chrome._capsule(size.x - 180, y, 162, 46)
		_chrome._row(size.x - 163, y + 23, [["Esc", I18n.t("race.control.exit")]])
		return
	if not runner or frame.tick < 8:
		_chrome._capsule(x, y - 24, 371, 70)
		_chrome._key(x + 18, y - 1, "W", _forward)
		var prompt := I18n.t("race.control.hold") if _forward else I18n.t("race.control.green")
		if runner:
			prompt = I18n.t("race.control.keep") if _forward else I18n.t("race.control.run")
		_chrome._text(x + 63, y + 5, prompt, 16, GREEN, true, 290)
		var steering := I18n.t("race.control.track") if _track_relative else I18n.t("race.control.steering")
		_chrome._text(x + 18, y + 30, I18n.t("race.control.help", [steering]), 14, MUTED, true, 340)
		return
	if frame.finished or runner.finishTime != null:
		return
	var tired: bool = runner.hp <= 0
	_chrome._capsule(x, y - 37, 371, 83)
	var after := _chrome._key(x + 14, y - 14, "WASD", _forward)
	_chrome._text(after + 6, y - 9, I18n.t("race.control.move"), 14, INK, true)
	after = _chrome._key(x + 127, y - 14, I18n.t("race.control.mouse"))
	_chrome._text(after + 6, y - 9, I18n.t("race.control.look") if _track_relative or _looking else I18n.t("race.control.steer"), 14, INK, true)
	_chrome._row(x + 250, y - 14, [["Esc", I18n.t("race.control.pause")]])
	after = _chrome._key(x + 14, y + 20, I18n.t("race.control.lmb_decel"), _easing)
	_chrome._text(after + 6, y + 25, I18n.t("race.action.decelerate"), 14, GREEN if _easing else INK, true, x + 184 - after - 6)
	after = _chrome._key(x + 191, y + 20, I18n.t("race.control.rmb_accel"), _effort and not tired)
	_chrome._text(after + 6, y + 25, I18n.t("race.control.off") if tired else I18n.t("race.action.accelerate"), 14, MUTED if tired else GREEN, true, x + 363 - after - 6)


func _course_compass() -> void:
	var x := (310 + size.x - 389 - 246) * .5
	var y := size.y - 45
	_chrome._capsule(x, y - 30, 246, 58)
	var centre := Vector2(x + 31, y)
	_chrome.draw_circle(centre, 19, Style.PALE, true, -1, true)
	_chrome.draw_arc(centre, 19, 0, TAU, 48, Style.LIME, 2, true)
	var mode := I18n.t("race.control.track") if _track_relative else I18n.t("race.control.free")
	_chrome._text(x + 61, y - 3, I18n.t("race.control.looking") if _looking else mode, 16, GREEN, true, 176)
	_chrome._text(x + 61, y + 16, I18n.t("race.control.switch"), 14, MUTED, true, 176)


func _clock(seconds: float) -> String:
	return "%d:%05.2f" % [floori(seconds / 60), fmod(seconds, 60)]


func _center(label: String, px: int, height := .30) -> void:
	var w := maxf(_span(label, px, true) + 58, 100)
	var pos := Vector2((size.x - w) * .5, size.y * height - 40)
	draw_style_box(Style.gloss(Style.GRASS, Style.TURF, Style.RIM), Rect2(pos, Vector2(w, 78)))
	var start := (pos + Vector2(0, 36 + px * .35)).round()
	draw_string_outline(Style.font(950), start, label, HORIZONTAL_ALIGNMENT_CENTER, w, px, 6, GREEN)
	_text(start.x, start.y, label, px, WHITE, true, w, HORIZONTAL_ALIGNMENT_CENTER)
