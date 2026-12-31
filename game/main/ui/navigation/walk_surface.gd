## Physics queries for the ground ribbon. A shut door can be opened with E.
## Its frame and an already-open leaf beside the passage are solid obstacles.
extends RefCounted

# Driven by the HUD's next physics tick. Synchronous steering and the offline
# walk survey use a zero deadline and never wait for another tick.
signal next_slice

var deadline := 0
var cancelled := false

const Doors := preload("res://game/main/campus/doors/doors.gd")
const Ground := preload("res://game/main/player/ground.gd")
const RISE := Ground.MAX_RISE
const SAMPLE := .22
var _world: World3D
var _doors: Doors
var _floor := PhysicsRayQueryParameters3D.new()
var _body := PhysicsShapeQueryParameters3D.new()
var _lift: float
var _closed: Array[RID] = []
var _heights: Dictionary[Vector3, float] = {}


func bind(player: CharacterBody3D) -> void:
	_world = player.get_world_3d()
	_heights.clear()
	_doors = player.get_node_or_null("../Doors") as Doors
	_floor.collision_mask = 1
	_body.collision_mask = 1
	var capsule := (player.get_node("Capsule").shape as CapsuleShape3D).duplicate() as CapsuleShape3D
	capsule.height -= RISE
	_lift = RISE + capsule.height * 0.5
	_body.shape = capsule
	refresh_doors()


func refresh_doors() -> void:
	var leaves: Array[RID] = []
	var moving := false
	if _doors:
		for door in _doors.doors:
			if door.progress > 0. and door.progress < 1.:
				moving = true
			if not door.want_open:
				for leaf in door.leaves:
					leaves.append(leaf.get_rid())
	if moving or leaves != _closed:
		_heights.clear()
	if leaves == _closed:
		return
	_closed = leaves
	_floor.exclude = leaves
	_body.exclude = leaves


func height(at: Vector2, level: float) -> float:
	_floor.from = Vector3(at.x, level + RISE + .025, at.y)
	_floor.to = Vector3(at.x, level - .55, at.y)
	var hit := _world.direct_space_state.intersect_ray(_floor)
	if hit.is_empty() or hit.normal.y < .52:
		return INF
	return hit.position.y


# A new approach can share hundreds of samples on the same road. Never
# cache clearance sweeps, the player's immediate surroundings or failed hits.
func ribbon_height(at: Vector2, level: float) -> float:
	var sample := Vector3(at.x, level, at.y)
	if _heights.has(sample):
		return _heights[sample]
	var h := height(at, level)
	if is_finite(h):
		if _heights.size() >= 4096:
			_heights.clear()
		_heights[sample] = h
	return h


func open(a: Vector2, b: Vector2, level: float, end: float) -> bool:
	_body.transform = Transform3D(Basis.IDENTITY, Vector3(a.x, level + _lift, a.y))
	_body.motion = Vector3(b.x - a.x, end - level, b.y - a.y)
	var space := _world.direct_space_state
	return space.intersect_shape(_body, 1).is_empty() and space.cast_motion(_body)[0] >= 1.0


## Test a proposed connection, never just its end points. Return the actual
## level reached so a route on a different storey can't be joined through a wall.
func traverse(a: Vector2, level: float, b: Vector2) -> float:
	var steps := maxi(1, ceili(a.distance_to(b) / SAMPLE))
	return _section(a, level, b, steps, 0, steps)


func exhausted() -> bool:
	return deadline > 0 and Time.get_ticks_usec() >= deadline


# Use identical endpoints and interpolation fractions even if a long
# connection takes several slices. Each capsule query stays on the main thread.
func connection(a: Vector2, level: float, b: Vector2) -> float:
	if cancelled:
		return INF
	if not deadline:
		return traverse(a, level, b)
	var steps := maxi(1, ceili(a.distance_to(b) / SAMPLE))
	for i in range(0, steps, 2):
		if exhausted():
			await next_slice
			if cancelled:
				return INF
		level = _section(a, level, b, steps, i, mini(i + 2, steps))
		if not is_finite(level):
			break
	return level


func _section(a: Vector2, level: float, b: Vector2, steps: int, first: int, last: int) -> float:
	var p := a.lerp(b, float(first) / steps)
	for i in range(first + 1, last + 1):
		var q := a.lerp(b, float(i) / steps)
		var h := height(q, level)
		if not is_finite(h) or absf(h - level) > RISE + .025 or not open(p, q, level, h):
			return INF
		level = h
		p = q
	return level
