extends "res://game/main/activities/player_activity.gd"

const Poses := preload("res://game/main/activities/furniture/furniture_pose.gd")
const Curves := preload("res://game/main/animation/baked/motion_curves.tres")
const MealProps := preload("res://game/main/activities/furniture/meals/meal_props.gd")
const MotionLayer := preload("res://game/main/animation/actions/motion_layer.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const Reading := preload("res://game/main/activities/furniture/books/reading.gd")
const SeatPath := preload("res://game/main/activities/furniture/seat_path.gd")
const Seating := preload("res://game/main/activities/furniture/seating.gd")
const CHANNELS := ["Spine", "Chest", "Neck", "Shoulder_L", "Shoulder_R"]
const READ_TIME := 1.94
const BED_TIME := 2.02
const BITE_TIME := MealProps.BITE_TIME
const BITES := MealProps.MealMesh.MOUTHFULS

var _poses: Poses
var spot := {}
var seating := Seating.new()
var _exit := SeatPath.new()
var duration := 0.0
var reading := Reading.new()
var props := MealProps.new()
var layers: Dictionary[String, MotionLayer] = {}
var active := false
var weight := 0.0
var elapsed := 0.0
var finished := false
var _start: Vector3
var _seat: Vector3
var _yaw: float
var _target_yaw: float
var _leave := false
var _waiting := false
var _rising := 0.0
var _beside := 1.0


func _init(player: CharacterBody3D, facing: Node3D, gait: Gait) -> void:
	super(Mode.FURNITURE, player, facing, gait)
	_poses = Poses.new(facing, seating, props, layers)
	for action in ["read", "sit", "eat", "rest"]:
		layers[action] = MotionLayer.new(action, CHANNELS, 0, 59, 30.0)


func bind() -> void:
	props.bind(_facing)
	reading.bind(_facing)


func start(place: Dictionary) -> void:
	spot = place
	active = true
	_leave = false
	_waiting = false
	_rising = 0.0
	finished = false
	weight = 0.0
	elapsed = 0.0
	_start = _player.global_position
	_yaw = _facing.rotation.y
	_seat = spot.point
	_seat.y = spot.floor
	var look: Vector3 = spot.forward
	if spot.kind in ["eat", "sit"]:
		seating.begin(spot)
		if spot.kind == "eat":
			props.begin(spot.tray)
		duration = seating.duration
	elif spot.kind == "read":
		reading.begin(place.book)
		_seat = place.stance
		duration = READ_TIME + minf(.58, _start.distance_to(_seat) * .62)
	elif spot.kind == "rest":
		duration = BED_TIME
	_target_yaw = atan2(look.x, look.z)
	_beside = 1.0 if (_start - _seat).dot(Vector3.UP.cross(look)) > 0.0 else -1.0
	_player.velocity = Vector3.ZERO


# The aisle is clear beside a bed. Looking from the headboard would put
# the spring arm behind the slats in small rooms.
func view() -> Vector3:
	match spot.kind:
		"rest": return Vector3(-0.51, _target_yaw + _beside * 1.59, 2.35)
		"read": return Vector3(-0.19, _target_yaw - 1.55, 1.82)
		"eat": return Vector3(-0.32, _target_yaw - 0.92, 1.87)
		_: return Vector3(-0.22, _target_yaw + _beside * 0.91, 2.51)


func returning() -> bool:
	return _leave


func release() -> void:
	_leave = not _waiting
	_waiting = false


func reset() -> void:
	seating.restore()
	reading.restore()
	props.restore()
	weight = 0.0
	active = false
	spot = {}


func hint(use_key := "E") -> String:
	if _waiting:
		return I18n.t("campus.hint.blocked", [use_key])
	if _leave:
		return I18n.t("campus.hint.returning") if spot.kind == "read" else I18n.t("campus.hint.standing")
	if weight < 1.0 and spot.kind == "read":
		return I18n.t("campus.hint.picking", [use_key])
	if weight < 1.0 and spot.kind == "rest":
		return I18n.t("campus.hint.lying", [use_key])
	if weight < 1.0 and seating.route:
		return I18n.t("campus.hint.sitting", [use_key])
	match spot.get("kind"):
		"read": return I18n.t("campus.hint.reading", [use_key])
		"eat":
			if finished:
				return I18n.t("campus.hint.finished", [use_key])
			return I18n.t("campus.hint.eating", [mini(BITES, int(MealProps.turns_at(elapsed)) + 1), BITES, use_key])
		"rest": return I18n.t("campus.hint.resting", [use_key])
		_: return I18n.t("campus.hint.seated", [use_key])


func tick(delta: float, _stick: Vector2, _direction: Vector3) -> bool:
	# The serving may disappear after E, before the character reaches it.
	# Cancel the transfer without creating utensils at the old location.
	if spot.kind == "eat" and not finished and (not is_instance_valid(spot.tray)
			or not spot.tray.is_visible_in_tree() or not spot.tray.global_transform.is_equal_approx(spot.tray_frame)):
		props.restore()
		spot.kind = "sit"
		_leave = true
	if _leave:
		_waiting = not seating.route.is_empty() and not _exit.return_clear(
				_player, spot.host, seating.route, seating.walked)
		if _waiting:
			# During an interrupted approach a passer-by can already be in
			# our old spot. Stop here if still standing clear of the chair.
			if seating.bend == 0.0 and spot.host.global_transform.is_equal_approx(spot.frame) \
					and _exit.standing_clear(_player, _player.global_position):
				reset()
				return false
	# Pause the transfer, keeping breathing, face and fabric live. On
	# cancellation release the palms smoothly from the bracing pose.
	if not _waiting:
		_rising = move_toward(_rising, 1.0 if _leave else 0.0, delta / .26)
		weight = move_toward(weight, 0.0 if _leave else 1.0, delta / duration)
	if weight == 1.0:
		elapsed += delta
	var travel := _player.global_position
	var blend: float
	if seating.route:
		seating.move(_player, _facing, _yaw, weight)
		blend = smoothstep(.67, 1.0, seating.walked)
	elif spot.kind == "read":
		_player.global_position = _start.lerp(_seat, smoothstep(0.0, .33, weight))
		_facing.rotation.y = lerp_angle(_yaw, _target_yaw, smoothstep(0.0, .27, weight))
		blend = smoothstep(.16, .375, weight)
		if not reading.move(weight, elapsed, _gait.pose.size, _leave):
			_leave = true
			return active
	else:
		blend = _bed_entry()
	if spot.kind == "eat" and not finished and elapsed >= MealProps.DURATION:
		finished = true
		props.finish_meal(spot.tray)
	var step := minf(1.65, travel.distance_to(_player.global_position) / delta)
	var hold := seating.grip_weight()
	if seating.route:
		var close := smoothstep(0, .056, weight)
		var front := 1.0 - smoothstep(0, .5, seating.bend)
		var back := 1.0 - smoothstep(.71, 1, seating.bend)
		var narrow: bool = seating.route.pause and seating.route.get("room", 0.0) < .056
		var action := seating.reach_chair.bind(_facing) if hold > 0.0 else _sample
		var speed := step if hold > 0.0 else step * (1.0 - blend)
		_gait.transfer(delta, speed, action, hold if hold > 0.0 else blend,
				Pose.Support.NARROW_AISLE if narrow else Pose.Support.CHAIR, close * Vector2(front, back))
	elif spot.kind == "rest":
		var near := smoothstep(0, .105, weight) * (1.0 - smoothstep(.471, .58, weight))
		var front := 1.0 - smoothstep(.38, .556, weight)
		_gait.transfer(delta, step * (1.0 - blend), _sample, blend, Pose.Support.BED, near * Vector2(front, 1))
	else:
		_gait.update(delta, step * (1.0 - blend), _sample, blend)
	if weight == 0.0:
		reset()
	return active


func _sample(pose: Pose) -> void:
	var respiration := Curves.sample(Curves.BREATH, fposmod(elapsed / 3.2, 1.0))
	var breath := 2.0 * respiration.x - 1.0
	if spot.kind == "read":
		reading.posture(pose)
		pose.turns.Chest *= Quaternion(Vector3.RIGHT, .012 * breath)
		pose.turns.Neck *= Quaternion(Vector3.RIGHT, -.012 * respiration.y)
		Poses.gesture(pose, layers[spot.kind], .5 - .5 * cos(1.42 * elapsed))
		# The last partial line and the next page start at different
		# positions. Let the gaze land at the top margin across the wrap.
		var head := pose.turns.Head * Quaternion(Vector3.UP, .066)
		var neck := pose.turns.Neck * Quaternion(Vector3.UP, .048)
		reading.hands(pose)
		var page := fposmod(elapsed, 4.6)
		var margin := 1.0 - smoothstep(.0, .28, minf(page, 4.6 - page))
		margin *= smoothstep(.88, 1., weight)
		pose.turns.Head = pose.turns.Head.slerp(head, margin)
		pose.turns.Neck = pose.turns.Neck.slerp(neck, margin)
		pose.attend(.81, -.55, margin)
	elif spot.kind == "rest":
		_poses.rest(pose, breath, spot, _seat, _beside, elapsed, weight, _rising)
	else:
		_poses.sit(pose, breath, spot, _player.global_position.y, elapsed, weight, _rising, finished)


# Turn the back to the bed, sit at the exposed edge, then lift both feet
# before pivoting over the duvet. Reverse the same phases when interrupted.
func _bed_entry() -> float:
	var edge: Vector3 = _seat + Vector3.UP.cross(spot.forward) * _beside * .409
	var walk := smoothstep(0, .26, weight)
	var sit := smoothstep(.245, .48, weight)
	var pivot := smoothstep(.57, .91, weight)
	var point := _start.lerp(spot.stance, walk)
	_player.global_position = point.lerp(edge, sit).lerp(_seat, pivot)
	var yaw := _target_yaw + _beside * PI * .5 * (1.0 - pivot)
	_facing.rotation.y = lerp_angle(_yaw, yaw, walk)
	return sit
