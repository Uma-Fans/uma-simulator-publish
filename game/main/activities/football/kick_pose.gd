extends RefCounted

const Curves := preload("res://game/main/animation/baked/motion_curves.tres")
const Football := preload("res://game/main/activities/football/football.gd")
const MotionLayer := preload("res://game/main/animation/actions/motion_layer.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const CHANNELS := ["Waist", "Spine", "Chest", "Neck", "Shoulder_L", "Shoulder_R",
		"Arm_L", "Arm_R", "Elbow_L", "Elbow_R", "Wrist_L", "Wrist_R"]
const FIRST := 8
const HIT := 24
const LAST := 34
const FPS := 30.0
const CONTACT := (HIT - FIRST) / FPS
const TAKE := (LAST - FIRST) / FPS
# Eight extra physics samples for the recovery step after the leg swings.
const DURATION := TAKE + 8.0 / 60.0

var layer := MotionLayer.new("kick", CHANNELS, FIRST, LAST, FPS)


static func ball_position(pose: Pose) -> Vector3:
	var ankle := pose.rest.Ankle_R
	return Vector3(ankle.x, Football.RADIUS, 0.36 * pose.size + Football.RADIUS)


const INSTEP := Vector3(0, -.05, .154)
const POINT := .24


static func blend(seconds: float) -> float:
	return smoothstep(0.0, .22, seconds) * (1.0 - smoothstep(.80, DURATION, seconds))


func sample(pose: Pose, seconds: float) -> void:
	var load_leg := smoothstep(.035, .343, seconds)
	var swing := smoothstep(.325, .573, seconds)
	var strike := smoothstep(.375, .646, seconds)
	var follow := smoothstep(CONTACT, .664, seconds)
	var settle := smoothstep(.642, .865, seconds)
	var step_in := sin(PI * smoothstep(0, .217, seconds))
	var transfer := smoothstep(.63, .84, seconds) * (1.0 - smoothstep(.847, DURATION, seconds))
	var settle_knee := sin(PI * smoothstep(.765, .982, seconds))
	var see := smoothstep(CONTACT, .76, seconds)
	var power := load_leg * (1.0 - settle)
	var sweep := (swing * 2.0 - 1.0) * power
	var coil := (.27 * (1.0 - swing) - .40 * swing) * power
	var whip := sin(PI * smoothstep(.36, .72, seconds))
	var release := sin(PI * smoothstep(.53, .91, seconds))
	var balance := Curves.sample(Curves.KICK, minf(1.0, seconds / TAKE))
	pose.motion = Pose.Motion.KICK
	pose.progress = minf(1.0, seconds / TAKE)
	pose.effort = power
	pose.impact = sin(PI * strike)
	pose.shift = Vector3(.076 * power, -.014 - .078 * power, .046 * power) * pose.size
	pose.shift += Vector3(-.029 * step_in - .047 * transfer, -.041 * settle_knee, .059 * transfer) * pose.size
	pose.turns.Hip = Quaternion.from_euler(Vector3(.051 * power, -coil + .065 * step_in, -.077 * power + .04 * transfer))
	pose.turns.Waist = Quaternion.from_euler(Vector3(.09 + .05 * follow, .58 * coil, .149 * power))
	pose.turns.Spine = Quaternion.from_euler(Vector3(.057 * power, .54 * coil, .086 * power))
	pose.turns.Chest = Quaternion.from_euler(Vector3(.045 * sweep, .75 * coil, -.05 * sweep))
	pose.turns.Neck = Quaternion.from_euler(Vector3(.18 - .29 * follow, -.46 * coil + balance.x, -.07 * power))
	pose.turns.Head = Quaternion.from_euler(Vector3(.13 - .16 * follow, -.29 * coil, -.025 * power))
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var arc := (-.53 * s * sweep) - .064
		var spread := 1.063 - 1.43 * pose.sleeve_room - (.58 if s > 0 else .59) * power - .142 * settle_knee
		var shoulder := Vector3(.045 * sweep, s * .11 * arc, s * .15 * power + balance.z)
		pose.turns["Shoulder_" + side] = Quaternion.from_euler(shoulder)
		pose.turns["Arm_" + side] = Quaternion(Vector3.RIGHT, arc) * Quaternion(Vector3.BACK, -s * spread)
		pose.turns["Elbow_" + side] = Quaternion(Vector3.UP, -s * (.38 + .34 * power))
		pose.turns["Wrist_" + side] = Quaternion(Vector3.RIGHT, s * balance.y)
		var stretch := smoothstep(.28, .96, power) * (.82 + s * .14)
		for i in 4:
			var finger: String = ["Index", "Middle", "Ring", "Pinky"][i]
			var spread_finger := (.11 - .065 * i) * stretch
			var flex := .20 + .055 * i - (.107 + .024 * i) * stretch + .048 * release
			pose.turns[finger + "_01_" + side] = Quaternion(Vector3.UP, s * spread_finger) * Quaternion(Vector3.BACK, -s * flex)
			pose.turns[finger + "_02_" + side] = Quaternion(Vector3.BACK, -s * flex * 1.22)
			pose.turns[finger + "_03_" + side] = Quaternion(Vector3.BACK, -s * flex * .63)
		pose.turns["Thumb_01_" + side] = Quaternion(Vector3.UP, s * .20 * stretch)
	for bone in layer.tracks:
		var influence := .37 if "_" in bone else .23
		pose.turns[bone] = pose.turns[bone].slerp(layer.rotation(bone, seconds), influence)
	pose.attend(-.27 * (1 - see), -.82 + .96 * see, pose.mix)
	pose.blink_guard = .95 * power * (1. - see) * pose.mix
	pose.perk = .39 * step_in - .24 * whip + .54 * release
	var watch := (1.0 - see) * (.16 + .066 * step_in) - .052 * see
	pose.turns.Neck *= Quaternion.from_euler(Vector3(.48 * watch, -.083 * (1 - see), .032 * transfer))
	pose.turns.Head *= Quaternion.from_euler(Vector3(.52 * watch, -.056 * (1 - see), .021 * transfer))
	pose.turns.Chest *= Quaternion(Vector3.RIGHT, .075 * step_in + .091 * settle_knee)
	pose.sculpt(&"kick", pose.progress)
	pose.sculpt(&"recover", seconds / DURATION)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		pose.turns["Shoulder_" + side] *= Quaternion.from_euler(Vector3(-s * .11 * whip, .126 * sweep, s * .115 * power))
		pose.turns["Elbow_" + side] *= Quaternion(Vector3.UP, .16 * s * power + .085 * whip)
		var wrist: String = "Wrist_" + side
		pose.turns[wrist] = pose.turns[wrist].slerp(Quaternion.from_euler(Vector3(.07 * release, s * .058 * whip, s * .06 * sweep)), .58 * power)

	# Lock the plant leg. Drive the thigh first, then unfold the shin at
	# the instep. Solve the arc through the ball at the exact event time.
	var pad := pose.rest.Ankle_L + Vector3(.016, .048, .038) * step_in * pose.size
	pose.leg("L", pad, Quaternion(Vector3.RIGHT, .076 * step_in), .09)
	pose.turns.Toe_L = Quaternion(Vector3.LEFT, .085 * power)
	var ankle := pose.rest.Ankle_R
	var back := ankle + Vector3(-.045, .292, -.319) * pose.size
	var front := ankle + Vector3(.029, .251, .51) * pose.size
	var impact := ball_position(pose) - Vector3.BACK * Football.RADIUS
	impact -= Quaternion(Vector3.RIGHT, POINT) * INSTEP * pose.size
	var u := smoothstep(.375, .646, CONTACT)
	var control := (impact - back * (1-u)**2 - front * u*u) / (2*u*(1-u))
	var target := ankle.lerp(back, load_leg)
	if seconds >= .375:
		target = back.lerp(control, strike).lerp(control.lerp(front, strike), strike)
		target.y = lerpf(back.y, impact.y, smoothstep(.394, CONTACT, seconds))
		target.y = lerpf(target.y, front.y, follow)
	var point := .94 * load_leg + (POINT - .94) * smoothstep(.408, CONTACT, seconds) - .54 * follow
	# Meet the turf a little ahead of the hips, then unload the right
	# foot as the torso comes back over the standing footprint.
	var reset := sin(PI * smoothstep(.852, DURATION, seconds))
	var recovery := ankle + Vector3(-.046 * transfer, .047 * reset, .122 * transfer) * pose.size
	pose.leg("R", target.lerp(recovery, settle), Quaternion(Vector3.RIGHT, point * (1.0 - settle)), -.08)
	pose.turns.Toe_R = Quaternion(Vector3.RIGHT, (.2 - .18 * follow) * power)
