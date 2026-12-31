## Two transfers around the balls of the feet. Heading changes in physics,
## while pose evaluation may be throttled on distant classmates.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const MIN_ANGLE := .17

var running := false
var phase := 0.0
var angle := 0.0
var amount := 0.0
var _start := 0.0
var _duration := 0.0
var _yaw := 0.0


func reset() -> void:
	running = false
	amount = 0.0
	phase = 0.0
	_yaw = 0.0
	angle = 0.0


func start(facing: Node3D, heading: float) -> void:
	if running or amount > 0.0:
		return
	_start = facing.rotation.y
	angle = angle_difference(_start, heading)
	if absf(angle) < MIN_ANGLE:
		return
	phase = 0.0
	_duration = .34 + .36 * absf(angle) / PI
	running = true


func advance(facing: Node3D, delta: float, stationary: bool) -> void:
	if not stationary:
		running = false
	if not running:
		amount = move_toward(amount, .0, delta * 6.1)
		return
	phase = minf(1, phase + delta / _duration)
	_yaw = angle * smoothstep(.055, .945, phase)
	facing.rotation.y = _start + _yaw
	amount = 1.0
	if phase >= 1.0:
		reset()


# Keep the support pad stationary in world space. On a large turn the heel
# unweights and follows the body part-way, leaving the ball as the pivot.
func sample(p: Pose, speed: float, sleeve: float) -> void:
	var weight := amount * (1.0 - smoothstep(.12, 2, speed))
	if weight <= 0.0:
		return
	var old := p.turns.duplicate() if weight < 1.0 else {}
	var origin := p.shift
	var sign_x := signf(angle)
	var power := smoothstep(.0, 1.6, absf(angle))
	var sway := sin(TAU * phase) * sign_x * power
	var through := sin(PI * phase)
	var bank := through * through * power
	p.shift += Vector3(-.032 * sway, -.042 * bank, -.052 * bank) * p.size
	p.turns.Hip *= Quaternion.from_euler(Vector3(.042 * bank, .092 * sway, -.043 * sway))
	p.turns.Waist *= Quaternion(Vector3.UP, .044 * sway)
	p.turns.Chest *= Quaternion.from_euler(Vector3(.045 * bank, .072 * sway, .066 * sway))
	# Lead with the eyes, then the head. On the closing step compensate the
	# counter-swing of the torso so the gaze settles on the new heading.
	var lead := sign_x * smoothstep(0, .32, phase) * (1 - smoothstep(.34, .83, phase)) * power
	var steady := -sway * smoothstep(.33, .63, phase)
	p.turns.Neck *= Quaternion(Vector3.UP, .138 * lead + .11 * steady)
	p.turns.Head *= Quaternion(Vector3.UP, .126 * lead + .089 * steady)
	var aim := smoothstep(0, .15, phase) * (1.0 - smoothstep(.54, .83, phase))
	p.attend(sign_x * (.90 - .95 * phase), -.079, weight * power * aim)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var u := smoothstep(.056, .481, phase) if sign_x == s else smoothstep(.519, .944, phase)
		var relative := angle * u - _yaw
		var swing := sin(PI * u)
		var pad := p.rest["Toe_" + side] + Vector3.BACK * (.045 * p.size)
		pad.y = 0.0
		var turn := Quaternion(Vector3.UP, relative)
		var lift := swing * (.041 + .034 * power)
		var roll := bank * (.086 + .122 * power) + swing * .147
		var swivel := 1.0 - .72 * smoothstep(.35, 1.65, absf(angle))
		var foot := Quaternion(Vector3.UP, relative * swivel) * Quaternion(Vector3.RIGHT, roll)
		var ankle := p.toe_anchor(side, p.rest["Ankle_" + side], foot, roll)
		var target := ankle + turn * pad - pad + Vector3.UP * (lift * p.size)
		p.leg(side, target, foot, .078 * s * bank)
		p.turns["Toe_" + side] = Quaternion(Vector3.LEFT, roll)
		p.turns["Shoulder_" + side] *= Quaternion(Vector3.RIGHT, s * .043 * sway)
		p.turns["Arm_" + side] = Quaternion(Vector3.BACK, s * (.117 * bank + .073 * absf(sway) + (.082 + .192 * sleeve) * through * power)) * p.turns["Arm_" + side]
	if weight < 1:
		p.blend(old, origin, weight)
