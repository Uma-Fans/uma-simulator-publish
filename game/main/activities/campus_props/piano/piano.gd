## A fixed bench. Retrace the same walk, sideways seat transfer and reach,
## even when the player cancels before hearing the first note.
extends RefCounted

const Gait := preload("res://game/main/animation/gait.gd")
const Access := preload("res://game/main/activities/campus_props/piano/piano_access.gd")
const PianoPose := preload("res://game/main/activities/campus_props/piano/piano_pose.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const Seating := preload("res://game/main/activities/furniture/seating.gd")
const SeatPath := preload("res://game/main/activities/furniture/seat_path.gd")
const REACH := .57

var elapsed := -1.0
var returning := false
var waiting := false
var _spot := {}
var _player: CharacterBody3D
var _facing: Node3D
var _gait: Gait
var _seat := Seating.new()
var _exit := SeatPath.new()
var _yaw := .0
var _time := .0


func _init(player: CharacterBody3D, facing: Node3D, gait: Gait) -> void:
	_player = player
	_facing = facing
	_gait = gait


func start(spot: Dictionary) -> void:
	_spot = spot
	_yaw = _facing.rotation.y
	_player.velocity = Vector3.ZERO
	_seat.begin(spot)
	_time = 0.0
	elapsed = -(_seat.duration + REACH)
	returning = false
	waiting = false


func release() -> void:
	returning = not waiting
	waiting = false


func reset() -> void:
	if _spot:
		_player.global_position = _seat.route.path[0]
		_facing.rotation.y = _yaw
		if _time > 0.0:
			# A model swap can resample the last action before another tick.
			_gait.update(0.0, 0.0)
		_seat.restore()
		_spot = {}
	_time = 0.0
	elapsed = -1.0
	returning = false
	waiting = false


func tick(delta: float) -> bool:
	var duration := _seat.duration + REACH
	waiting = returning and not _can_leave()
	if not waiting:
		_time = move_toward(_time, 0.0 if returning else duration, delta)
	if elapsed < 0.0:
		elapsed = _time - duration
	elif not returning:
		elapsed += delta
	var at := _player.global_position
	_seat.move(_player, _facing, _yaw, minf(1.0, _time / _seat.duration))
	var mix := smoothstep(_seat.duration - Seating.LOWER - .34, _seat.duration - Seating.LOWER, _time)
	var speed := minf(1.65, at.distance_to(_player.global_position) / delta)
	var pressure := Vector2.ONE * mix * (1.0 - _seat.bend)
	_gait.transfer(delta, speed * (1.0 - mix), _sample, mix, Pose.Support.CHAIR, pressure)
	PianoPose.drape_tail(_gait.pose, _seat.bend, _spot.depth, elapsed)
	if _time == 0.0:
		reset()
		return false
	return true


# A passer-by can take the original approach while we play. Stop at the
# safe end of the bench instead, or fade to standing in place mid-walk.
func _can_leave() -> bool:
	var route := _seat.route
	var stand: Vector3 = route.path[-1] if _seat.bend > 0.0 else _player.global_position
	if _seat.bend > 0.0 and not Access.slide_clear(_player, _spot, stand):
		return false
	if Access.walk_clear(_player, route, _seat.walked):
		return true
	if not _exit.standing_clear(_player, stand):
		return false
	route.path = PackedVector3Array([stand])
	route.length = 0.0
	return true


func _sample(pose: Pose) -> void:
	var play := smoothstep(_seat.duration, _seat.duration + REACH, _time)
	var edge := _facing.to_local(_spot.marker)
	PianoPose.sample(pose, _seat, _spot, _player.global_position.y, edge, elapsed, play)
