## One exercise observes the real player. Only a completed physical section emits evidence.
@abstract
extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")

signal completed(sample: Dictionary)
signal achieved

const Session := preload("res://game/main/apis/training/models/TrainingSessionView.gd")
const Target := preload("res://game/main/apis/training/models/DrillTarget.gd")
const Point := preload("res://game/main/apis/training/models/FieldPoint.gd")
const Player := preload("res://game/main/player/player.gd")
const Approach := preload("res://game/main/career/workouts/exercises/approach.gd")
const Trace := preload("res://game/main/career/workouts/exercises/motion_trace.gd")
const Markers := preload("res://game/main/career/workouts/field/markers.gd")
const Venue := preload("res://game/main/career/workouts/venue_binding.gd")
const Mode := Player.Mode

var player: Player
var markers: Markers
var kind: String
var layout: Dictionary
var targets: Array[Target]
var index: int
var target: Target
var trace := Trace.new()
var approach := Approach.new()
var guiding := false
var active := false
var destination: Vector3
var all_saved := false
var headline := "":
	get:
		return I18n.t("career.workouts.session_complete") if index == targets.size() else headline
var instruction := "":
	get:
		if index == targets.size():
			return I18n.t("career.workouts.all_saved" if all_saved else "career.workouts.last_section")
		return instruction
var metric := ""
var detail := ""
var entrance: Vector3
var entrance_yaw := 0.0
var boost := -1.0
var remaining := 0.0
var elapsed := 0.0
var feedback: String:
	get:
		if _feedback_time <= 0:
			return ""
		# Cues take either a split time or the translation key of a book.
		var arg: Variant = I18n.t(_feedback_arg) if _feedback_arg is String else _feedback_arg
		return I18n.t(_feedback_key, [] if arg == null else [arg])
var _feedback_key := ""
var _feedback_arg: Variant
var _feedback_time := 0.0


func bind(body: Player, world: Markers, session: Session) -> void:
	player = body
	approach.journey.bind(body)
	markers = world
	layout = Venue.for_session(session)
	kind = session.activity
	targets = session.targets
	index = int(session.progress)
	target = targets[index]
	setup()


@abstract func setup() -> void
@abstract func tick(delta: float) -> void
@abstract func stop() -> void


func update(delta: float) -> void:
	_feedback_time = maxf(0.0, _feedback_time - delta)
	if index < targets.size():
		elapsed += delta
		tick(delta)
		_guide()


func _guide() -> void:
	guiding = false
	if active or index == targets.size():
		return
	var waypoint := approach.next(player.global_position, kind, entrance)
	if not waypoint.is_finite():
		return
	guiding = true
	headline = I18n.t("career.workouts.follow", [I18n.landmark(Approach.PLACES[kind])])
	detail = I18n.t("career.workouts.follow_hint")
	metric = I18n.t("career.workouts.distance_left", [approach.journey.remaining])
	instruction = campus_hint(I18n.t("career.workouts.direct_hint"))
	destination = waypoint


func cue(key: String, seconds := 1.9, arg: Variant = null) -> void:
	_feedback_key = key
	_feedback_arg = arg
	_feedback_time = seconds


func record(sample: Dictionary, shelf_id := "", positive := true) -> void:
	sample.objectId = shelf_id if target.action == "Read" else target.finishId
	index += 1
	if index < targets.size():
		target = targets[index]
	else:
		active = false
		detail = ""
		metric = ""
		markers.clear()
	if positive:
		achieved.emit()
	completed.emit(sample)


func point(mark: Point, y := .055) -> Vector3:
	return Vector3(mark.x, y, mark.z)


func horizontal(a: Vector3, b: Vector3) -> float:
	return (a-b).slide(Vector3.UP).length()


# Ordinary E interactions stay with ActivityController. Only a temporary section
# marker without a campus equivalent may claim the command here.
func use_mark() -> bool:
	return false


func can_travel() -> bool:
	return not active and index < targets.size() and player.global_position.distance_to(entrance) > 14.0


func travel() -> void:
	if not can_travel():
		return
	# An explicit shortcut to the approach. Never move the player by accepting a session.
	player.reset_position()
	player.global_position = entrance
	player.orbit.rotation.y = entrance_yaw
	player.orbit.rotation.x = -.22
	player.facing.rotation.y = entrance_yaw + PI
	player.reset_physics_interpolation()


func campus_hint(fallback: String) -> String:
	# Keep doors and equipment usable even while en route to a different activity.
	var gear := player.activity
	if gear.mode != Mode.GROUND:
		return gear.hint()
	match gear.target.get("kind"):
		"door": return "E   " + gear.prompt()
		"bike":
			if kind == "Cycling" and not gear.target.stationary:
				return I18n.t("career.workouts.take_bike")
		"swim":
			if kind == "Swimming":
				return I18n.t("career.workouts.enter_pool")
	return fallback
