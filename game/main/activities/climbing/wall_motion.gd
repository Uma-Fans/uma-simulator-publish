extends RefCounted

const Curves := preload("res://game/main/animation/baked/motion_curves.tres")
const Pose := preload("res://game/main/animation/pose.gd")

# Motion in the wall plane, measured in metres along character left and up.
# Each diagonal pair holds a fixed point while the other takes a new grip.
var elapsed := 0.0
var gap := 0.36
var lip := INF
var pull := 0.0
var over := 0.0
var _offset := [Vector2.ZERO, Vector2.ZERO]
var _next := 0
var _swing := 1.0
var _goal := Vector2.ZERO
var _start := Vector2.ZERO
var _travel := Vector2.ZERO
var _velocity := Vector2.ZERO


func advance(motion: Vector2, delta: float, size: float) -> void:
	_velocity = _velocity.move_toward(motion / delta, 7.5 * delta)
	for i in 2:
		_offset[i] -= motion
	if _swing >= 1.0:
		if _offset[_next].length() < 0.06 * size:
			return
		_swing = 0.0
		_start = _offset[_next]
		_travel = Vector2.ZERO
		_goal = _velocity * 0.212
	_travel += motion
	_swing = minf(1.0, _swing + delta * 4.45)
	var target := _goal.lerp(_travel + _velocity * 0.115, _swing)
	_offset[_next] = _start.lerp(target, smoothstep(0.0, 1.0, _swing + .09 * sin(PI * _swing))) - _travel
	if _swing == 1.0:
		_next = 1 - _next


func sample(pose: Pose) -> void:
	var size := pose.size
	var swing := Curves.sample(Curves.CLIMB, _swing) * (1.0 - smoothstep(0.0, 0.24, pull))
	var shift := (1.0 if _next == 0 else -1.0) * swing.z
	var crouch := 1.0 - smoothstep(0.36, 1.20, lip / size)
	var recover := smoothstep(0.62, 1.0, pull)
	var lean := 0.31 + 0.70 * (crouch - recover)
	var advancing := clampf(_velocity.length() / (.80 * size), 0, 1)
	var cycle := .5 * (_next + (_swing if _swing < 1.0 else 0.0))
	var flag := shift * (1.0 - smoothstep(0, .4, pull))
	var press := sin(PI * smoothstep(.08, .87, pull))
	pose.motion = Pose.Motion.CLIMB
	pose.progress = cycle
	pose.effort = advancing * (1.0 - pull)
	pose.lateral = flag
	pose.impact = press
	pose.shift = Vector3(0.023 * shift, -0.093 - 0.13 * (crouch - recover),
			0.104 * smoothstep(0.15, 0.50, pull) * (1.0 - recover)) * size
	pose.turns.Hip = Quaternion.from_euler(Vector3(.21 * lean, .106 * flag, -.084 * flag))
	pose.turns.Waist = Quaternion.from_euler(Vector3(.41 * lean, -.09 * flag, .037 * flag))
	pose.turns.Spine = Quaternion.from_euler(Vector3(.24 * lean, -.106 * flag, .05 * flag))
	pose.turns.Chest = Quaternion.from_euler(Vector3(.14 * lean + .009 * sin(pose.clock * 2.4),
			-.067 * flag, .049 * flag))
	var check := sin(PI * smoothstep(0, .59, elapsed))
	var gaze := -.156 * check - lean - .27 * (1.0 - crouch) + .21 * press
	var look := .128 * check + .14 * flag + .14 * _velocity.x / size
	pose.attend(.61 * check + .45 * flag, .61 * (1 - press) - .72 * press, pose.mix)
	pose.turns.Neck = Quaternion.from_euler(Vector3(.58 * gaze, .66 * look, -.025 * flag))
	pose.turns.Head = Quaternion.from_euler(Vector3(.42 * gaze, .34 * look, -.018 * flag))
	for i in 2:
		var s := 1.0 if i == 0 else -1.0
		var reaching := swing.x if i == _next else 0.0
		var shoulder := "Shoulder_L" if i == 0 else "Shoulder_R"
		pose.turns[shoulder] = Quaternion.from_euler(Vector3(.03 * press, -s * (.095 + .13 * reaching),
				s * (.08 * reaching + .11 - .21 * press)))
	pose.sculpt(&"climb", cycle, 1.0 - press)
	pose.sculpt(&"mantle", pull, press)
	if elapsed < .59:
		pose.sculpt(&"grip", elapsed / .59, check)
	for i in 2:
		var side := "L" if i == 0 else "R"
		var sign_x := 1.0 if i == 0 else -1.0
		var arm: Vector2 = _offset[i]
		var leg: Vector2 = _offset[1 - i]
		var hand_lift := swing.x if _next == i else 0.0
		var knee_lift := swing.y if _next != i else 0.0
		var palm := Vector3(sign_x * 0.196 * size + arm.x, pose.rest.Arm_L.y + arm.y + .145 * size,
				gap - .0025 - hand_lift * .024 * size)
		# The palm rolls onto the cap as the shoulders pass above it.
		var shoulder := pose.rest.Arm_L.y + pose.shift.y - (1.0 - cos(lean)) * 0.27 * size
		# Load the cap until arm extension transfers weight to the leading
		# knee. Round the change of direction at the bottom of the push.
		var low := shoulder - (.182 + .048 * sin(PI * smoothstep(.09, .44, pull))) * size
		var cap := minf(palm.y, lip + .042 * size)
		palm.y = .5 * (low + cap + sqrt(pow(low - cap, 2) + .0005))
		palm.x += sign_x * (.035 + .11 * press + .089 * sin(PI * smoothstep(.16, .45, pull))) * size
		palm.z += smoothstep(.046, .31, pull) * 0.075 * size
		var load := smoothstep(.016, .25, pull)
		var outward := Vector3(.86, -.79, -.32).lerp(Vector3(1.16, .66, .57), press)
		# Keep the leading palm upright and turn the trailing hand in.
		# This also clears asymmetric wrist ornaments at the same grip depth.
		var angle := -.90 if i == 0 else -.75
		var inward := .02 if i == 0 else .13
		var pitch := lerpf(angle, .34 + .53 * press, load)
		pose.grasp(side, sign_x, palm, pitch, outward, inward * (1.0 - load), .475)
		_brace(pose, side, sign_x, hand_lift, load, pitch)
		var ankle := Vector3(sign_x * 0.13 * size + leg.x,
				pose.rest.Ankle_L.y + (.228 - .052 * crouch) * size + leg.y, gap - (0.143 + knee_lift * 0.085) * size)
		# Lift the leading foot onto the cap as the palms push off, then
		# keep it there as the capsule travels over the edge.
		var lift := smoothstep(.19 if i == 0 else .45, .40 if i == 0 else .71, pull)
		var step := smoothstep(.403 if i == 0 else .53, .581 if i == 0 else .82, pull)
		var heel := pose.rest["Ankle_" + side].y + minf(.16 * size, lip)
		ankle.y = lerpf(ankle.y, heel + (1.0 - step) * 0.06 * size, lift)
		ankle.y -= .108 * press * size * (1 - step)
		var limit := pose.rest.Thigh_L.y + pose.shift.y - (.205 + .124 * press) * size
		ankle.y = minf(ankle.y, limit)
		# Keep pressure on the trailing edge until the lead shoe is up.
		# Pass the toe over the cap before the heel rolls down.
		if i == 0:
			ankle.y -= .018 * size * sin(PI * smoothstep(.19, .4, pull))
			ankle.y += .056 * size * sin(PI * smoothstep(.367, .604, pull))
		else:
			ankle.y -= .046 * size * sin(PI * smoothstep(.145, .46, pull))
		ankle.y += .02 * size * smoothstep(.435, .60, pull)
		ankle.z = lerpf(ankle.z - 0.045 * lift * size, gap + (0.078 if i == 0 else 0.21) * size - over, step)
		var rock := (.315 + .105 * knee_lift) * (1.0 - lift)
		var shoe := Quaternion.from_euler(Vector3(rock, sign_x * .11 * (1 - lift),
				-.07 * sign_x * (1 - lift)))
		var toe := Quaternion(Vector3.LEFT, rock * (.54 + .22 * (1.0 - knee_lift)))
		var hinge := pose.rest["Toe_" + side]
		var edge := hinge - pose.rest["Ankle_" + side] + toe * Vector3(0, -hinge.y, .045 * size)
		ankle.z = lerpf(gap - (shoe * edge).z - .087 * size * knee_lift, ankle.z,
				smoothstep(.07, .25, pull) if i == 0 else smoothstep(.366, .5, pull))
		pose.leg(side, ankle, shoe, sign_x * (1.0 - 0.44 * crouch))
		pose.turns["Toe_" + side] = toe


# Roll long cuffs back before planting the heel of the hand. Rotate from
# an upright finger fan to cap support while the wrist takes the load.
func _brace(pose: Pose, side: String, sign_x: float, lift: float, load: float, pitch: float) -> void:
	var cuff := "Sp_El_Sleeve0_" + side + "_00"
	var wrist := "Wrist_" + side
	if pose.rest.has(cuff) and (pose.rest[cuff].x - pose.rest[wrist].x) * sign_x > .05:
		var tuck := sqrt(pose.mix)
		pose.gathers[cuff] = lerpf(1.0, .22, tuck)
		pose.offsets[cuff] = (pose.rest[wrist] - pose.rest[cuff]) * 1.70 * tuck
		pose.turns[cuff] = pose.turns[wrist]
	var hand := .16 * lift
	var fold := lerpf(1.75 + pitch, .26 + pitch, load)
	for i in 4:
		var digit: String = ["Index", "Middle", "Ring", "Pinky"][i]
		var knuckle := fold + .081 * i
		pose.turns[digit + "_01_" + side] = Quaternion(Vector3.BACK, sign_x * (knuckle - hand))
		pose.turns[digit + "_02_" + side] = Quaternion(Vector3.BACK, -sign_x * (.059 + hand))
		pose.turns[digit + "_03_" + side] = Quaternion(Vector3.BACK, -sign_x * (.046 + hand))
	pose.turns["Thumb_01_" + side] = Quaternion(Vector3.BACK, sign_x * .31) * Quaternion(Vector3.RIGHT, -1.03)
