## Cosmetic response to a successful action. Never owns a movement or input state.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")

enum Kind { NONE, SUCCESS, ENCOURAGE }

var kind := Kind.NONE
var _time := 0.0
var _start_speed := 0.0
var _cancelled := false
var _blend := 0.0
var _arm := 0.0


func start(helping: bool, speed: float) -> void:
	if kind != Kind.NONE and _time < .60:
		return
	kind = Kind.ENCOURAGE if helping else Kind.SUCCESS
	_start_speed = speed
	_time = 0.0
	_cancelled = false


func reset() -> void:
	kind = Kind.NONE
	_blend = 0.0
	_arm = 0.0


# A sprint split, kick follow-through or prop contact only permits a nod.
# Starting to move again hands the entire pose straight back to locomotion.
func sample(p: Pose, delta: float, speed: float, occupied: bool) -> void:
	if kind == Kind.NONE:
		return
	var wave := kind == Kind.ENCOURAGE
	# At 20 m/s the next 20 m split is only one second away. Give the
	# runner time to return to focused breathing between acknowledgements.
	var moving := smoothstep(5, 13, _start_speed)
	var duration := lerpf(1.42 if wave else 1.08, .56, moving)
	_time += delta
	if (_start_speed < .35 and speed > .35) or occupied:
		_cancelled = true
	var u := _time / duration
	var gain := smoothstep(0, .23, u) * (1.0 - smoothstep(.66, 1, u)) * (1 - .34 * moving)
	if _cancelled:
		gain = 0
	_blend = move_toward(_blend, gain, delta * 7.0)
	var free := p.mix < .01 and speed < .3 and _start_speed < .35
	_arm = move_toward(_arm, _blend if free else 0.0, delta * 5.1)
	if (_cancelled or u >= 1) and maxf(_blend, _arm) < .0001:
		reset()
		return
	var nod := sin(PI * smoothstep(.05, .51, u))
	var swimming := p.motion == Pose.Motion.SWIM
	if not swimming:
		p.turns.Neck *= Quaternion(Vector3.RIGHT, (.078 * nod - .024) * _blend)
		p.turns.Head *= Quaternion(Vector3.RIGHT, (.088 * nod - .043) * _blend)
	smile(p, _blend, .19 if wave else .12)
	if _arm > 0:
		var beat := sin(TAU * (u - .22) * 3.2)
		var pump := .24 * sin(PI * smoothstep(.10, .61, u))
		raise_arm(p, _arm, .0 if wave else pump, beat if wave else 0.0, wave)


static func smile(p: Pose, amount: float, open: float) -> void:
	p.joy = maxf(p.joy, amount)
	if p.motion != Pose.Motion.SWIM:
		p.jaw = maxf(p.jaw, open * amount)
	for side in ["L", "R"]:
		p.perk_ear(side, .20 * amount, .115 * amount)


# Lift the elbow outside the cuff before driving the fist skyward.
# Build the two world-space segment directions separately to keep the
# forearm pointing up even as the upper arm comes back down on the pump.
static func raise_arm(p: Pose, weight: float, reach: float, flick := 0.0, wave := false) -> void:
	p.arm_sweep = maxf(p.arm_sweep, weight)
	var spread := .72 if wave else lerpf(.845, .77, reach)
	var upper := Quaternion(Vector3.LEFT, lerpf(1.27 if wave else .70, 2.74, reach)) * Quaternion(Vector3.BACK, spread)
	var lower := Quaternion(Vector3.LEFT, lerpf(2.44, 3.04, reach) + (.29 if wave else 0.0)) \
			* Quaternion(Vector3.BACK, (1.254 if wave else 1.335) - .245 * flick - .032 * reach)
	var shoulder := Quaternion.from_euler(Vector3(0, 0.0 if wave else .12 - .17 * reach, -.067 - .094 * reach))
	var hand := Quaternion.from_euler(Vector3(.08, -.38 if wave else -.15, .28 * flick))
	p.turns.Shoulder_R = p.turns.Shoulder_R.slerp(shoulder, weight)
	var clearance := Quaternion(Vector3.FORWARD, .159 * sin(PI * weight))
	p.turns.Arm_R = clearance * p.turns.Arm_R.slerp(upper, weight)
	p.turns.Elbow_R = p.turns.Elbow_R.slerp(upper.inverse() * lower, weight)
	p.turns.Wrist_R = p.turns.Wrist_R.slerp(hand, weight)
	var curl := lerpf(.24, .064 if wave else 1.27, weight)
	p.fingers("R", -1, curl)
	if not wave:
		p.turns.Thumb_01_R = p.turns.Thumb_01_R.slerp(Quaternion(Vector3.UP, .79), weight)
		p.turns.Thumb_02_R = p.turns.Thumb_02_R.slerp(Quaternion(Vector3.BACK, .86), weight)
