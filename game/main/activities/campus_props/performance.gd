## Seated playing and drawing have separate samplers. The three standing
## gestures here share planted feet, weight shifts and hand-space targets.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const TAP := .36
const THROW := .51


static func sample(p: Pose, spot: Dictionary, t: float, coin := Vector3.ZERO) -> void:
	match spot.kind:
		"stage": _stage(p, t, spot)
		"bell": _ring(p, t, spot.contact)
		"wish": _wish(p, t, coin)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var step := Vector3(.028 * s, 0, .037 * s) * p.size
		p.leg(side, p.rest["Ankle_" + side] + step, Quaternion.IDENTITY, s * .13)
		p.turns["Toe_" + side] = Quaternion.IDENTITY


# Some sleeves extend past the wrist even at rest. Gather these behind
# the contact and fan both cuffs out as the palms turn towards each other.
static func _sleeve(p: Pose, side: String, s: float, reach: float, fold := 0.) -> void:
	var bone := "Sp_El_Sleeve0_" + side + "_00"
	if p.rest.has(bone) and (p.rest[bone].x - p.rest["Wrist_" + side].x) * s > .05:
		p.gathers[bone] = 1. - .50 * reach * p.mix
		p.turns[bone] = Quaternion.from_euler(Vector3(.63, 0, -.85 * s) * fold)


# The index leads, the little finger settles last. Keep a softer crease at
# the fingertip than the first two knuckles even in a closed gesture.
static func _relax(p: Pose, side: String, s: float, curl: float) -> void:
	for i in 4:
		var name: String = ["Index", "Middle", "Ring", "Pinky"][i]
		var amount := -s * curl * (.72 + .18 * i)
		p.turns[name + "_01_" + side] = Quaternion(Vector3.BACK, amount)
		p.turns[name + "_02_" + side] = Quaternion(Vector3.BACK, amount * 1.24)
		p.turns[name + "_03_" + side] = Quaternion(Vector3.BACK, amount * .67)
	p.turns["Thumb_01_" + side] = Quaternion(Vector3.RIGHT, .35 * curl)


# A two-phrase rehearsal. The eyes find a section of the audience, then
# the chin follows, then a single hand. A breath separates the two ideas.
static func _stage(p: Pose, t: float, spot: Dictionary) -> void:
	var lectern: bool = spot.lectern
	var beat := fposmod(t / (5.2 if lectern else 4.8), 1.) * 4.8
	var breath := sin(TAU * beat / 4.8)
	var first := smoothstep(.13, .69, beat) - smoothstep(1.14, 1.94, beat)
	var second := smoothstep(1.96, 2.83, beat) - smoothstep(3.42, 4.64, beat)
	var stress := smoothstep(.48, .72, beat) - smoothstep(.76, 1.09, beat)
	stress += smoothstep(2.68, 2.88, beat) - smoothstep(2.96, 3.28, beat)
	var finish := smoothstep(3.45, 3.74, beat) - smoothstep(3.82, 4.28, beat)
	var scan := smoothstep(.02, .37, beat) - smoothstep(1.18, 1.72, beat)
	scan -= smoothstep(1.85, 2.19, beat) - smoothstep(3.26, 3.79, beat)
	var turn := (.066 if lectern else .105) * (second - first)
	var brace := 1. - second if spot.has("contact") else 0.
	var lean := .26 * brace if lectern else .056 + .047 * finish
	p.shift = Vector3(turn * .20, -.018 + .004 * breath - .006 * finish,
			.017 + .034 * brace if lectern else .054 + .019 * second) * p.size
	p.turns.Waist = Quaternion.from_euler(Vector3(lean * .81, .29 * turn, -.19 * turn))
	p.turns.Spine = Quaternion.from_euler(Vector3(lean * .19 - .029 * stress, .54 * turn, -.15 * turn))
	p.turns.Chest = Quaternion.from_euler(Vector3(-.025 - .016 * breath, .22 * turn, .17 * turn))
	p.turns.Shoulder_R = Quaternion(Vector3.BACK, -.047 * first)
	p.turns.Shoulder_L = Quaternion(Vector3.BACK, .039 * second)
	p.turns.Neck = Quaternion.from_euler(Vector3(.037 * stress - .87 * lean, .74 * turn, .015 * breath))
	p.turns.Head = Quaternion.from_euler(Vector3(-.056 + .042 * stress + .109 * finish, .7 * turn, .028 * first))
	p.attend(-.55 * scan, .12 + .05 * breath - .11 * finish, p.mix)
	# Vary vowel length and leave a quiet mouth between phrases.
	var speech := smoothstep(.08, .26, beat) - smoothstep(1.38, 1.65, beat)
	speech += smoothstep(1.94, 2.09, beat) - smoothstep(3.88, 4.16, beat)
	var syllable := .5 - .5 * cos(beat * 21. + .91 * sin(beat * 6.2))
	p.jaw = (.018 + speech * (.15 + (.62 + .16 * stress) * syllable)) * p.mix
	p.joy = (.33 + .16 * second + .28 * finish) * p.mix
	p.shut = .68 * (smoothstep(1.64, 1.73, beat) - smoothstep(1.73, 1.89, beat)) * p.mix
	p.perk = .12 + .39 * stress + .26 * second - .18 * finish

	# Small invitation with the right hand, then a palm-up presentation
	# with the left. Both travel below the chin, clear of the microphone.
	var right := Vector3(-.217, .918 + .009 * breath, .073)
	right += Vector3(-.096, .311, .243) * first + Vector3(.009, .031, .016) * stress
	if lectern:
		right = Vector3(-.182 - .148 * first, maxf(1.24, 1.24 * p.size) + .086 * first, .172 + .047 * first)
	else:
		right *= p.size
	p.grasp("R", -1, right, 1.05 - 1.42 * first, Vector3(.68, -1, -.6), .25 - .46 * first, .74)
	p.turns.Wrist_R *= Quaternion(Vector3.RIGHT, -1.06 - 1.28 * first)
	_relax(p, "R", -1, .28 - .14 * first)
	if lectern:
		_lectern(p, spot, second, brace)
	else:
		var gather := smoothstep(1.55, 2.04, beat) - smoothstep(2.04, 2.68, beat)
		var left := Vector3(.186, .981 - .009 * breath, .151)
		left += Vector3(-.049, .169, .057) * gather + Vector3(.201, .227, .166) * second
		left += Vector3(-.017, .028, .014) * finish
		p.grasp("L", 1, left * p.size, .59 - .85 * second - .69 * gather,
				Vector3(.68, -1, -.55), .47 - .84 * second + .44 * gather, .73)
		p.turns.Wrist_L *= Quaternion(Vector3.RIGHT, -1.04 - 1.33 * second - .37 * gather)
		_relax(p, "L", 1, .41 - .31 * second + .06 * gather)


static func _lectern(p: Pose, spot: Dictionary, lift: float, brace: float) -> void:
	var left := Vector3((.143 + .157 * lift) * p.size, maxf(1.25 * p.size, 1.245) + .132 * lift * p.size,
			(.168 + .036 * lift) * p.size)
	if brace > 0:
		# A direct wrist crossfade cuts through the lip on short rigs.
		var over := Vector3(0, .16, -.19) * sin(PI * p.mix)
		left = left.lerp(spot.contact + Vector3(0, .0169, -.004) + over, brace)
	# Rest on the inner heel of the hand and roll the cuff off the desk.
	var pitch := lerpf(-.28 - .54 * lift, -.075, brace)
	var inward := .45 - .8 * lift
	var hand := Quaternion(Vector3.UP, -inward) * Quaternion(Vector3.RIGHT, pitch) * Quaternion(Vector3.UP, -PI * .5)
	var turned := Quaternion(Vector3.BACK, .122 * brace) * hand
	var offset := p.rest.Hand_Attach_L - p.rest.Wrist_L
	p.grasp("L", 1, left + hand * offset - turned * offset, pitch, Vector3(.61, -1, -.55), inward)
	p.turns.Wrist_L *= hand.inverse() * turned
	_relax(p, "L", 1, lerpf(.41 - .31 * lift, .038, brace))
	p.turns.Thumb_01_L *= Quaternion(Vector3.BACK, .70 * brace)
	_sleeve(p, "L", 1, brace)


static func _ring(p: Pose, t: float, contact: Vector3) -> void:
	var reach := (smoothstep(0, .256, t) - smoothstep(.57, .96, t)) * smoothstep(0, 1, p.mix)
	var ready := smoothstep(.04, .235, t) - smoothstep(.235, TAP, t)
	var press := smoothstep(.24, TAP, t) - smoothstep(TAP + .025, .512, t)
	var rebound := smoothstep(.41, .53, t) - smoothstep(.53, .69, t)
	var bow := smoothstep(.44, .68, t) - smoothstep(.68, 1.08, t)
	var lean := .12 + .42 * reach + .11 * bow
	p.shift = Vector3(-.014, -.017 - .012 * reach, .023 + .075 * reach) * p.size
	p.turns.Waist = Quaternion(Vector3.RIGHT, lean * .66)
	p.turns.Spine = Quaternion(Vector3.RIGHT, lean * .34)
	p.turns.Chest = Quaternion(Vector3.UP, .14 * reach)
	p.turns.Neck = Quaternion(Vector3.RIGHT, .12 - .48 * lean)
	p.turns.Head = Quaternion.from_euler(Vector3(.092 + .106 * bow, -.07 * reach, .047 * bow))
	p.attend(-.15 * reach, -.52 + .61 * bow, p.mix)
	p.joy = (.2 + .54 * bow) * p.mix
	p.blink_guard = reach * (1. - bow) * p.mix
	p.perk = .45 * rebound + .63 * bow
	p.shut = .52 * bow * p.mix
	# Centre the pad of the longest finger on the actual bell crown. The
	# button remains fixed. Dwell through the sound cue before rebounding.
	var pitch := .14 + .033 * press - .05 * rebound - .21 * reach * sin(PI * p.mix)
	var hand := Quaternion(Vector3.RIGHT, pitch) * Quaternion(Vector3.UP, PI * .5)
	var tip: Vector3 = p.rest.get("Middle_03_R", p.rest.Hand_Attach_R)
	var grip := contact + hand * (p.rest.Hand_Attach_R - tip)
	grip.y += .011 + .064 * (1. - press) + .009 * ready + .017 * rebound
	var target := (Vector3(-.18, 1.13, .254) * p.size).lerp(grip, reach)
	# If interrupted at contact, clear the counter before lowering the arm.
	target += Vector3(0, .091, -.08) * sin(PI * p.mix) * reach
	p.grasp("R", -1, target, pitch)
	_relax(p, "R", -1, .22 * (1. - reach))
	p.turns.Middle_01_R = Quaternion(Vector3.BACK, .16 * (1. - reach))
	p.turns.Middle_02_R = Quaternion(Vector3.BACK, .17 * (1. - reach))
	p.turns.Index_01_R = Quaternion(Vector3.BACK, .16 - .155 * reach)
	p.turns.Ring_01_R = Quaternion(Vector3.BACK, .22 - .41 * reach)
	p.turns.Pinky_01_R = Quaternion(Vector3.BACK, .27 - .56 * reach)
	p.grasp("L", 1, Vector3(.217, .93 + .007 * bow, .093 + .012 * reach) * p.size, .84)
	_relax(p, "L", 1, .39 - .088 * bow)
	_sleeve(p, "R", -1, reach)


static func _wish(p: Pose, t: float, coin: Vector3) -> void:
	# Knees lead, then the shoulder, forearm and finally the wrist. Release
	# near maximum hand speed and carry the open palm past the launch.
	var dip := smoothstep(.0, .235, t) - smoothstep(.235, .516, t)
	var wind := smoothstep(.035, .304, t)
	var settle := smoothstep(.706, 1.355, t)
	var cast := smoothstep(.324, .657, t) - settle
	var drive := smoothstep(.194, .602, t) - smoothstep(.624, 1.37, t)
	var recoil := smoothstep(.604, .797, t) - smoothstep(.797, 1.18, t)
	var prayer := smoothstep(1.03, 1.61, t) - smoothstep(2.34, 2.87, t)
	var close := smoothstep(1.32, 1.58, t) - smoothstep(2.29, 2.53, t)
	var flick := smoothstep(.425, .604, t) - smoothstep(.604, .935, t)
	var cuff := smoothstep(.25, .40, p.sleeve_room)
	var breath := sin(3.2 * (t - 1.28)) * prayer
	var turn := -.086 * dip + .163 * drive
	p.shift = Vector3(-.022 * dip + .013 * drive, -.021 - .041 * dip + .007 * drive,
			.018 - .013 * dip + .038 * drive) * p.size
	p.turns.Spine = Quaternion.from_euler(Vector3(.08 * prayer + .095 * dip, .7 * turn, .03 * drive))
	p.turns.Chest = Quaternion.from_euler(Vector3(.017 * breath - .063 * drive, .3 * turn, -.026 * dip))
	p.turns.Shoulder_R = Quaternion(Vector3.BACK, -.103 * cast)
	# Track the projected arc until the splash. Eyes lead the neck at
	# release, then settle on the ring before the lids close.
	var follow := smoothstep(THROW, THROW + .098, t) - smoothstep(1.29, 1.58, t)
	var aim := coin - p.head_frame().origin
	var elevation := atan2(aim.y, maxf(.1, Vector2(aim.x, aim.z).length()))
	var yaw := atan2(aim.x, maxf(.1, aim.z))
	var pitch := lerpf(.25 - .33 * cast + .13 * prayer, -.51 * elevation, follow)
	p.turns.Neck = Quaternion.from_euler(Vector3(.5 * pitch, -turn, 0))
	p.turns.Head = Quaternion.from_euler(Vector3(.5 * pitch, lerpf(-.093 * (1. - prayer), .54 * yaw, follow), -.044 * prayer))
	p.attend(lerpf(-.26 * (1. - prayer), yaw * 1.25, follow), lerpf(-.54 + .61 * cast, 1.42 * elevation, follow), p.mix)
	p.blink_guard = follow * p.mix
	p.shut = close * p.mix
	p.joy = (.24 + .34 * flick + .43 * prayer) * p.mix
	p.calm = close * p.mix
	p.perk = .71 * flick - .62 * close
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var toss := cast if side == "R" else .0
		var goal := Vector3(s * (.145 - (.118 - .009 * cuff) * prayer), 1.06 + .096 * prayer + .008 * breath, .214)
		var angle := -.27 - 1.11 * prayer
		if side == "R":
			goal += Vector3(-.035, -.161, -.062) * (wind - settle)
			goal += Vector3(.048, .477, .281) * cast + Vector3(.008, -.026, -.015) * recoil
			# The wrist brakes before the fingers uncurl into the coin's path.
			goal.z -= .032 * (smoothstep(THROW, .612, t) - settle)
			angle += .33 * (wind - settle) - .62 * cast - .355 * flick + .046 * recoil
		else:
			# Counterbalance the throw before drawing both hands together.
			goal += Vector3(.036, -.082, -.062) * drive + Vector3(.011, .022, .022) * dip
			angle += .286 * drive
		# Rotate the palms around the grip, preserving the exact target.
		var inward := .22 * (1. - prayer)
		var flat := Quaternion(Vector3.UP, -s * inward) * Quaternion(Vector3.RIGHT, angle)
		var hand := flat * Quaternion(Vector3.UP, -s * PI * .5)
		var turned := flat * Quaternion(Vector3.BACK, -s * PI * .5 * prayer) * Quaternion(Vector3.UP, -s * PI * .5)
		# Let the fingertips converge above the cuffs. Rolling both hands
		# exactly parallel makes wide wristbands overlap at the midline.
		turned = Quaternion(Vector3.BACK, s * (.222 + .108 * cuff) * prayer) * turned
		var offset := p.rest["Hand_Attach_" + side] - p.rest["Wrist_" + side]
		p.grasp(side, s, goal * p.size + hand * offset - turned * offset, angle, Vector3(.58, -1, -.6), inward)
		p.turns["Wrist_" + side] *= hand.inverse() * turned
		var spread := smoothstep(.529, .702, t) - settle if side == "R" else .0
		_relax(p, side, s, lerpf(.39 + .088 * toss - .32 * spread, .047, prayer))
		p.turns["Thumb_01_" + side] *= Quaternion(Vector3.BACK, s * .45 * prayer)
		_sleeve(p, side, s, 1., smoothstep(.81, 1.37, t) - smoothstep(2.61, 2.94, t))
	# Close the coin between the thumb and crooked index until release.
	var pinch := 1. - smoothstep(THROW, .629, t)
	p.turns.Thumb_01_R = p.turns.Thumb_01_R.slerp(Quaternion(Vector3.RIGHT, .38) * Quaternion(Vector3.BACK, -.17), pinch)
	p.turns.Index_01_R = p.turns.Index_01_R.slerp(Quaternion(Vector3.BACK, .726), pinch)
	p.turns.Index_02_R = p.turns.Index_02_R.slerp(Quaternion(Vector3.BACK, 1.08), pinch)
