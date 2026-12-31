## The shot, the runner's steering basis and the gate animation have separate lifetimes.
extends Camera3D

const Athlete := preload("res://game/main/racing/runners/athlete.gd")
const Gate := preload("res://game/main/racing/course/starting_gate.gd")
const Line := preload("res://game/main/racing/course/course_line.gd")
const RaceCues := preload("res://game/main/racing/race_cues.gd")

enum Phase { GRID_PRESENTATION, COUNTDOWN, FOLLOW_READY, WAITING_FOR_GRID, RACING, FINISH_REVIEW }
const BASE_FOV := 58.5
const SPEED_FOV := 3.4
const MAX_APERTURE := 4.4
const FOLLOW_DISTANCE := 4.15
const MIN_DISTANCE := 1.8
const MAX_DISTANCE := 7.5
const EYE_PIVOT := 1.20
const REPLAY_DEPTH := 4.20
const REPLAY_HEIGHT := 2.08
const REPLAY_AIM := 1.10
const REPLAY_LEAD := 2.75
const GRID_BEATS := 1.93
const PORTRAIT_TIME := .74
const MAX_BIAS := 0.20
const FOLLOW_PITCH := -0.20

var phase := Phase.GRID_PRESENTATION
var track_relative := false
var looking := false
var yaw := 0.0
var pitch := FOLLOW_PITCH
# The public distance is the rendered boom length, before rail clearance.
var distance := FOLLOW_DISTANCE
var _target_distance := FOLLOW_DISTANCE
var _zoom_rate := 0.0
var _bias := 0.0
var _ahead := 0.0
var _orbit := Vector2.ZERO
var _swing := 0.0
var _swing_rate := 0.0
var _return_start := Vector2.ZERO
var _return_time := 0.0
var _portrait := -1.0
var _start_arm := Vector3.ZERO
var _start_aim := Vector3.ZERO
var _start_fov := 0.0
var _portrait_turn := 0.0
var _review_angles := Vector2.ZERO
var _review_focus := Vector3.ZERO
var _review_time := 0.0
var _review_orbit := false
var _last_anchor := Vector3.ZERO
var _lag := Vector2.ZERO
var _rate := Vector2.ZERO
var _gate: Gate
var _line: Line


func setup(line: Line, gate: Gate) -> void:
	_gate = gate
	_line = line
	near = 0.05
	far = maxf(line.length + 200, 1800)
	fov = BASE_FOV
	current = true


func countdown(number: int, seconds: float) -> void:
	phase = Phase.FOLLOW_READY if number == 1 else Phase.COUNTDOWN
	# Both beats share a single timeline. Never seek the eye on a numeral
	# change. Allow a few frames for timer rounding before the ready beat.
	if number == 3:
		_swing = 0.0
		_swing_rate = 1.0 / (GRID_BEATS * seconds)
	elif number == 2:
		_swing_rate = maxf(_swing_rate, (1.0 - _swing) / ((GRID_BEATS - 1) * seconds))


func release(heading: float) -> void:
	phase = Phase.RACING
	yaw = heading
	_bias = 0.0
	_ahead = 0.0
	_orbit = Vector2.ZERO
	_return_time = 0.0
	_portrait = -1.0
	_review_orbit = false


func switch_direction(heading: float) -> void:
	if _review_orbit or phase == Phase.FINISH_REVIEW:
		return
	track_relative = not track_relative
	_return_time = 0.0
	_bias = 0.0
	if track_relative:
		# Realign steering immediately, ease the view back from the old heading.
		_orbit.x = angle_difference(heading, view_yaw())
		yaw = heading
		_ahead = 0.0
	else:
		# Adopt the visible bearing on exit from assist. Alt is view-only.
		yaw = wrapf(yaw + _ahead + (0.0 if looking else _orbit.x), -PI, PI)
		_ahead = 0.0
		if not looking:
			_orbit.x = 0.0


func view_yaw() -> float:
	return yaw + _ahead + _orbit.x


static func track_yaw(axes: Basis) -> float:
	return atan2(axes.z.x, axes.z.z)


func steering_angle(heading: float) -> float:
	return 0.0 if track_relative else angle_difference(heading, yaw)


func project_input(stick: Vector2, heading: float) -> Vector2:
	return Vector2(-stick.y, stick.x).rotated(-steering_angle(heading)).limit_length()


func look(turn: Vector2, finished: bool) -> void:
	if turn.is_zero_approx():
		return
	if finished:
		_take_review()
		_review_angles.x = wrapf(_review_angles.x - turn.x, -PI, PI)
		_review_angles.y = clampf(_review_angles.y - turn.y, -1.15, .36)
		return
	if looking:
		_return_time = 0.0
		_orbit.x = wrapf(_orbit.x - turn.x, -PI, PI)
		_orbit.y = clampf(_orbit.y - turn.y, -1.15 - pitch, 0.36 - pitch)
		return
	if track_relative:
		var previous := _bias
		_bias = clampf(_bias - turn.x, -MAX_BIAS, MAX_BIAS)
		yaw += _bias - previous
		pitch = clampf(pitch - turn.y, -0.75, 0.08)
	else:
		yaw = wrapf(yaw - turn.x, -PI, PI)
		pitch = clampf(pitch - turn.y, -1.15, 0.36)


func zoom(change: float, finished: bool) -> void:
	if finished:
		_take_review()
	_target_distance = clampf(_target_distance + change, MIN_DISTANCE, MAX_DISTANCE)
	if (_target_distance - distance) * _zoom_rate <= 0:
		_zoom_rate = 0.0


func _zoom(delta: float) -> void:
	if distance == _target_distance:
		return
	# Exact critically damped spring. Wheel bursts add to the target, not
	# to the partially travelled distance of the last notch.
	var gap := distance - _target_distance
	var decay := exp(-15.0 * delta)
	var change := (_zoom_rate + 15.0 * gap) * delta
	_zoom_rate = (_zoom_rate - 15.0 * change) * decay
	distance = _target_distance + (gap + change) * decay
	if absf(distance - _target_distance) < .00001 or (distance - _target_distance) * gap <= 0:
		distance = _target_distance
		_zoom_rate = 0.0


func follow(hero: Athlete, location: Vector2, axes: Basis, manual: bool, delta: float, snap: bool, finished: bool,
		cues: RaceCues = null) -> void:
	var heading := track_yaw(axes)
	if phase <= Phase.COUNTDOWN:
		yaw = heading
		_grid_shot(hero, manual, delta)
		return
	if phase == Phase.FOLLOW_READY or phase == Phase.WAITING_FOR_GRID:
		yaw = heading
		_ahead = 0.0
	if finished:
		phase = Phase.FINISH_REVIEW
		looking = false
	_zoom(delta)
	if _review_orbit:
		_review(hero.position, axes, location.y, delta)
		return
	if _portrait >= 0:
		_finish_view(hero, axes, location.y, delta)
		return
	var anchor := _stabilize(hero.position, axes, delta, snap)
	if manual:
		_steer_view(location, heading, hero.motion.speed, delta)
		var angle := clampf(pitch + _orbit.y, -1.15, 0.36)
		var arm := Basis.from_euler(Vector3(angle, view_yaw(), 0)).z * distance
		var pivot := anchor + Vector3.UP * EYE_PIVOT
		position = _clearance(pivot + arm, hero.position, axes, location.y)
		var lead := lerpf(2.0, 3.35, smoothstep(0.0, 23.0, hero.motion.speed))
		# Build the optical axis locally so large course coordinates cannot
		# quantize a small mouse movement. A raised boom keeps its bearing.
		arm.y = position.y - pivot.y
		basis = Basis.looking_at(-arm - Basis(Vector3.UP, view_yaw()).z * lead)
		var aperture := _aperture(hero.motion.speed, cues.normal if cues else 20.0, cues)
		fov = lerpf(fov, BASE_FOV + aperture, 1.0 - exp(-5.4 * delta))
	else:
		# Filter heading and lateral movement, never the runner's forwards
		# motion. Smoothing world position used to stretch the arm at speed.
		var bend := _preview_bend(location.x, heading, hero.motion.speed)
		yaw = heading if snap else lerp_angle(yaw, heading + bend, 1.0 - exp(-7.5 * delta))
		var back := Basis(Vector3.UP, yaw).z
		position = anchor + back * REPLAY_DEPTH + Vector3.UP * REPLAY_HEIGHT
		basis = Basis.looking_at(Vector3.UP * (REPLAY_AIM - REPLAY_HEIGHT) - back * (REPLAY_DEPTH + REPLAY_LEAD))
		var lens := BASE_FOV + 3.5 * smoothstep(0, 24, hero.motion.speed)
		fov = lerpf(fov, lens, 1.0 - exp(-4.0 * delta))
	if finished and hero.motion.acting and hero.motion.acting.place > 0 and hero.motion.remaining() <= 1.08:
		# Capture the actual shot, including zoom, Alt, lag and the current
		# lens. The actor continues to move beyond the official finish point.
		_portrait = 0.0
		_start_arm = position - hero.position
		_start_aim = _focus(_start_arm)
		_start_fov = fov
		# Freeze the arc at entry so the shortest turn cannot flip at ±PI.
		# Frame the face slightly off-centre on the side away from the rail.
		var inward := _line.outside if location.y < _line.width * .5 else -_line.outside
		var forward := hero.basis.z - hero.basis.x * (.075 * inward)
		_portrait_turn = angle_difference(atan2(_start_arm.x, _start_arm.z), atan2(forward.x, forward.z))


func _clearance(eye: Vector3, origin: Vector3, axes: Basis, lane: float) -> Vector3:
	var across := (eye - origin).dot(axes.x) * _line.outside
	var room := _line.width - lane if across > 0 else lane
	var clear := smoothstep(.18, .43, room - absf(across))
	eye.y = maxf(eye.y, origin.y + lerpf(1.48, .36, clear))
	return eye


func _stabilize(anchor: Vector3, axes: Basis, delta: float, snap: bool) -> Vector3:
	# Feed the displayed longitudinal displacement straight through (including
	# reversing and runout). Solve the two independent critical springs exactly.
	var travel := anchor - _last_anchor
	_last_anchor = anchor
	if snap or travel.length_squared() > 16.0:
		_lag = Vector2.ZERO
		_rate = Vector2.ZERO
		return anchor
	_lag -= Vector2(travel.dot(axes.x), travel.y)
	var frequency := Vector2(19.0, 12.0)
	var decay := Vector2(exp(-frequency.x * delta), exp(-frequency.y * delta))
	var change := (_rate + frequency * _lag) * delta
	_lag = (_lag + change) * decay
	_rate = (_rate - frequency * change) * decay
	return anchor + axes.x * _lag.x + Vector3.UP * _lag.y


func _aperture(speed: float, normal: float, cues: RaceCues = null) -> float:
	return clampf(SPEED_FOV * smoothstep(.80 * normal, normal + 3.0, speed) + _boost(cues), 0, MAX_APERTURE)


func _boost(cues: RaceCues) -> float:
	if not cues:
		return 0.0
	var drive := .42 if cues.spurt else .2 if cues.pushing else 0.0
	return minf(1.0, drive + .55 * cues.pulse + .12 * cues.draft) - (.8 if cues.blocked else 0.0)


func _preview_bend(metres: float, heading: float, speed: float) -> float:
	var ahead := _line.camera_yaw(metres + clampf(speed * .55, 0, 12))
	return clampf(angle_difference(heading, ahead) * .5, -.12, .12)


func _steer_view(location: Vector2, heading: float, speed: float, delta: float) -> void:
	if looking:
		_return_time = 0.0
	elif _orbit != Vector2.ZERO:
		if _return_time == 0:
			_return_start = _orbit
		_return_time += delta
		# Ease in as well as out. Longer turns need more time to avoid a
		# high peak rate after looking all the way behind the runner.
		var duration := maxf(.57, _return_start.length() * .25)
		_orbit = _return_start * (1.0 - smoothstep(0, duration, _return_time))
	var lead := 0.0
	if track_relative:
		_bias *= exp(-5.5 * delta)
		if absf(_bias) < 0.001:
			_bias = 0.0
		yaw = heading + _bias
		lead = _preview_bend(location.x, heading, speed)
	_ahead = lerpf(_ahead, lead, 1.0 - exp(-6.5 * delta))


# Integrate a trapezoidal speed profile. Both ends are stationary, with
# the middle 60% at a constant rate instead of a whip past the subject.
static func _arc_time(u: float) -> float:
	const RAMP := .20
	var x := minf(u, 1.0 - u)
	var area := .5 * x * x / RAMP if x < RAMP else x - .5 * RAMP
	var progress := area / (1.0 - RAMP)
	return progress if u < .5 else 1.0 - progress


func _grid_shot(hero: Athlete, manual: bool, delta: float) -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var aspect := viewport_size.x / maxf(1, viewport_size.y)
	var depth := maxf(7.1, .96 + _line.width * .54 / (aspect * tan(deg_to_rad(BASE_FOV * .5))))
	_swing = minf(1.0, _swing + delta * _swing_rate)
	var t := _arc_time(_swing)
	# Circle over the open side of the grid. Radius stays nonzero over
	# the truss, including the outermost stalls and narrow viewports.
	var side := -1.0 if _gate.to_local(hero.global_position).x > 0 else 1.0
	var radius := lerpf(depth, cos(pitch) * distance if manual else REPLAY_DEPTH, t)
	# Spend more time covering each degree of the wide opening shot.
	var angle := (PI + side * atan2(.55, depth)) * (1.0 - t) * (1.0 + .38 * t)
	var high := EYE_PIVOT - sin(pitch) * distance if manual else REPLAY_HEIGHT
	var height := lerpf(1.48, high, t) + 3.45 * sin(PI * t)
	var arm := Vector3(side * sin(angle) * radius, height, cos(angle) * radius)
	var target := lerpf(1.65, EYE_PIVOT if manual else REPLAY_AIM, t)
	var lead := (2.0 if manual else REPLAY_LEAD) * smoothstep(.58, 1, t)
	position = _gate.position.lerp(hero.position, t) + _gate.basis * arm
	basis = _gate.basis * Basis.looking_at(Vector3(0, target, -lead) - arm)


# Point on the optical axis nearest the runner's shoulders, in runner-relative
# world coordinates. Reusing it preserves framing on either handoff.
func _focus(arm: Vector3) -> Vector3:
	var reach := (arm - Vector3.UP * EYE_PIVOT).dot(basis.z)
	return arm - basis.z * clampf(reach, MIN_DISTANCE, MAX_DISTANCE)


func _finish_view(hero: Athlete, axes: Basis, lane: float, delta: float) -> void:
	_portrait = minf(PORTRAIT_TIME, _portrait + delta)
	var u := _portrait / PORTRAIT_TIME
	var t := _arc_time(u)
	var size := hero.gait.pose.size if hero.gait else 1.0
	var step := 1.0 - smoothstep(0, 1.08, hero.motion.remaining())
	var aim := Vector3.UP * size * lerpf(1.07, 1.34, step)
	var back := Vector3(_start_arm.x, 0, _start_arm.z).normalized()
	var arm := aim + (Vector3.UP * .13 + back * lerpf(3.72, 2.53, step)) * size
	var turn := Basis(Vector3.UP, _portrait_turn * t)
	var target := (turn * _start_aim).lerp(aim, t)
	var sweep := turn * _start_arm.lerp(arm, t)
	sweep.y += .55 * sin(PI * t)
	position = _clearance(hero.position + sweep, hero.position, axes, lane)
	basis = Basis.looking_at(target - (position - hero.position))
	fov = lerpf(_start_fov, 42.0, smoothstep(0, 1, u))
	_last_anchor = hero.position


func _take_review() -> void:
	if _review_orbit:
		return
	_review_orbit = true
	_review_time = 0.0
	var arm := position - _last_anchor
	_review_focus = _focus(arm)
	_review_angles = Vector2(track_yaw(basis), asin(clampf(-basis.z.y, -1, 1)))
	distance = clampf(arm.distance_to(_review_focus), MIN_DISTANCE, MAX_DISTANCE)
	_target_distance = distance
	_zoom_rate = 0.0
	_start_fov = fov


func _review(origin: Vector3, axes: Basis, lane: float, delta: float) -> void:
	_review_time += delta
	var orbit := Basis.from_euler(Vector3(_review_angles.y, _review_angles.x, 0))
	var aim := origin + _review_focus
	position = _clearance(aim + orbit.z * distance, origin, axes, lane)
	basis = Basis.looking_at(aim - position)
	fov = lerpf(_start_fov, BASE_FOV, smoothstep(0, .55, _review_time))
