@abstract
extends RefCounted

# One grounded action owns the pose until it finishes or the runner cancels it.
# Each activation has its own clock and may commit one contact during the swing.
const RunnerPose := preload("res://game/runner/pose/runner-pose.gd")

var phase := 0.0
var contact_phase: float
var contacted := false
var _duration: float
var _contact_end: float


func _init(duration: float, strike: float, window: float) -> void:
	_duration = maxf(duration, 0.001)
	contact_phase = clampf(strike, 0.0, 1.0)
	_contact_end = minf(contact_phase + window, 1.0)


func advance(delta: float) -> bool:
	phase = minf(phase + delta / _duration, 1.0)
	return phase < 1.0


func try_contact(in_reach: bool) -> bool:
	if contacted or not in_reach or phase < contact_phase or phase > _contact_end:
		return false
	contacted = true
	return true


@abstract func pose(body: CharacterBody3D, facing: Node3D, motion: RunnerPose, delta: float) -> void
