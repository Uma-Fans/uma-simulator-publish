## Campus locomotion. Start each tick from the velocity left by collision.
extends RefCounted

const WALK_SPEED := 2.0
const RUN_SPEED := 6.0
const POWER_START := 10.5
const MAX_RUN_SPEED := 20.0
const ACCELERATION := 9.6
const BRAKING := 15.0
const COAST := 5.5

var _braking := false
var _coasting := false
var _corner := 0.0


func reset() -> void:
	_braking = false
	_coasting = false
	_corner = 0.0


# Retain the low-speed precision of the walk and jog. The second part of the
# pull covers a longer distance, with extra braking authority at track pace.
static func braking(speed: float) -> float:
	return BRAKING + 11.0 * smoothstep(RUN_SPEED, MAX_RUN_SPEED, speed)


static func pull(speed: float) -> float:
	return ACCELERATION - 3.1 * smoothstep(7.0, 18.0, speed)


static func coast(speed: float) -> float:
	return COAST + 1.75 * smoothstep(POWER_START, MAX_RUN_SPEED, speed)


func motion(direction: Vector3, velocity: Vector3, facing: Node3D, delta: float,
		run: bool, accelerate: bool) -> Vector3:
	var horizontal := velocity.slide(Vector3.UP)
	var speed := minf(horizontal.length(), MAX_RUN_SPEED)
	if direction.is_zero_approx():
		# Keep precise walk and jog stops around furniture. Carry momentum
		# through a fast stop, without borrowing speed from before a collision.
		_braking = (_braking or _coasting or speed > RUN_SPEED + 0.01) and speed > 0.0
		_coasting = false
		_corner = 0.0
		return horizontal.normalized() * maxf(0.0, speed - braking(speed) * delta) if _braking else Vector3.ZERO
	_braking = false
	var target := RUN_SPEED if run else WALK_SPEED
	if accelerate:
		speed = move_toward(speed, MAX_RUN_SPEED, pull(speed) * delta)
		_coasting = speed > WALK_SPEED
	elif _coasting and speed > target:
		# Ease the final metre per second into the requested cruise speed.
		var drag := minf(coast(speed), 1.0 + 4.5 * (speed - target))
		speed = move_toward(speed, target, drag * delta)
		_coasting = speed > target
	else:
		_coasting = false
		speed = target if speed < WALK_SPEED - .01 else move_toward(speed, target, BRAKING * delta)
	var turn := atan2(direction.x, direction.z)
	var angle := absf(angle_difference(facing.rotation.y, turn))
	var power := smoothstep(8.0, MAX_RUN_SPEED, speed)
	# Bleed speed on a tight cut. A reversal first shortens the turning
	# radius, while ordinary corrections on the straight retain full pace.
	var corner := smoothstep(.51, 2.35, angle) * smoothstep(RUN_SPEED, 13.0, speed)
	# Load the outside leg over the cut. Steering responds immediately
	# but the loss of speed, and thus arm clearance, builds progressively.
	_corner = move_toward(_corner, corner, 8.2 * delta)
	speed = maxf(0, speed - _corner * 25.0 * delta)
	var turn_rate := lerpf(16.0, 3.65, sqrt(power))
	facing.rotation.y = rotate_toward(facing.rotation.y, turn, delta * turn_rate)
	var steer := smoothstep(RUN_SPEED, POWER_START, speed)
	var heading := lerp_angle(turn, facing.rotation.y, steer)
	return Vector3(sin(heading), 0, cos(heading)) * speed * minf(direction.length(), 1.0)
