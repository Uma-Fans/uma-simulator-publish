## Bounded, local-only change to a buffered position. Predict the difference
## between a turn / pedal change and keeping the measured velocity. Neither
## the full forward extrapolation nor a predicted result enters a snapshot.
extends RefCounted

const Runner := preload("res://game/main/apis/race/models/RunnerSnapshot.gd")
const Phase := preload("res://game/main/apis/race/models/RacePhase.gd")
const Limits := preload("res://game/main/apis/race/RaceConstants.gd")
const Clock := preload("res://game/main/racing/playback_clock.gd")
const Line := preload("res://game/main/racing/course/course_line.gd")
const Stride := preload("res://game/main/player/stride_speed.gd")
const STEP := 1.0 / Limits.TICK_RATE
const MAX_ALONG := .15
const MAX_ACROSS := .35

class Command:
	var tick: int
	var sequence: int
	var sent_us: int

	func _init(at: int, number: int) -> void:
		tick = at
		sequence = number
		sent_us = Time.get_ticks_usec()

var held_intent := Vector3.ZERO
var offset := Vector2.ZERO
var heading := 0.0
var speed := 0.0
var visible := false
var _pending: Array[Command] = []
var _line: Line
var _power := 1.0
var _ability := .30
var _age := 0.0
var _latency := 0.0
var _advance := 0.0
var _bearing := 0.0
var _segment: Clock.Sample
var _speed_delta := 0.0
var _release := 0.0


func setup(line: Line, power: int) -> void:
	_line = line
	_ability = .0006 * sqrt(500.0 * (power + 400))
	_power = clampf(1.0 + .8 * (_ability - .30), .85, 1.15)


func reset() -> void:
	_pending.clear()
	held_intent = Vector3.ZERO
	_age = 0.0
	_latency = 0.0
	_advance = 0.0
	_bearing = 0.0
	_segment = null
	_release = 0.0
	speed = 0.0
	_clear()


func hold(intent: Vector3) -> void:
	if intent.is_zero_approx() and active():
		_release = 2.0 * STEP
	held_intent = intent


func active() -> bool:
	return not held_intent.is_zero_approx()


func submit(tick: int, sequence: int) -> void:
	# Mouse sampling is faster than the race clock. Do not predict another
	# step per packet, or reapply an acceleration for each refresh.
	if not _pending.is_empty() and _pending[-1].tick == tick:
		_pending.pop_back()
	if _pending.size() == 2:
		_pending.pop_front()
	_pending.append(Command.new(tick, sequence))


func reconcile(accepted: int, ticks: int, runner: Runner, previous: Runner) -> void:
	_age = 0.0
	while not _pending.is_empty() and _pending[0].sequence <= accepted:
		var elapsed := (Time.get_ticks_usec() - _pending[0].sent_us) * .000001
		# An ACK includes a partial simulation period plus the round trip.
		_latency = lerpf(_latency, clampf(elapsed - STEP * .5, 0, 2 * STEP), .2)
		_pending.pop_front()
	if ticks <= 0 or not previous:
		return
	_advance = (runner.metres - previous.metres) / ticks


# Forecast differences from the velocity that is actually being displayed.
# An early ACK must not subtract next tick's turn from the current arc.
func _measure(clock: Clock, id: int) -> void:
	# At a segment boundary the just-rendered displacement still belongs
	# to the previous stride. A zero-weight endpoint has not moved yet.
	if _segment == clock.current or clock.current == clock.previous or clock.weight <= 0.0:
		return
	_segment = clock.current
	var start := clock.previous.runners[id]
	var end := clock.current.runners[id]
	var anchor := _line.sample(end.metres, end.lane)
	var travel := anchor.origin - _line.sample(start.metres, start.lane).origin
	if travel.length_squared() > .000001:
		_bearing = atan2(travel.dot(anchor.basis.x) * _line.outside, travel.dot(-anchor.basis.z))


func application_station(runner: Runner) -> float:
	# Project against the start of the expected application tick. P3 has
	# no timestamp, so never project beyond two measured strides.
	return runner.metres + _advance * clampi(floori((_age + _latency) / STEP), 0, 2)


func display(delta: float, at: Vector2, pace: float, runner: Runner, latest: Dictionary[int, Runner],
		clock: Clock, tick: int, normal: float, efficiency: float, assisted: bool) -> void:
	var station := application_station(runner)
	_age += delta
	_release = maxf(0, _release - delta)
	speed = pace
	# Never spend the launch during the grid hold. Once the runner has
	# actually left, the pedal can react before the stall sides are clear.
	_measure(clock, runner.runnerId)
	var in_gate := tick <= 8 and at.x < 1.4
	var started := tick > 0 and (not in_gate or at.x > .0001)
	if not started or (in_gate and held_intent.x <= 0):
		_clear()
		return
	var room := _clearance(at, runner, latest, clock)
	# Taper before the cut-off. Even if a late packet suddenly closes the
	# gap, keep a smooth pose and cadence while clipping position to safety.
	var freshness := 1.0 - smoothstep(2.0 * STEP, 3.0 * STEP, _age)
	var trust := smoothstep(0, .5, room) * freshness
	if runner.speed <= .01 or pace <= .01 or (not active() and _release <= 0):
		trust = 0
	if trust <= 0:
		_follow(delta, pace, room, Vector4(0, 0, 0, _bearing))
		# Let the offset decay below the movement threshold before handing
		# the facing direction back to the displacement-based solver.
		if offset.length_squared() < 1e-9 and absf(_speed_delta) < .001 \
				and absf(angle_difference(heading, _bearing)) < .001:
			_clear()
		return
	var angle := _bearing
	var stick := Vector2(held_intent.x, held_intent.y)
	if in_gate:
		angle = 0.0
	elif active():
		angle = stick.angle()
		if not assisted:
			angle += _line.outside * angle_difference(_line.camera_yaw(station), _line.camera_yaw(at.x))
	var push := held_intent.z * efficiency
	var gain := 3.3 if runner.phase >= Phase.Value.LATE else 2.8
	var goal := normal * stick.length() + gain * push
	var duration := STEP * (2.0 if _pending.size() > 1 else 1.0)
	var forecast := _simulate(at, pace, angle, goal, push, duration)
	if in_gate:
		forecast.y = 0.0
	forecast.w = lerp_angle(_bearing, forecast.w, trust)
	_follow(delta, pace, room, Vector4(forecast.x * trust, forecast.y * trust, forecast.z * trust, forecast.w))


func _follow(delta: float, pace: float, room: float, forecast: Vector4) -> void:
	var blend := 1.0 - exp(-30.0 * delta)
	var drift := offset.lerp(Vector2(forecast.x, forecast.y), blend)
	# Never spend more than one display frame of motion to correct an ACK.
	var correction := delta * 6.0
	drift = offset.move_toward(drift, correction)
	offset.x = clampf(drift.x, -minf(room, MAX_ALONG), minf(room, MAX_ALONG))
	offset.y = clampf(drift.y, -minf(room, MAX_ACROSS), minf(room, MAX_ACROSS))
	_speed_delta = lerpf(_speed_delta, forecast.z, blend)
	speed = maxf(0, pace + _speed_delta)
	if not visible:
		heading = _bearing
	var target := lerp_angle(heading, forecast.w, blend)
	heading = rotate_toward(heading, target, 12.0 * delta)
	visible = true


func _clear() -> void:
	visible = false
	offset = Vector2.ZERO
	_speed_delta = 0.0
	heading = _bearing


# xyz = position and speed differences, w = final turn in the local tangent.
func _simulate(at: Vector2, pace: float, angle: float, goal: float, push: float, duration: float) -> Vector4:
	var dt := STEP / 10.0
	var base := 20.0 - (_line.length - 2000.0) / 1000.0
	var face := _bearing
	var v := pace
	var corner := 0.0
	var drift := Vector2.ZERO
	var frame := _line.stride_frame(at)
	var previous := Line.project_stride(frame, face) * pace
	for i in roundi(duration / dt):
		var next := face
		var speed_after := v
		if not active() or (absf(angle_difference(face, angle)) > 2.15 and v > 0.0):
			speed_after = maxf(0, v - Stride.braking(v) * dt)
		else:
			var rate := lerpf(16.0, 3.65, sqrt(smoothstep(8.0, 20.0, v)))
			next = rotate_toward(face, angle, rate * dt) if v > 0 else angle
			var error := absf(angle_difference(face, angle))
			var load := smoothstep(.51, 2.35, error) * smoothstep(6, 13, v)
			corner = move_toward(corner, load, 8.2 * dt)
			var fraction := minf(1, v / (.96 * base))
			var launch := (7.2 + 2.2 * _ability) * (1 - fraction * fraction)
			var cruise := maxf(4.0, launch + .48 + 1.75 * _ability)
			var drive := lerpf(cruise, Stride.pull(v) * _power, push)
			var coast := minf(Stride.coast(v), 1.0 + 4.5 * (v - goal))
			speed_after = move_toward(v, goal, dt * (drive if v < goal else coast))
			speed_after = maxf(0, speed_after - 25.0 * corner * dt)
		var stride := Line.project_stride(frame, lerp_angle(face, next, .5)) * ((v + speed_after) * .5)
		drift += (stride - previous) * dt
		v = speed_after
		face = next
	return Vector4(drift.x, drift.y, v - pace, face)


# A conservative lower bound on the Chebyshev distance to the swept
# reservations. Each coordinate of the preview may use at most this space.
# Guard both the playback arc and the route to the newest server position.
func _clearance(at: Vector2, runner: Runner, latest: Dictionary[int, Runner], clock: Clock) -> float:
	var origin := Vector2(runner.metres, runner.lane)
	var room := minf(minf(at.x, origin.x), _line.length - 4.0 - maxf(at.x, origin.x))
	room = minf(room, minf(minf(at.y, origin.y), _line.width - maxf(at.y, origin.y)) - .50)
	if room <= 0:
		return 0.0
	var hero := clock.previous.runners[runner.runnerId]
	for id: int in latest:
		var rival := latest[id]
		if id == runner.runnerId or rival.finishTime != null:
			continue
		var a := clock.previous.runners[id]
		var b := clock.current.runners[id]
		var gap := origin - Vector2(rival.metres, rival.lane)
		var start := Vector2(hero.metres - a.metres, hero.lane - a.lane)
		var seen := at - Vector2(a.metres, a.lane).lerp(Vector2(b.metres, b.lane), clock.weight)
		room = minf(room, minf(_sweep(start, seen), _sweep(seen, gap)) - .75)
		if room <= 0:
			return 0.0
	return room


static func _sweep(a: Vector2, b: Vector2) -> float:
	var x := maxf(minf(a.x, b.x), -maxf(a.x, b.x))
	var y := maxf(minf(a.y, b.y), -maxf(a.y, b.y))
	return maxf(x, y)
