## Click-through overlay on the regular orbit camera.
extends "res://game/main/ui/shared/overlay.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")
const Session := preload("res://game/main/apis/training/models/TrainingSessionView.gd")
const Library := preload("res://game/main/career/workouts/exercises/library.gd")
const Exercise := preload("res://game/main/career/workouts/exercises/exercise.gd")

const Radar := preload("res://game/main/ui/navigation/campus_radar.gd")

var radar := Radar.new()
var exercise: Exercise
var session: Session
var saving := false
@onready var _clock := exercise.player.get_node_or_null("../Clock") if exercise else null
@onready var _weather := exercise.player.get_node_or_null("../Weather") if exercise else null


func _ready() -> void:
	super()
	radar.hide()
	radar.player = exercise.player
	radar.journey = exercise.approach.journey
	add_child(radar)


func _physics_process(_delta: float) -> void:
	var showing := exercise.guiding and not exercise.active and exercise.index < exercise.targets.size()
	radar.tracking = showing
	if showing:
		var goal := radar.journey.goal
		radar.goal = Vector3(goal.x, exercise.entrance.y, goal.y)
	radar.visible = showing


func _draw() -> void:
	if not exercise:
		return
	var e := exercise
	var finished := e.index == e.targets.size()
	var can_travel := e.can_travel()
	var offset := e.destination - e.player.global_position
	if e.approach.direct and can_travel:
		offset = e.entrance - e.player.global_position
	var distance := offset.slide(Vector3.UP).length()
	var relative := offset.rotated(Vector3.UP, -e.player.orbit.rotation.y)
	var direction := Vector2(relative.x, relative.z).normalized()
	_progress()
	if _clock:
		var left := maxf(radar.extent + 283 if radar.visible else 294.0, size.x * .5 - 58)
		_capsule(left, 16, 116, 46)
		_time_of_day(left, 15, floori(_clock.minutes), _weather)
	var width := 287 if can_travel else 114
	var right := size.x - 18 - width
	_capsule(right, 16, width, 46)
	if can_travel:
		_row(right + 16, 39, [["T", I18n.t("career.workouts.entrance")]])
	_row(size.x - 115, 39, [["B", I18n.t("career.workouts.pause")]])
	if radar.visible or (e.approach.direct and can_travel):
		_approach(e, direction, distance)
		return
	if not finished:
		if e is Library and not e.active and not e.guiding and distance < 7.5:
			_shelf_labels(e)
		else:
			_world_pin(e, distance)
	var body_width := maxf(_span(e.headline, 21, true), _span(e.instruction, 16))
	var w := clampf(body_width + 128, 560, minf(762, size.x - 44))
	var x := (size.x - w) * .5
	var y := size.y - 121
	_card(x, y, w, 102)
	_compass(Vector2(x + 47, y + 38), 23, direction, distance < .72 or finished)
	var range_text := I18n.t("career.workouts.arrived") if finished else "%.1f m" % distance if distance < 10 else "%.0f m" % distance
	_text(x + 7, y + 84, range_text, 16, GREEN, true, 80, HORIZONTAL_ALIGNMENT_CENTER)
	draw_line(Vector2(x + 91, y + 11), Vector2(x + 91, y + 88), Style.EDGE, 2)
	_text(x + 106, y + 26, e.detail.to_upper(), 14, GREEN, true, w - 328)
	if not e.metric.is_empty():
		var span := minf(_span(e.metric, 15, true) + 20, 202)
		var chip := Rect2(x + w - span - 14, y + 7, span, 25)
		draw_style_box(Style.box(Color("fff0bd"), 12), chip)
		_text(chip.position.x + 8, y + 25, e.metric, 15, AMBER, true, span - 16, HORIZONTAL_ALIGNMENT_CENTER)
	_text(x + 106, y + 54, e.headline, 21, INK, true, w - 124)
	_text(x + 106, y + 81, e.instruction, 16, MUTED, false, w - 124)
	if e.boost >= 0.0 and e.active:
		_bar(x + 106, y + 88, w - 124, 7, e.boost, Style.BLUE)
	var feedback := e.feedback
	if not feedback.is_empty():
		var span := _span(feedback, 19, true)
		_capsule((size.x - span) * .5 - 48, 80, span + 69, 45)
		_icon(Icons.mark("star"), (size.x - span) * .5 - 36, 89, 27)
		_text((size.x - span) * .5, 109, feedback, 19, AMBER, true)


func _approach(e: Exercise, direction: Vector2, distance: float) -> void:
	var label: String = I18n.landmark(Exercise.Approach.PLACES[e.kind])
	var instruction := e.instruction
	var metric := e.metric
	if e.approach.direct:
		instruction = e.campus_hint(I18n.t("career.workouts.paths_hint"))
		metric = I18n.t("career.workouts.direct", [distance])
	var width := maxf(482, _span(instruction, 16) + 94)
	var x := (size.x - width) * .5
	var y := size.y - 99
	_card(x, y, width, 80)
	if e.approach.direct:
		_compass(Vector2(x + 37, y + 40), 19, direction, false)
	else:
		_icon(Icons.SPORTS[e.kind], x + 13, y + 16, 47)
	_text(x + 70, y + 30, label, 21, INK, true)
	_text(x + 70, y + 30, metric, 17, GREEN, true, width - 90, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(x + 70, y + 59, instruction, 16, MUTED, false, width - 84)


func _progress() -> void:
	var e := exercise
	var group: int = session.participants.size()
	var saved := int(session.progress)
	var count := e.targets.size()
	var left := radar.extent + 5 if radar.visible else 18.0
	_card(left, 16, 266, 91)
	Style.ribbon(self, Rect2(left + 5, 21, 256, 34))
	_icon(Icons.SPORTS[e.kind], left + 13, 22, 30)
	Style.outlined(self, Vector2(left + 51, 44), I18n.term("activity", e.kind), 18)
	var party := I18n.t("career.workouts.solo_short") if group == 1 else I18n.t("career.workouts.group", [group])
	Style.outlined(self, Vector2(left + 163, 43), party, 14, GREEN, WHITE, 93)
	# A completed split stays gold until the server confirms the checkpoint.
	var step := 244.0 / count
	for i in count:
		var colour := Style.LIME if i < saved else Style.GOLD
		_bar(left + 13 + i * step, 62, step - 5, 10, 1 if i < e.index else 0, colour)
	_text(left + 14, 94, "%d / %d" % [e.index, count], 16, INK, true)
	var status := I18n.t("career.workouts.active_training" if e.active else "career.workouts.ready")
	if saving:
		status = I18n.t("career.saving")
	elif saved > 0:
		status = I18n.t("career.workouts.split", [saved, roundi(100 * float(session.grades[saved - 1]))])
	_text(left + 76, 94, status, 15, AMBER if saving else GREEN, true, 176, HORIZONTAL_ALIGNMENT_RIGHT)


func _shelf_labels(study: Library) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or absf(study.player.global_position.x + 31.9) > .90:
		return
	var used: Array[Rect2] = []
	var order := [0, 1, 2]
	if study.selected >= 0:
		order.erase(study.selected)
		order.push_front(study.selected)
	for i: int in order:
		if study.volumes[i].is_empty():
			continue
		var point: Vector3 = study.volumes[i].marker + Vector3(-.17, .34, 0)
		if camera.is_position_behind(point):
			continue
		var anchor := camera.unproject_position(point)
		if not Rect2(22, 130, size.x - 44, size.y - 290).has_point(anchor):
			continue
		var title: String = I18n.t("career.workouts.book." + study.target.books[i].title)
		var selected := study.selected == i
		var tint := Style.GOLD if selected else Style.LIME
		var width := _span(title, 16, true) + 24
		var left := clampf(anchor.x - width * .5, 18, size.x - width - 18)
		var box := Rect2(left, anchor.y - 63, width, 32)
		for slot in used.size() + 1:
			if not used.any(func(area: Rect2) -> bool: return area.intersects(box.grow(3))):
				break
			box.position.y -= 36
		if box.position.y < 128:
			continue
		used.append(box)
		draw_line(box.get_center(), anchor, INK, 4, true)
		draw_line(box.get_center(), anchor, tint, 2, true)
		draw_circle(anchor, 5, tint, true, -1, true)
		var paper := Style.surface(Style.CREAM if selected else Style.PALE, 10)
		paper.border_color = tint
		draw_style_box(paper, box)
		_text(box.position.x + 12, box.position.y + 22, title, 16, AMBER if selected else GREEN, true)


func _world_pin(e: Exercise, distance: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if not camera or distance < 2.6:
		return
	var goal := e.destination + Vector3.UP * (1.2 if e.kind == "Swimming" else 2.0)
	if camera.is_position_behind(goal):
		return
	var at := camera.unproject_position(goal)
	if not Rect2(30, 119, size.x - 60, size.y - 256).has_point(at):
		return
	if distance > 9.0 and at.y > 160:
		var label := "%.0f m" % distance
		var span := _span(label, 15, true)
		var x := clampf(at.x - span * .5, 18, size.x - span - 18)
		_capsule(x - 11, at.y - 46, span + 22, 29)
		_text(x, at.y - 26, label, 15, GREEN, true)
	for pass_id in 2:
		draw_polyline(PackedVector2Array([at + Vector2(-9, -8), at, at + Vector2(9, -8)]),
				WHITE if pass_id == 0 else Style.LIME, 9 if pass_id == 0 else 5, true)
