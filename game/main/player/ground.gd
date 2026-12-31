extends RefCounted

const Travel := preload("res://game/main/player/stride_speed.gd")
const Jump := preload("res://game/main/player/jump_motion.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const MAX_RISE := 0.34
const FLOOR_SLICE := .098
# The rounded capsule can still meet a rear dorm stair nose at normal.y = .31.
# Only allow that angle for a confirmed tread below the player.
const TREAD_SNAP_ANGLE := 1.28
const GRAVITY := 19.5
const TAKEOFF := 6.15
const BUFFER := 0.14
const GRACE := 0.09

var airborne := false
var _buffer := 0.0
var _grace := 0.0
var _air_time := 0.0
var _jump := Jump.new()
var _impact := 0.0
var _surface := Gait.Footing.new()
var _brace := Vector3.ZERO
var _ahead := Vector3.ZERO
var _barrier := KinematicCollision3D.new()
var _desk_normal := Vector3.ZERO
var _tread := PhysicsRayQueryParameters3D.new()
var _carry := Vector3.ZERO


func reset() -> void:
	_carry = Vector3.ZERO
	_brace = Vector3.ZERO
	_ahead = Vector3.ZERO
	_buffer = 0.0
	_grace = 0.0
	_air_time = 0.0
	_impact = 0.0
	_surface.reset()
	airborne = false


func jump() -> void:
	_buffer = BUFFER


func move(body: CharacterBody3D, motion: Vector3, delta: float, gait: Gait, on_foot: bool,
		powered := false) -> void:
	_desk_normal = Vector3.ZERO
	var vertical := body.velocity.y
	var initial := body.global_position
	var height := initial.y
	if body.is_on_floor() and vertical <= 0.0:
		_grace = GRACE
		vertical = 0.0
	else:
		_grace = maxf(0.0, _grace - delta)
	if on_foot and _buffer > 0.0 and _grace > 0.0:
		vertical = TAKEOFF
		_jump.start(height, motion.length(), gait.phase)
		gait.capture_departure(_brace)
		_buffer = 0.0
		_grace = 0.0
		_impact = 0.0
		airborne = true
	_buffer = maxf(0.0, _buffer - delta)
	if not powered or not airborne or vertical <= 0.0:
		_carry = Vector3.ZERO
	elif not _carry.is_zero_approx():
		motion = _over_lip(body, motion, delta)
	# Avoid pushing down into the underside of overlapping decorative floor
	# panels during a horizontal sweep. Floor snap settles on the next tread.
	var crossing_lip := _grace > 0 and _air_time < GRACE and motion.length() * delta > .105 \
			and body.test_move(body.global_transform, Vector3.DOWN * body.floor_snap_length)
	var walking := (body.is_on_floor() or crossing_lip) and vertical <= 0.0 and not motion.is_zero_approx()
	if walking:
		_sweep_floor(body, motion, delta, on_foot and not airborne)
	else:
		body.velocity = Vector3(motion.x, vertical - GRAVITY * delta, motion.z)
		body.move_and_slide()
	# A rounded obstacle can register as floor during an ascending
	# slide. A positive takeoff velocity means the flight is still live.
	if not body.is_on_floor() or (airborne and body.velocity.y > .001):
		_air_time += delta
		# A descending tread can leave the capsule unsupported for a few
		# ticks. Keep the input grace period independent of a visible fall.
		if on_foot and not airborne and _air_time > .16:
			_jump.start(height, motion.length(), gait.phase, true)
			gait.capture_departure(_brace)
			airborne = true
	else:
		if airborne:
			_impact = Jump.RECOVERY
		airborne = false
		_air_time = 0.0
	_impact = maxf(0, _impact - delta)
	_anticipate(body, gait, motion, delta)
	var travel := (body.global_position - initial).slide(Vector3.UP)
	if powered and airborne and body.velocity.y > 0 and motion.length() > Travel.POWER_START \
			and travel.length() < .45 * delta * motion.length():
		var raised := body.global_transform.translated(Vector3.UP * .54)
		if not body.test_move(raised, motion.normalized() * .52):
			_carry = motion * .30
	# A stopped foot belongs on the floor. Feeding the requested speed
	# into the tread probes here would lift the knee onto the barrier.
	var blocked := (_brace.z < -.04 or motion.length_squared() > .16) \
			and travel.length_squared() < delta * delta * .16
	var rise := body.global_position.y - height
	if airborne or _impact > 0:
		_surface.reset()
	elif blocked or not on_foot:
		# Keep the last sole heights and let the pelvis settle. A blocked
		# stride must not keep looking up the slope beyond the wall.
		var incline := _surface.incline
		_surface.track(body, Vector3.ZERO, rise, delta)
		_surface.incline = move_toward(incline, 0.0, 1.4 * delta)
	else:
		_surface.track(body, motion, rise, delta)
		# On a steep nosing the rear boot may still be two treads back.
		# Let the visual hip follow half a step behind the fast capsule.
		if rise < 0.0 and body.is_on_floor() and body.get_floor_normal().y < cos(body.floor_max_angle):
			var lag := smoothstep(.1, .3, motion.length() * delta) * minf(.08, -.5 * rise)
			_surface.offset = maxf(_surface.offset, lag)
	if airborne:
		_jump.rise = 0.0 if _jump.drop else body.global_position.y - _jump.origin_y
		_jump.elapsed += delta


# A rounded lip can zero all horizontal velocity during a rising jump.
# Let a held run recover part of the approach momentum once the entire
# capsule clears it. The next move_and_slide still sweeps that distance.
func _over_lip(body: CharacterBody3D, motion: Vector3, delta: float) -> Vector3:
	var heading := motion.normalized()
	if heading.dot(_carry.normalized()) < .90 or motion.length() >= _carry.length():
		_carry = Vector3.ZERO
		return motion
	if body.test_move(body.global_transform, heading * .32):
		return motion
	return heading * minf(_carry.length(), motion.length() + 42.0 * delta)


# At a hard stop the capsule ends its sweep before the reaching boot.
# Test above curb height, so a riser or a shallow side brush doesn't
# cut the stride. Reserve only the missing room on the visual root.
func _anticipate(body: CharacterBody3D, gait: Gait, motion: Vector3, delta: float) -> void:
	var demand := 0.0
	var side := 0.0
	if gait.speed > 4.0 or _brace.z < -.01:
		if motion.length_squared() > .01:
			_ahead = motion.normalized()
		var probe := body.global_transform.translated(Vector3.UP * .216)
		# A desk contact in this step already gives us the blocking
		# normal at the capsule. Don't sweep through the next row as well.
		var contact := not _desk_normal.is_zero_approx()
		if contact or (not _ahead.is_zero_approx() and body.test_move(probe, _ahead * 1.08, _barrier)):
			var normal := _desk_normal if contact else _barrier.get_normal()
			# A run of treads catches the rounded probe on a rising
			# normal. Let normal stair support handle it.
			var head_on := -_ahead.dot(normal) if absf(normal.y) < .35 else .0
			var proximity := 1.0 if contact else 1.0 - smoothstep(.0, 1.08, _barrier.get_travel().length())
			demand = .31 * gait.pose.size * proximity * smoothstep(.60, .90, head_on)
			# Keep some room for the hem of a long outfit
			# until the runner moves away from a hard stop.
			demand *= lerpf(.16, 1.0, smoothstep(.05, 1.35, gait.speed))
		elif not _ahead.is_zero_approx() and gait.speed > 9.0:
			var left := Vector3.UP.cross(_ahead)
			side = (_room(body, probe, -left) - _room(body, probe, left)) * smoothstep(9, 15, gait.speed)
	var pad := .0
	if demand > .01 and body.is_on_floor() and gait.speed < 1.5:
		pad = _surface.lip_pad(body, _ahead) * (1.0 - smoothstep(.1, 1.5, gait.speed))
	_brace.y = move_toward(_brace.y, pad, .14 * delta)
	_brace.z = move_toward(_brace.z, -demand, delta * (7.8 if demand > -_brace.z else 1.03))
	_brace.x = move_toward(_brace.x, side, delta * (2.4 if absf(side) > absf(_brace.x) else .68))


# Run through a narrow opening with the weight on the free side. A
# matching obstacle on the other side cancels the shift. Only the
# visual pelvis moves, so the player can always steer out of the gap.
func _room(body: CharacterBody3D, probe: Transform3D, side: Vector3) -> float:
	if not body.test_move(probe, _ahead * .88 + side * .62, _barrier):
		return 0.0
	if absf(_barrier.get_normal().y) > .35:
		return 0.0
	var gap := (_barrier.get_position() - probe.origin).dot(side)
	return clampf(.61 - gap, 0.0, .19)


# At 20 m/s a whole tick spans more than one tread. Keep each sweep at
# walking-scale resolution. move_and_slide integrates a full physics tick
# each time, so divide the velocity and restore the resolved speed once.
# Never apply additional gravity, input, stride ticks or jump grace here.
func _sweep_floor(body: CharacterBody3D, motion: Vector3, delta: float, follow_treads: bool) -> void:
	var ceiling := body.position.y + MAX_RISE
	var span := motion.length() * delta
	var portion := FLOOR_SLICE / span if span > .101 else 1.0
	var left := 1.0
	while left > .0001:
		var slice := minf(portion, left)
		left -= slice
		var step := motion
		if body.is_on_floor() and ceiling > body.position.y + .014:
			step = _step(body, motion, delta * slice, minf(ceiling - body.position.y, MAX_RISE))
		body.velocity = step * slice
		body.move_and_slide()
		if span > .101 and not body.is_on_floor():
			body.apply_floor_snap()
		if follow_treads and not body.is_on_floor() and body.velocity.y <= 0.0:
			_snap_tread(body)
		body.velocity /= slice


# Even at walking speed the capsule can touch the trailing nosing while
# its centre is over the next tread. On the gym stairs the centre ray can
# measure 30 cm while the capsule only needs to settle 12 cm. Look one
# step down for support, keeping the body's actual snap length unchanged.
func _snap_tread(body: CharacterBody3D) -> void:
	_tread.from = body.global_position
	_tread.to = _tread.from + Vector3.DOWN * MAX_RISE
	_tread.collision_mask = body.collision_mask
	_tread.exclude = [body.get_rid()]
	var floor_hit := body.get_world_3d().direct_space_state.intersect_ray(_tread)
	if floor_hit.is_empty() or floor_hit.normal.y < .98:
		return
	if floor_hit.position.y >= _tread.from.y - body.safe_margin:
		return
	var tread := floor_hit.collider as StaticBody3D
	if not tread or tread.is_in_group("no_auto_step"):
		return
	var angle := body.floor_max_angle
	body.floor_max_angle = maxf(angle, TREAD_SNAP_ANGLE)
	body.apply_floor_snap()
	body.floor_max_angle = angle


# A capsule can meet a riser on its rounded end, temporarily returning a
# steep edge normal. Sweep up, forward and down with the entire body. Probe
# several depths so a thin kerb, a short tread and a diagonal approach work.
# Only lift here. move_and_slide still owns the actual horizontal distance.
func _step(body: CharacterBody3D, motion: Vector3, delta: float, clearance: float) -> Vector3:
	var travel := motion * delta
	var start := body.global_transform
	var hit := KinematicCollision3D.new()
	if not body.test_move(start, travel, hit):
		# test_move can report *no* obstruction but still include a large
		# lateral recovery along a triangle edge. Check this separately
		# before the slide so it cannot become a false acceleration.
		if (hit.get_travel() - travel).slide(Vector3.UP).length_squared() > .0001:
			_clear_floor_seam(body, start, travel, hit)
		return motion
	# Require a deliberate jump over retaining walls such as the fountain rim.
	var collider := hit.get_collider() as Node
	if collider and collider.is_in_group("no_auto_step"):
		return motion
	var obstacle := hit.get_normal()
	var desk := collider != null and collider.is_in_group("classroom_furniture")
	if desk:
		_desk_normal = obstacle
	var normal := obstacle.slide(Vector3.UP).normalized()
	var along := motion.slide(normal) if not normal.is_zero_approx() else Vector3.ZERO
	# Prefer a clear path around an upright corner to climbing the rounded
	# edge of a chair. A true riser catches the bottom of the capsule.
	var upright := absf(obstacle.y) < 0.05
	if upright and along.length_squared() > 0.1 and not body.test_move(start, along * delta):
		return along
	# The classroom worktop and cushion both exceed MAX_RISE. Keep the
	# normal slide and corner handling, skip the repeated stair sweeps.
	if desk:
		return motion
	var rise := Vector3.UP * clearance
	if body.test_move(start, rise, hit):
		rise.y = hit.get_travel().y - 0.002
		if rise.y < 0.015:
			return motion
	# A nearly flat paving stud gives a noisy horizontal normal. Projecting
	# onto that axis can turn a straight walk into several sideways steps.
	if _try_step(body, start, travel, rise, hit) or obstacle.y > .95:
		return motion
	# A bench beside a kerb can block the diagonal sweep even when the
	# capsule can slide along it onto the raised border. Probe the component
	# crossing the kerb. move_and_slide still resolves both surfaces.
	var across := motion - along
	if along.length_squared() > 0.01 and across.length_squared() > 0.01:
		var partial := along if upright else across
		# Conserve speed on glancing contacts without turning a head-on
		# collision into a full-speed sidestep.
		if partial.length_squared() > 0.25 * motion.length_squared():
			partial = partial.normalized() * motion.length()
		if _try_step(body, start, partial * delta, rise, hit):
			return partial
	return motion


# Retry just above a shallow, flat floor contact. The full capsule must
# clear both sweeps, and the far side must be supported at the same height.
# Only lift the capsule. The ordinary slide still owns horizontal motion.
func _clear_floor_seam(body: CharacterBody3D, start: Transform3D, travel: Vector3,
		hit: KinematicCollision3D) -> void:
	var margin := body.safe_margin
	var lift := Vector3.UP * (2.0 * margin)
	if body.test_move(start, travel, hit, margin, true):
		if hit.get_normal().y < .999 or hit.get_depth() > margin or not hit.get_collider() is StaticBody3D:
			return
	else:
		# A glancing recovery on a narrow inlay can consume almost all
		# forward travel without reporting even a recovery collision.
		if hit.get_travel().dot(travel) > .25 * travel.length_squared() \
				or absf(hit.get_travel().y) > 4 * margin:
			return
		lift.y = 5 * margin
	var raised := start.translated(lift)
	if body.test_move(start, lift) or body.test_move(raised, travel, hit, margin, true):
		return
	if not body.test_move(raised.translated(travel), -lift - Vector3.UP * (6 * margin), hit):
		return
	var support := hit.get_collider() as StaticBody3D
	if support and not support.is_in_group("no_auto_step") and hit.get_normal().y > .999:
		body.global_position += lift


func _try_step(body: CharacterBody3D, start: Transform3D, travel: Vector3,
		rise: Vector3, hit: KinematicCollision3D) -> bool:
	var direction := travel.normalized()
	var raised := start.translated(rise)
	var span := travel.length()
	for reach: float in [0.23, 0.15, 0.08]:
		var ahead := direction * maxf(reach, span)
		if body.test_move(raised, ahead, hit):
			# All shorter probes start here on the same line. Even the
			# shortest would strike this obstacle before reaching its end.
			if hit.get_travel().length() + body.safe_margin < maxf(.08, span):
				return false
			continue
		if not body.test_move(raised.translated(ahead), -rise, hit):
			continue
		var height := rise.y + hit.get_travel().y
		if height < 0.002 or hit.get_normal().y < 0.55:
			continue
		# A tall lift needs a tread under the runner. A glancing hit
		# on the rounded edge of a seat must not hoist the capsule.
		if height > .234 and hit.get_normal().y < .93:
			continue
		var lift := Vector3.UP * minf(height + 0.001, rise.y)
		if not body.test_move(start.translated(lift), travel):
			body.global_position += lift
			return true
	return false


func animate(gait: Gait, delta: float, speed: float, vertical: float, yaw_rate := 0.0,
		climb_rate := 0.0, room := Vector3.ZERO) -> void:
	if not airborne and _impact <= 0.0:
		var measured := climb_rate
		# On descent a single capsule drop already feeds the pelvis spring.
		# Use the slope ahead for the walking crouch, including the flat
		# landing while the pelvis catches up. At speed keep the run blend.
		if _surface.slope < -.045 or (_surface.offset > 0.0 and climb_rate < 0.0):
			var blend := lerpf(1.0, .58, smoothstep(2.05, 6.0, speed))
			measured = lerpf(measured, _surface.slope * speed, blend)
		elif _surface.slope > .045:
			measured = lerpf(measured, _surface.slope * speed, .58)
		gait.on_foot(delta, speed, yaw_rate, measured, _surface, _brace + room)
		return
	_jump.landing = Jump.RECOVERY - _impact if not airborne else 0.0
	_jump.flight = clampf(.5 - .5 * vertical / TAKEOFF, 0.0, 1.0) if airborne else 1.0
	gait.on_foot(delta, speed, yaw_rate, 0.0, null, _brace, _jump.sample, _jump.weight())
