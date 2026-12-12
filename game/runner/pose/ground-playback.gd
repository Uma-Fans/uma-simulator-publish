extends RefCounted

# Select one clip clock from controller state. One-shots follow physics or
# stance progress. Looping strides share the current support phase.
const Locomotion := preload("res://game/runner/runner-control.gd")
const RunnerClip := preload("res://game/runner/pose/runner-clip.gd")

var clock := 0.0
var _turn_action := &""
var _turn_time := 1.0
var _was_prone := false
var _last_stance := 0.0


func sample(clips: RunnerClip, gait: StringName, gait_phase: float, speed: float,
		sprint_mix: float, stance: float, control: Locomotion, grounded: bool,
		landing_age: float, heading_error: float, delta: float) -> void:
	clock += delta
	var name := gait if speed > 0.16 else &"idle"
	var phase := gait_phase if name == gait else clock / clips.period(name, 2.0)
	var loop := true
	_turn_time += delta
	if grounded and stance < 0.08 and absf(heading_error) > 1.18 and speed > 0.75 and _turn_time > 0.55:
		_turn_action = &"turn-left" if heading_error > 0.0 else &"turn-right"
		_turn_time = 0.0
	if not grounded or control.flight == Locomotion.Flight.LOAD:
		match control.flight:
			Locomotion.Flight.LOAD:
				name = &"jump"
				phase = clips.jump_takeoff_phase() * (1.0 - control.load_left / Locomotion.LOAD_TIME)
			Locomotion.Flight.JUMP:
				name = &"jump"
				phase = lerpf(clips.jump_takeoff_phase(), 1.0, clampf(control.flight_age / 0.96, 0.0, 1.0))
			Locomotion.Flight.DOUBLE_JUMP:
				name = &"double-jump"
				phase = lerpf(0.19, 1.0, clampf(control.flight_age / 0.52, 0.0, 1.0))
			_:
				name = &"land"
				phase = 0.0
		loop = false
	elif landing_age < 0.27 and stance < 0.05:
		name = &"land"
		phase = landing_age / 0.27
		loop = false
	elif stance > 1.02:
		name = &"prone"
		phase = clampf((stance - 1.0) * 1.08, 0.0, 0.98)
		if _was_prone and clips.uses_roster_motions() and clips.has(&"rise") and (
				stance < _last_stance or (is_equal_approx(stance, _last_stance) and clips.action == &"rise")):
			name = &"rise"
			phase = clampf(2.0 - stance, 0.0, 1.0)
		loop = false
		_was_prone = true
	elif stance > 0.02:
		name = &"squat"
		# Frame 30 matches the capsule's crouch. Frame 47 is already
		# a heels-down deep squat, twice the gameplay displacement.
		phase = smoothstep(0.0, 1.0, stance) * (30.0 / RunnerClip.SOURCE_FPS) / clips.period(name, 1.85)
		loop = false
	elif _turn_time < 0.31 and clips.has(_turn_action):
		name = _turn_action
		phase = _turn_time / 0.31
		loop = false
	if stance <= 0.001:
		_was_prone = false
	_last_stance = stance
	clips.sample(name, phase, loop, delta, sprint_mix if name == &"run" else 0.0)
