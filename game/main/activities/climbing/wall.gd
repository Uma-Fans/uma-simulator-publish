extends "res://game/main/activities/player_activity.gd"

const Ground := preload("res://game/main/player/ground.gd")
const WallMotion := preload("res://game/main/activities/climbing/wall_motion.gd")

enum State { FREE, GRAB, CLIMB, PULL_UP, RELEASE }

const REACH := 0.82
const GRAB_TIME := 0.32
const PULL_TIME := 1.10
const RELEASE_TIME := 0.21

var active: bool:
	get: return _state != State.FREE

var _pose := WallMotion.new()
var _state := State.FREE
var _toward: Vector3
var _anchor: Vector3
var _begin: Vector3
var _yaw: float
var _end: Vector3
var _speed := Vector2.ZERO
var _weight := 0.0


func _init(player: CharacterBody3D, facing: Node3D, gait: Gait) -> void:
	super(Mode.WALL, player, facing, gait)


func reset() -> void:
	_state = State.FREE
	_weight = 0.0
	_speed = Vector2.ZERO
	_pose = WallMotion.new()


func hint(use_key := "E") -> String:
	match _state:
		State.PULL_UP:
			return I18n.t("campus.hint.mantle")
		State.GRAB, State.CLIMB:
			return I18n.t("campus.hint.climb", [use_key])
		State.RELEASE:
			return ""
		_:
			return I18n.t("campus.hint.grip", [use_key])


func nearby() -> Dictionary:
	var face := _approach()
	if face.is_empty():
		return {}
	return {"kind": "wall", "node": face.collider, "point": face.position}


func available() -> bool:
	return not _approach().is_empty()


func start() -> bool:
	var face := _approach()
	if face.is_empty():
		return false
	reset()
	_begin = _player.global_position
	_yaw = _facing.rotation.y
	_toward = face.direction
	_anchor = face.target
	_pose.gap = face.distance
	_end = face.landing
	if _end.is_finite():
		_pose.lip = _end.y - _anchor.y
	_player.velocity = Vector3.ZERO
	_state = State.GRAB
	return true


func _approach() -> Dictionary:
	if active or not _gait.pose.rig:
		return {}
	var at := _player.global_position
	var face := _face(at, _facing.global_basis.z)
	if face.is_empty():
		return {}
	var toward: Vector3 = -face.normal.slide(Vector3.UP).normalized()
	var gap := maxf(0.352, 0.355 * _gait.pose.size)
	var motion := toward * (toward.dot(face.position - at) - gap) + Vector3.UP * 0.012
	var hit := KinematicCollision3D.new()
	if _player.test_move(_player.global_transform, motion, hit) and hit.get_remainder().length() > 0.075:
		return {}
	var target := at + motion
	var landing := _landing(target, toward, gap)
	if not landing.is_finite() and not _has_grip(target, toward, gap):
		return {}
	return {"direction": toward, "target": target, "distance": gap, "landing": landing,
			"collider": face.collider, "position": face.position}


func release() -> void:
	if not active or _state == State.RELEASE:
		return
	_player.velocity = -_toward * 1.05
	_state = State.RELEASE


func tick(delta: float, stick: Vector2, _direction: Vector3) -> bool:
	match _state:
		State.FREE:
			return active
		State.GRAB:
			_weight = minf(1.0, _weight + delta / GRAB_TIME)
			var t := smoothstep(0.0, 1.0, _weight)
			_facing.rotation.y = lerp_angle(_yaw, atan2(_toward.x, _toward.z), t)
			_facing.position.y = move_toward(_facing.position.y, 0.0, delta)
			_player.move_and_collide(_begin.lerp(_anchor, t) - _player.global_position)
			if _weight == 1.0:
				if _player.global_position.distance_to(_anchor) > 0.075:
					release()
				else:
					_state = State.CLIMB
		State.CLIMB:
			_climb(stick, delta)
		State.PULL_UP:
			_mantle(delta)
		State.RELEASE:
			_weight = maxf(0.0, _weight - delta / RELEASE_TIME)
			_player.velocity.y -= Ground.GRAVITY * delta
			_player.move_and_slide()
			if _weight == 0.0:
				_state = State.FREE
	_pose.elapsed += delta
	_gait.update(delta, 0.0, _pose.sample, smoothstep(0.0, 1.0, _weight))
	return active


func _climb(stick: Vector2, delta: float) -> void:
	var at := _player.global_position
	var size := _gait.pose.size
	var left := Vector3.UP.cross(_toward)
	var desired := -stick * Vector2(0.60, 0.80) * size
	_speed = _speed.move_toward(desired, 5.0 * delta)
	var next := at + (left * _speed.x + Vector3.UP * _speed.y) * delta
	var face := _face(next, _toward)
	# Follow shallow relief, with a narrow margin so crossing a window or a
	# corner cannot pull the climber through an opening or to another wall.
	var depth := INF if face.is_empty() else _toward.dot(face.position - next)
	if absf(depth - _pose.gap) > 0.18 or face.normal.dot(-_toward) < 0.9:
		_speed = Vector2.ZERO
		_pose.advance(Vector2.ZERO, delta, size)
		return
	_end = _landing(at, _toward, depth)
	var lip := _end.y - at.y
	var high := 1.50 * size
	_pose.lip = move_toward(minf(high, _pose.lip), minf(high, lip), delta * 2.0)
	if stick.y < 0.0 and lip <= _gait.pose.rest.Arm_L.y + 0.035:
		_begin = at
		_state = State.PULL_UP
		return
	# A narrow top can support hands but not feet. Stop at the last grip
	# while still allowing the player to traverse sideways or descend.
	if _speed.y > 0.0 and not _end.is_finite() and not _has_grip(next, _toward, depth):
		_speed.y = 0.0
		next.y = at.y
	next += _toward * clampf(depth - _pose.gap, -delta, delta)
	var hit := _player.move_and_collide(next - at)
	if hit and hit.get_normal().dot(_toward) < -0.70:
		# When the capsule brushes a sill, keep moving in the wall plane.
		var slide := hit.get_remainder().slide(hit.get_normal())
		if not slide.is_zero_approx():
			hit = _player.move_and_collide(slide)
	if hit and _speed.y < 0.0 and hit.get_normal().y > 0.7:
		release()
	var moved := _player.global_position - at
	_pose.advance(Vector2(left.dot(moved), moved.y), delta, size)


func _mantle(delta: float) -> void:
	_pose.pull = minf(1.0, _pose.pull + delta / PULL_TIME)
	var target := _begin.lerp(_end, smoothstep(0.59, 1.0, _pose.pull))
	target.y = lerpf(_begin.y, _end.y + 0.04, smoothstep(0.0, 0.60, _pose.pull))
	target.y -= 0.04 * smoothstep(0.9, 1.0, _pose.pull)
	var hit := _player.move_and_collide(target - _player.global_position)
	if hit and _player.global_position.distance_to(target) > 0.015:
		release()
		return
	_pose.lip = move_toward(_pose.lip, _end.y - _player.global_position.y, delta * 5.0)
	_pose.over = _toward.dot(_player.global_position - _begin)
	_weight = 1.0 - smoothstep(0.52, 1.0, _pose.pull)
	if _pose.pull == 1.0:
		_state = State.FREE
		# The capsule is already just above the verified support. Snap to
		# that surface without driving the boots through it for a tick.
		_player.velocity = Vector3.ZERO
		_player.apply_floor_snap()
		_gait.gesture.settle(false)


# Find an upright patch spanning the body. Use actual hit normals, including
# oblique wall runs. Curbs, rail slats and isolated poles lack this support.
func _face(at: Vector3, forward: Vector3) -> Dictionary:
	for height: float in [0.58, 0.41, 0.96, 1.19, 0.75]:
		var source := at + Vector3.UP * height
		var center := _ray(source, source + forward * REACH)
		if center.is_empty() or absf(center.normal.y) > 0.17 or center.normal.dot(forward) > -0.60:
			continue
		var left: Vector3 = center.normal.cross(Vector3.UP).normalized()
		var broad := true
		for side: float in [-1.0, 1.0]:
			var test: Vector3 = center.position + left * side * 0.18 + Vector3.DOWN * 0.16
			var edge := _ray(test + center.normal * 0.32, test - center.normal * 0.18)
			if edge.is_empty() or edge.normal.dot(center.normal) < 0.88:
				broad = false
				break
		if broad:
			return center
	return {}


func _has_grip(at: Vector3, toward: Vector3, depth: float) -> bool:
	var shoulder := at + Vector3.UP * (_gait.pose.rest.Arm_L.y - 0.20 * _gait.pose.size)
	return not _ray(shoulder, shoulder + toward * (depth + 0.18)).is_empty()


# Confirm the near lip and the standing surface, then sweep the player's full
# capsule over both segments. A projecting lintel must not become a shortcut.
func _landing(at: Vector3, toward: Vector3, depth: float) -> Vector3:
	var edge := at + toward * depth
	var high := Vector3.UP * (_gait.pose.rest.Arm_L.y + 0.20)
	var top := _ray(edge + toward * 0.08 + high, edge + toward * 0.08 + Vector3.UP * 0.36)
	if top.is_empty() or top.normal.y < 0.9:
		return Vector3.INF
	var lip: float = top.position.y
	var landing := edge + toward * 0.25
	landing.y = lip + 0.005
	var left := Vector3.UP.cross(toward)
	for side: float in [-1.0, 1.0]:
		var foot := landing + left * side * 0.125
		var support := _ray(foot + Vector3.UP * 0.065, foot - Vector3.UP * 0.065)
		if support.is_empty() or support.normal.y < 0.9:
			return Vector3.INF
	var lift := Vector3.UP * (landing.y - at.y + 0.04)
	var base := _player.global_transform
	base.origin = at
	if _player.test_move(base, lift):
		return Vector3.INF
	var above := base.translated(lift)
	if _player.test_move(above, toward * (depth + 0.25)):
		return Vector3.INF
	return landing


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(a, b, _player.collision_mask, [_player.get_rid()])
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(ray)
	# Movable door leaves occlude the wall behind them but cannot carry
	# a hand, a foot or a landing, even when C overrides the E prompt.
	return {} if hit.get("collider") is AnimatableBody3D else hit
