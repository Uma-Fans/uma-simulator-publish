## Cancellable pull step and threshold guidance for the actor opening a door.
## All actual movement still goes through the actor's normal ground solver.
extends RefCounted

const Door := preload("res://game/main/campus/doors/door.gd")
const MAX_STEP := 1.65
const SPEED := 2.1
const FLOOR_STEP := .16
const STAND_OFF := .025
const LANE_MARGIN := .020
const LANE_DEPTH := .70

var door: Door
var pulling := false
var stance := Vector3.INF
var finished := false
var remaining := 1.65
var _entry: Vector3
var _away: Vector3
var _start: Vector3
var _crossing := false
var _space: PhysicsDirectSpaceState3D
var _body: PhysicsShapeQueryParameters3D
var _offset_lane := false


func plan(panel: Door, actor: CharacterBody3D) -> bool:
	door = panel
	var leaf := door.leaves[0]
	if is_zero_approx(leaf.turn):
		return false
	_start = actor.global_position
	var closed := door.global_transform * leaf.pose(1. - door.open_pose())
	_entry = Vector3.ZERO
	for part in door.leaves:
		_entry += door.to_global(part.pose(1. - door.open_pose()).origin)
	_entry /= door.leaves.size()
	_entry.y = _start.y
	_away = closed.basis.z.normalized()
	_away *= signf((_start - _entry).dot(_away))
	var swing := door.to_global(leaf.pose(door.open_pose()).origin) - closed.origin
	pulling = swing.dot(_away) > .001

	_space = actor.get_world_3d().direct_space_state
	_body = PhysicsShapeQueryParameters3D.new()
	var shape := CapsuleShape3D.new()
	shape.height = Door.Leaf.BODY_HEIGHT
	shape.radius = Door.Leaf.RADIUS
	_body.shape = shape
	# Select the lane against static obstacles. Include our own door and
	# nearby walkers again when sweeping the actual retreat below.
	var exclude: Array[RID] = [actor.get_rid()]
	for part in door.leaves:
		exclude.append(part.get_rid())
	_body.collision_mask = 1
	_body.exclude = exclude
	_offset_lane = _find_lane()
	if not pulling:
		# No automatic displacement on the push side. If the centre line
		# is blocked, only steer with a deliberate forward input.
		return _offset_lane
	_body.collision_mask = 1 | (1 << 3)
	_body.exclude = [actor.get_rid()]
	var t := smoothstep(0, 1, door.progress)
	if not door.swept(_start, t, door.open_pose(), .002):
		# Already clear, but a held forward input could walk into the arc.
		stance = _start
		return true
	# Compare short diagonal steps with stepping straight back. Favour
	# staying lined up with the opening when the distances are similar.
	var best := INF
	for angle: float in [0., .32, -.32, .64, -.64, .95, -.95, 1.26, -1.26, 1.54, -1.54]:
		var axis := _away.rotated(Vector3.UP, angle)
		for i in range(1, 34):
			var distance := i * (MAX_STEP / 33.)
			var cost := distance * (1. + .34 * absf(sin(angle)))
			if cost >= best:
				break
			var point := _start + axis * distance
			if door.swept(point, t, door.open_pose(), STAND_OFF):
				continue
			# The shortest step can leave us outside an open leaf, still
			# unable to reach the doorway. Prefer a route into the gap.
			if not _clear_lane(point, door.open_pose()):
				cost += 2. * MAX_STEP
			if cost < best and _supported(_start, point):
				stance = point
				best = cost
			break
	return stance.is_finite()


# A sign or column can cover the geometric centre even when the door is
# fully open. Try a parallel line on either side, nearest first. Test the
# open leaves analytically and sweep the capsule through the fixed frame.
func _find_lane() -> bool:
	var across := _away.cross(Vector3.UP)
	for offset: float in [0., .09, -.09, .18, -.18, .27, -.27, .36, -.36]:
		var center := _entry + across * offset
		var near := center + _away * LANE_DEPTH
		_body.transform.origin = near + Vector3.UP * (Door.Leaf.BODY_HEIGHT * .5 + .025)
		_body.motion = Vector3.ZERO
		if not _space.intersect_shape(_body, 1).is_empty():
			continue
		_body.motion = -_away * (2. * LANE_DEPTH)
		if _space.cast_motion(_body)[0] == 1. and _clear_lane(near, door.open_pose(), near + _body.motion):
			_entry = center
			return offset != 0.
	return false


# Test the whole capsule path, then require firm, same-level support at
# intervals along it. A blocked step must never teleport or push the actor.
func _supported(start: Vector3, end: Vector3) -> bool:
	# Floor seams on the packed dormitory decks can leave a capsule 16 mm
	# below grade for a tick. Keep the clearance probe above that floor.
	_body.transform = Transform3D(Basis.IDENTITY, start + Vector3.UP * (Door.Leaf.BODY_HEIGHT * .5 + .025))
	_body.motion = end - start
	if _space.cast_motion(_body)[0] < 1.:
		return false
	_body.transform.origin += _body.motion
	_body.motion = Vector3.ZERO
	if not _space.intersect_shape(_body, 1).is_empty():
		return false
	var count := maxi(1, ceili(start.distance_to(end) / FLOOR_STEP))
	for i in range(1, count + 1):
		var point := start.lerp(end, float(i) / count)
		var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * .09, point - Vector3.UP * .10, 1)
		var floor := _space.intersect_ray(ray)
		if floor.is_empty() or floor.normal.y < .86 or floor.collider is Door.Leaf:
			return false
	return true


# Check the route to the threshold against the *remaining* swing. As soon
# as there is room, forward input takes over even with the leaf still moving.
func _clear_lane(at: Vector3, t: float, entry := _entry) -> bool:
	# Every point on the segment is within LANE_MARGIN of a sample.
	var count := maxi(1, ceili(at.distance_to(entry) / (2. * LANE_MARGIN)))
	for i in range(count + 1):
		if door.swept(at.lerp(entry, float(i) / count), t, door.open_pose(), LANE_MARGIN):
			return false
	return true


func motion(actor: CharacterBody3D, desired: Vector3, delta: float) -> Vector3:
	var at := actor.global_position
	var forward := -desired.dot(_away)
	var gap := (at - _entry).dot(_away)
	var moving := desired.length() > .01
	# A character crossing a seam may lose the floor flag for a single
	# physics step. Require actual support below every assisted step.
	if not door.want_open or actor.velocity.y > .1 or absf(at.y - _start.y) > .09 or gap < .1 \
			or at.distance_to(_start) > MAX_STEP + .12 or (moving and forward < desired.length() * .52):
		finished = true
		return desired
	if _crossing and not moving:
		finished = true
		return desired
	if moving and (not pulling or _crossing or _clear_lane(at, smoothstep(0., 1., door.progress))):
		_crossing = true
		var offset := (_entry - at).slide(Vector3.UP)
		if _offset_lane:
			# Align before reaching the obstruction, not at the threshold.
			offset += _away * maxf(.0, gap - .17)
		var direction := offset.normalized()
		var aligned := offset.slide(_away).length() < .005 if _offset_lane else absf(direction.dot(_away)) > .988
		if aligned:
			finished = true
			return desired
		return direction * desired.length()
	if not pulling:
		return desired
	var offset := (stance - at).slide(Vector3.UP)
	if offset.length() < .008:
		if not moving and door.progress == door.open_pose():
			finished = true
		return Vector3.ZERO
	var step := offset.limit_length(SPEED * delta)
	if not _supported(at, at + step):
		finished = true
		return desired
	return step / delta
