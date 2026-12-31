## Local walking surface for the two IK goals. Move the visual pelvis through
## changes of level independently of the capsule's instantaneous stair sweep.
extends RefCounted

# Match Ground.MAX_RISE without coupling pose sampling to the controller.
const MAX_RISE := .34

var weight := 0.0
var offset := 0.0
var _lift_rate := 0.0
var slope := 0.0
var incline := 0.0
var _normal := Vector3.UP
var _body: CharacterBody3D
var _forward := Vector3.BACK
var _ray := PhysicsRayQueryParameters3D.new()
var _heights := {}
var _dt := 0.0
var _active := 0.0
var _carry := 0.0


func reset() -> void:
	weight = 0.0
	incline = 0.0
	offset = 0.0
	_lift_rate = 0.0
	slope = 0.0
	_active = 0.0
	_carry = 0.0
	_heights.clear()


func track(body: CharacterBody3D, velocity: Vector3, rise: float, delta: float) -> void:
	_dt = delta
	_body = body
	slope = 0.0
	_active = maxf(0, _active - delta)
	# A capsule step changes the separation from the floor instantly.
	# Carry the pelvis velocity across the edge with critical damping.
	var gap := offset - rise
	var rate := 27.0 if gap > 0 else 17.0
	var tangent := _lift_rate + rate * gap
	var damping := exp(-rate * delta)
	offset = clampf((gap + delta * tangent) * damping, -.28, .28)
	_lift_rate = (_lift_rate - rate * delta * tangent) * damping
	# Let the visual pelvis reach the landing before the last tread
	# probes retire. An exponential alone leaves both soles below it.
	offset = move_toward(offset, 0.0, .012 * delta)
	# At a run the capsule can clear a riser every tick. Retire the
	# walking lag over distance so the torso stays above the support.
	var fast := smoothstep(2.05, 6.0, velocity.length())
	var retain := exp(-98.0 * fast * delta)
	offset *= retain
	_lift_rate *= retain
	if offset == 0.0:
		_lift_rate = 0.0
	_carry = maxf(0, _carry - maxf(0, rise) - delta * 2.5)
	var grade := 0.0
	if velocity.length_squared() > .16 or incline > 0.0:
		if velocity.length_squared() > .16:
			_forward = velocity.normalized()
		_ray.collision_mask = body.collision_mask
		_ray.exclude = [body.get_rid()]
		# See a nosing early enough for the leading leg to clear it.
		var span := .69
		var y := _level(body.global_position + span * _forward)
		slope = (y - body.global_position.y) / span
		grade = minf(.42, _normal.slide(Vector3.UP).length())
		if absf(slope) > .052 or absf(rise) > .04 or grade > .02:
			_active = .44
	incline = move_toward(incline, grade, 1.4 * delta)
	weight = move_toward(weight, smoothstep(0, .22, _active), delta * 8.0)
	if _active <= 0:
		_heights.clear()


# The rounded capsule can rest just below the top of a thin raised
# plate. Probe only at sole height so an overhanging board or a desk
# cannot become the support surface of the stopped foot.
func lip_pad(body: CharacterBody3D, forward: Vector3) -> float:
	var point := body.global_position + forward * .108
	_ray.collision_mask = body.collision_mask
	_ray.exclude = [body.get_rid()]
	_ray.from = point + Vector3.UP * .045
	_ray.to = point - Vector3.UP * .018
	var hit := body.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or hit.normal.y < .98:
		return 0.0
	var rise: float = hit.position.y - point.y
	return clampf(rise + .003, 0, .013) if rise > .0005 else 0.0


# The sole's local support plane at the ankle. On a stair the higher
# tread wins. Fit an inclined plane only where both pads agree on it.
func support(side: String, point: Vector3, size: float, swing: float) -> Plane:
	if _active <= 0:
		return Plane(Vector3.UP, 0)
	var floor_y := _body.global_position.y + offset
	var origin := _body.global_position + _forward * point.z + Vector3.UP.cross(_forward) * point.x
	var front := size * (.184 + .094 * swing)
	var back := size * .074
	var toe := _level(origin + _forward * front)
	var slope_normal := _normal
	var heel := _level(origin - _forward * back)
	var support_y := maxf(toe, heel)
	var normal := Vector3.UP
	var tilt := slope_normal.slide(Vector3.UP).length()
	if tilt > .01 and slope_normal.dot(_normal) > .9995:
		var grade := -slope_normal.dot(_forward) / slope_normal.y
		var miss := absf(toe - heel - (front + back) * grade)
		var blend := weight * smoothstep(.01, .055, tilt) * (1.0 - smoothstep(.004, .026, miss))
		var local := Vector3(slope_normal.dot(Vector3.UP.cross(_forward)), slope_normal.y, slope_normal.dot(_forward))
		normal = Vector3.UP.slerp(local, blend)
		support_y = lerpf(support_y, heel + back * grade, blend)
	var at := float(_heights.get(side, floor_y))
	at = move_toward(at, support_y, _dt * (2.58 if support_y >= at else 2.1))
	_heights[side] = at
	return Plane(normal, normal.y * clampf(at - floor_y, -.235 * size, .31 * size))


# A running swing can span several treads between footfalls. Share
# the last few centimetres of sole clearance between both legs by
# shifting the pelvis, preserving knee angle through toe-off.
func clear_pad(point: Vector3) -> void:
	if _active <= 0 or point.y > .37:
		return
	var origin := _body.global_position + _forward * point.z + Vector3.UP.cross(_forward) * point.x
	var surface := _level(origin)
	# On the way off a kerb the toe box projects below the pivot
	# while the heel rolls up. Reserve its depth until the boot clears.
	var rim := surface - origin.y
	var pad := .013 if offset > .004 and rim > .031 and rim < .14 else .003
	_carry = maxf(_carry, minf(.28, rim - point.y - offset + pad))


func clear_edge(point: Vector3) -> void:
	if _active <= 0 or point.y > .33:
		return
	var origin := _body.global_position + _forward * point.z + Vector3.UP.cross(_forward) * point.x
	var rise := _level(origin) - origin.y
	if rise > .031 and rise < .14:
		_carry = maxf(_carry, minf(.14, rise - point.y - offset + .028))
	elif absf(rise) < .004 and offset < -.0005:
		# The capsule can already be on top while the visual hip is
		# catching up. Leave space for the thick toe cap on that tick.
		_carry = maxf(_carry, rise - point.y - offset + .018)


func height(run: float) -> float:
	return offset + _carry * run


func _level(point: Vector3) -> float:
	var floor_y := _body.global_position.y
	var level := _probe_level(point)
	# A long reach may span two or three treads. A high window rail or
	# tabletop has no intermediate step, even if its top is horizontal.
	if level - floor_y > MAX_RISE:
		var normal := _normal
		var middle := _probe_level(_body.global_position.lerp(point, .5))
		if middle - floor_y > MAX_RISE or level - middle > MAX_RISE:
			return _probe_level(point, MAX_RISE)
		_normal = normal
	return level


func _probe_level(point: Vector3, above := .53) -> float:
	_ray.from = point + above * Vector3.UP
	_ray.to = point - .55 * Vector3.UP
	var hit := _body.get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or hit.normal.y < .65:
		_normal = Vector3.UP
		return point.y
	_normal = hit.normal
	return hit.position.y
