## Road speed in m/s, or equivalent flywheel travel on the trainer.
extends RefCounted

enum Pace { EASY, CRUISE, SPRINT }

const CRUISE := 8.0
const SPRINT := 14.5
const EASY := 2.4
const TRAINER_EASY := 2.6
const TRAINER_CRUISE := 6.0
const TRAINER_SPRINT := 10.4
const PULL := 4.5
const COAST := 3.0

var _yaw_rate := 0.0
var _corner := 0.0


static func controls() -> Pace:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE):
		return Pace.EASY
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_key_pressed(KEY_SHIFT):
		return Pace.SPRINT
	return Pace.CRUISE


func reset() -> void:
	_yaw_rate = 0.0
	_corner = 0.0


# Slew the bars into and out of a bend. Keep the sign of the turn if
# the requested direction is directly behind the rider.
func steer(facing: Node3D, direction: Vector3, speed: float, delta: float) -> void:
	var angle := 0.0
	if not direction.is_zero_approx():
		angle = angle_difference(facing.rotation.y, atan2(direction.x, direction.z))
		if absf(angle) > PI - .02 and _yaw_rate != 0:
			angle = absf(angle) * signf(_yaw_rate)
	var fast := smoothstep(6.5, SPRINT, speed)
	var limit := lerpf(3.5, .98, fast)
	var demand := clampf(angle * 8.0, -limit, limit)
	_yaw_rate = move_toward(_yaw_rate, demand, lerpf(29.0, 9.0, fast) * delta)
	facing.rotation.y += _yaw_rate * delta
	var load := smoothstep(.32, 1.65, absf(angle))
	_corner = move_toward(_corner, load, 5.0 * delta)


func advance(speed: float, delta: float, pace: Pace, driving: bool, fixed: bool,
		parking: bool) -> float:
	var brake := 9.0 + 2.5 * smoothstep(CRUISE, SPRINT, speed)
	if parking or not driving:
		return move_toward(speed, 0.0, delta * (brake if parking or pace == Pace.EASY else 4.0))
	var target := TRAINER_CRUISE if fixed else CRUISE
	if pace == Pace.SPRINT:
		target = TRAINER_SPRINT if fixed else SPRINT
	elif pace == Pace.EASY:
		target = TRAINER_EASY if fixed else EASY
	if not fixed:
		target = lerpf(target, minf(3.2, target), _corner) * (1.0 - smoothstep(.85, 1.0, _corner))
	var rate := PULL
	if speed > target:
		rate = lerpf(COAST, 8.0, _corner)
		if pace == Pace.EASY:
			rate = brake
	elif pace == Pace.SPRINT:
		rate = 6.0 - 2.0 * smoothstep(CRUISE, SPRINT, speed)
	elif pace == Pace.EASY:
		rate = 2.2
	# Round off the last part of the pull or coast without an endless tail.
	var approach := .75 + 3.0 * absf(target - speed)
	return move_toward(speed, target, delta * minf(rate, approach))


# A taller gear above cruise keeps short riders below a frantic cadence.
static func development(speed: float, fixed: bool) -> float:
	if fixed:
		return 5.2
	return 5.2 + .32 * maxf(0.0, speed - CRUISE)
