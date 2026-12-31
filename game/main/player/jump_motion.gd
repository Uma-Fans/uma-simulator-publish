## One visual timeline for takeoff, flight and impact. World travel stays in Ground.
extends RefCounted

const Travel := preload("res://game/main/player/stride_speed.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const RECOVERY := .32

var lead := 1.0
var drive := 0.0
var speed_load := 0.0
var power := 0.0
var drop := false
var origin_y := 0.0
var rise := 0.0
var flight := 0.0
var landing := 0.0
var elapsed := 0.0


func start(height: float, speed: float, phase: float, falling := false) -> void:
	lead = 1.0 if phase > .48 else -1.0
	drive = smoothstep(1.6, 6.0, speed)
	speed_load = smoothstep(5.8, Travel.POWER_START, speed)
	power = smoothstep(Travel.POWER_START, Travel.MAX_RUN_SPEED, speed)
	origin_y = height
	drop = falling
	elapsed = 0.0
	landing = 0.0
	flight = 0.0


func _entry_time() -> float:
	return .165 - .008 * power if drop else lerpf(.114, .165, drive)


func weight() -> float:
	var duration := _entry_time()
	# On a small drop or under a low ceiling the capsule can land before
	# the departure blend finishes. Continue that blend into compression.
	var enter := smoothstep(0, duration, elapsed + landing)
	var absorb := maxf(.063, duration - elapsed + .035)
	return enter * (1.0 - smoothstep(absorb, RECOVERY, landing))


func sample(p: Pose) -> void:
	# A ledge drop begins already reaching for the ground. There is no
	# countermovement, arm thrust or switch of legs at the edge.
	var t := maxf(flight, .97) if drop else flight
	var crouch := smoothstep(0, .088, t) * (1.0 - smoothstep(.088, .24, t)) * (1.0 - drive)
	var extend := smoothstep(.07, .24, t) * (1.0 - smoothstep(.28, .49, t))
	var float_up := smoothstep(.14, .48, t) * (1.0 - smoothstep(.53, .96, t))
	var reach := smoothstep(.09, .47, t) * (1.0 - smoothstep(.51, .99, t))
	var split := smoothstep(.045, .4, t) * (1.0 - smoothstep(.57, 1.0, t))
	var contact := lerpf(.092, .052, drive)
	# A short fall can begin loading before the legs have changed over.
	# Retain the knee bend until the supporting leg is under the pelvis.
	var overlap := maxf(0, _entry_time() - elapsed - .03)
	var shock := smoothstep(0, contact, landing) * (1.0 - smoothstep(contact + overlap, RECOVERY, landing))
	var release := 1.0 - smoothstep(.09 + overlap, RECOVERY, landing)
	var twist := lead * drive * (.11 + .14 * split) * release
	p.motion = Pose.Motion.LEAP if drive > .5 else Pose.Motion.JUMP
	p.progress = t * .75 + .25 * landing / RECOVERY
	p.effort = drive
	p.impact = shock
	p.resume_stride = landing > overlap
	p.lateral = lead * drive
	# A short visual preload keeps the boots on the launch plane through
	# the dip. It never delays the capsule, reduces jump height or consumes input.
	var preload_height := rise * (1.0 - drive) * (1.0 - smoothstep(.075, .35, t))
	var dip := .012 + .073 * crouch + .02 * float_up + (.126 - .072 * drive) * shock + .031 * drive * release
	var forward := drive * (.31 + (.18 + .134 * speed_load + .106 * power) * split) * release
	var lean := .05 + .43 * crouch - .10 * extend + forward + (.38 - .18 * drive) * shock
	var pitch_gain := .027 * speed_load * split * release
	p.shift = Vector3(.022 * twist, -dip, .028 * crouch + .02 * shock) * p.size
	p.turns.Hip = Quaternion.from_euler(Vector3(.29 * lean - pitch_gain, twist, -.032 * lead * split * drive))
	p.turns.Waist = Quaternion.from_euler(Vector3(.34 * lean, -.73 * twist, .014 * lead * split * drive))
	p.turns.Spine = Quaternion.from_euler(Vector3(.21 * lean + pitch_gain, -.66 * twist, 0))
	p.turns.Chest = Quaternion.from_euler(Vector3(.16 * lean, -.6 * twist, 0))
	var gaze := -.90 * lean - .15 * float_up + .13 * smoothstep(.55, .95, t) * release
	p.turns.Neck = Quaternion.from_euler(Vector3(.59 * gaze, .61 * twist, 0))
	p.turns.Head = Quaternion.from_euler(Vector3(.41 * gaze, .38 * twist, 0))
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var front := s == lead
		var sweep := .05 + .39 * crouch - 2.355 * reach + .34 * shock
		var counter := .67 + .29 * speed_load if front else -1.38 - .19 * speed_load
		var arm := lerpf(sweep, counter * (.46 + .54 * split) * release, drive)
		var elbow := lerpf(.24 + .28 * reach + .29 * shock, (1.15 if front else 1.47) * release, drive)
		# Let the elbows pass outside the temples while the hands
		# continue to reach up above the shoulders.
		var overhead := reach * (1.0 - drive)
		var out := 1.28 - .28 * shock - .407 * overhead
		var spread := (.244 + 1.29 * p.sleeve_room) * lerpf(1.0 - reach, .95, drive)
		p.turns["Shoulder_" + side] = Quaternion.from_euler(Vector3(0, .12 * s * arm, s * (.16 * reach + .046 * shock)))
		p.turns["Arm_" + side] = Quaternion(Vector3.RIGHT, arm) * Quaternion(Vector3.BACK, -s * out)
		var forearm := out - .18 + .2 * drive + .206 * overhead
		var lower := Quaternion(Vector3.RIGHT, arm - elbow) * Quaternion(Vector3.BACK, -s * forearm)
		p.turns["Elbow_" + side] = p.turns["Arm_" + side].inverse() * lower
		p.turns["Arm_" + side] = Quaternion(Vector3.BACK, spread * s) * p.turns["Arm_" + side]
		p.turns["Wrist_" + side] = Quaternion(Vector3.RIGHT, -.17 * reach + .17 * shock)
		p.fingers(side, s, .23 + .38 * drive + .14 * crouch)
	p.sculpt(&"jump", p.progress, 1.0 - drive)
	p.sculpt(&"leap", p.progress, drive, lead < 0)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var front := s == lead
		var height := .143 * float_up + .054 * extend
		var ahead := -.114 * float_up
		var point := .63 * float_up + .28 * extend
		var heel := smoothstep(.10, .51, t) * (1.0 - smoothstep(.55, .98, t))
		var foot_y := ((.228 + .009 * speed_load) * split if front else (.36 + .021 * speed_load) * heel) + .07 * extend
		var foot_z := (.266 + .014 * speed_load) * split + .122 * release if front else -.34 * split - .13 * release
		# The front ankle recoils before touchdown. Both feet soften on impact.
		var boot := .26 * split if front else .87 * heel + .20 * extend
		var offset := Vector3(s * (.012 * crouch + .023 * shock), lerpf(height, foot_y, drive),
				lerpf(ahead, foot_z, drive))
		var pitch := lerpf(point, boot, drive) + .063 * shock
		p.leg(side, p.rest["Ankle_" + side] + offset * p.size, Quaternion(Vector3.RIGHT, pitch), .112 * s)
		p.turns["Toe_" + side] = Quaternion(Vector3.RIGHT, .13 * heel - .22 * extend - .18 * shock)
		var support := 1.0 - smoothstep(.075, .20, t) + smoothstep(.92, 1.0, t)
		if not drop and drive == 0 and support > 0:
			p.toe_pins[side] = Vector4(0, -maxf(0, preload_height), 0, (1.0 - drive) * support)
	p.shift.y -= maxf(0, preload_height) / maxf(.01, weight())
