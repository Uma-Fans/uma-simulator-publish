## Continuous locomotion clock and filtered physical inputs, shared by ground
## sampling, landing, and garment clearance. Distances are in metres.
extends RefCounted

const Footing := preload("res://game/main/animation/stride/footing.gd")

var recovery := 0.0
var _recent_run := 0.0
var cool_time := 3.0
var phase := 0.0
var speed := 0.0
var sampled_speed := 0.0
var drive := 0.0
var strain := 0.0
var bank := 0.0
var surface: Footing
var grade := 0.0
var _rate := 0.0
var still := 0.0
var attention := 0.0
var idle_time := 0.0
var run := 0.0
var fast := 0.0
var power := 0.0
var moving := 0.0
var stride := 0.0


func reset() -> void:
	recovery = 0.0
	_recent_run = 0.0
	cool_time = 3.0
	speed = 0.0
	phase = 0.0
	drive = 0.0
	strain = 0.0
	bank = 0.0
	grade = 0.0
	_rate = 0.0
	still = 0.0
	attention = 0.0
	idle_time = 0.0


func advance(delta: float, measured: float, weight: float, yaw_rate: float,
		climb_rate: float, easing: bool, engaged: bool, size: float) -> void:
	var previous := speed
	var response := 18.0 if measured > speed else 24.0
	if speed < 2.0 and measured < 2.5:
		response = 10.5 if measured < speed else 13.0
	# A collision can stop the grounded capsule in one tick. Let the
	# braking pose settle without cycling both legs against the wall.
	var stopped := surface != null and measured < .08 and weight == 0.0
	if stopped:
		response = maxf(response, 7.0 * speed)
	speed = move_toward(speed, measured, response * delta)
	sampled_speed = speed
	if delta > 0.0:
		var acceleration := clampf((speed - previous) / delta, -15.0, 8.5)
		if easing:
			acceleration *= .43
		drive = lerpf(drive, acceleration, 1.0 - exp(-10.0 * delta))
		# Arm and garment clearance follow the magnitude of the effort.
		# In a reversal the signed lean can cross zero in a single frame
		# while both shoulders are still working against the turn.
		var effort := lerpf(strain, absf(acceleration), 1.0 - exp(-10.0 * delta))
		var response_load := move_toward(strain, effort, 56.0 * delta)
		strain = lerpf(absf(drive), response_load, smoothstep(6.0, 10.5, speed))
		var target_bank := clampf(-yaw_rate * speed * .012, -.27, .27)
		bank = lerpf(bank, target_bank, 1.0 - exp(-12.0 * delta))
		# A riser can span a single frame. Filter physical rise over several
		# ticks instead of snapping the hips to the height of the capsule.
		var slope := clampf(climb_rate / maxf(speed, 1.5), -1.4, 1.4)
		_rate = lerpf(_rate, slope, 1.0 - exp(-13.0 * delta))
		grade = move_toward(grade, lerpf(grade, _rate, 1.0 - exp(-12 * delta)), delta * 2.3)
		if absf(grade) < .002:
			grade = 0.0
	_cooldown(delta, measured, weight)
	# Let the turn or gesture take over from an idle glance before restarting
	# its clock. Keep breathing and weight transfer on their continuous clock.
	attention = move_toward(attention, 1.0 if engaged else 0.0, (5.2 if engaged else 2.4) * delta)
	still = move_toward(still, 1.0 if measured < .08 and weight == 0.0 else 0.0, delta * (1.68 if speed < .08 else 6.0))
	idle_time = 0.0 if still == 0.0 or attention == 1.0 else idle_time + delta
	run = smoothstep(2.0, 5.5, speed)
	fast = smoothstep(5.5, 10.5, speed)
	power = smoothstep(10.5, 22.0, speed)
	moving = smoothstep(0.0, 1.6, speed)
	stride = (lerpf(1.4, 3.15, run) + 1.35 * fast) * size
	stride = maxf(stride, speed / 2.55)
	var step := speed * delta / stride
	if stopped:
		# The two support centres lie at phase 0 and 1/2.
		step = minf(step, fposmod(-phase, .5))
	phase = fposmod(phase + step, 1.0)


# Reserve a breath for a real stop after a fast run. Coasting or
# continuing to walk for several seconds dissipates the effort.
func _cooldown(delta: float, measured: float, weight: float) -> void:
	if measured > 13.0 and weight == 0:
		_recent_run = 2.2
	_recent_run = maxf(0, _recent_run - delta)
	if _recent_run > 0.0 and measured < .08 and speed < 1.8 and weight == 0:
		cool_time = 0.0
		_recent_run = 0.0
	cool_time += delta
	var breath := smoothstep(.0, .31, cool_time) * (1 - smoothstep(.65, 2.5, cool_time))
	recovery = move_toward(recovery, breath * (1.0 - weight) * (1.0 - smoothstep(.1, 2, speed)), delta * 5.6)
