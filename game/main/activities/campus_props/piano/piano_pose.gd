## The score and both hands use the same clock. Each hand has two beats
## to lift off, move towards the next pitch and settle on its key.
extends RefCounted

const Audio := preload("res://game/main/activities/campus_props/prop_audio.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const Seating := preload("res://game/main/activities/furniture/seating.gd")


static func sample(pose: Pose, seat: Seating, spot: Dictionary, root_y: float,
		edge: Vector3, elapsed: float, play: float) -> void:
	var hip := seat.pose_base(pose, spot, root_y, maxf(elapsed, 0.0))
	# Put long legs a little further back on the cushion, keeping knees
	# behind the front board. Integral pianos have no seat backrest.
	pose.seat_back = Vector2(pose.support_height, spot.depth * .5)
	var distance := clampf(.478 + .32 * (pose.size - 1.0), .434, .52)
	var offset := (edge.z - distance) * seat.bend
	pose.shift.z += offset
	hip.z += offset
	var beat := maxf(0.0, elapsed) / Audio.BEAT
	# The eyes anticipate the next reach. Read ahead at the music rest
	# between phrases, then drop back to the keys before moving the head.
	var line := fposmod(beat, 8.)
	var score := smoothstep(2.4, 3.7, line) - smoothstep(5.2, 6.7, line)
	var glance := smoothstep(1.9, 3., line) - smoothstep(4.9, 5.9, line)
	var measure := TAU * beat / 8.
	var sway := sin(measure)
	var phrase := sin(.5 * measure)
	var pulse := cos(PI * beat)
	var bend := .18 * sin(PI * seat.bend) + .05
	var lean := bend + play * (.365 + .026 * phrase - .012 * score)
	pose.turns.Waist = Quaternion.from_euler(Vector3(lean * .65, .023 * sway * play, .04 * sway * play))
	pose.turns.Spine = Quaternion.from_euler(Vector3(lean * .35, .043 * sin(measure + .42) * play, 0))
	pose.turns.Chest = Quaternion(Vector3.RIGHT, .021 * cos(PI * beat - .4) * play)
	pose.turns.Neck = Quaternion(Vector3.RIGHT, -.25 * lean - .088 * score * play)
	pose.turns.Head = Quaternion.from_euler(Vector3(.125 + .03 * pulse - .113 * score,
			.10 * sin(measure + .8), -.045 * phrase) * play)
	pose.sculpt(&"sit", seat.bend)
	pose.perk = (.35 + .31 * cos(PI * beat - .67) + .26 * score) * play
	pose.joy = (.36 + .14 * phrase + .19 * score) * play
	pose.calm = (.29 + .13 * score) * play
	pose.shut = .23 * play * smoothstep(.72, 1., -phrase)
	pose.attend(.41 * sin(measure + 1.17), -.69 + .77 * glance, play)
	for side in ["L", "R"]:
		# Lift both feet past the outer corner before sliding across.
		var swing := .46 * sin(PI * seat.bend) + maxf(0, -offset) * 2.15
		var raise := Quaternion(Vector3.LEFT, swing)
		pose.turns["Knee_" + side] *= raise
		pose.turns["Ankle_" + side] = raise.inverse() * pose.turns["Ankle_" + side]
		_play(pose, side, hip, edge, elapsed, play)
		_cuff(pose, side, seat.bend, play)


static func _play(pose: Pose, side: String, hip: Vector3, edge: Vector3, elapsed: float, play: float) -> void:
	var sign_x := 1.0 if side == "L" else -1.0
	var lead := 0 if side == "L" else 1
	var cycle := (maxf(-.3, elapsed / Audio.BEAT) - lead) * .5
	var step := floori(cycle) * 2 + lead
	var phase := fposmod(cycle, 1.0)
	# Each hand strikes once per two beats. Lead the change of key with
	# the wrist while the last finger releases more slowly than it fell.
	var travel := smoothstep(.21, .78, phase)
	var pitch := lerpf(Audio.note(step), Audio.note(step + 2), travel)
	var attack := smoothstep(.80, 1., phase)
	var release := 1. - smoothstep(.025, .33, phase)
	var press := attack + release
	var index := posmod(step, 4) < 2
	var fore := release if index else attack
	var middle := attack if index else release
	var lift := sin(PI * travel)
	var span := clampf(sign_x * (62.0 - pitch) * .012, .075, .208)
	var wrist := lerpf(.03, .12 + .072 * lift - .044 * press, play)
	var palm := hip + Vector3(.176 * sign_x, .157, .15) * pose.size
	# Distal pads project up to 42 and 44 mm below the palm when
	# flexed. Leave a small margin above the static white keys.
	var height := .05 + .007 * lift - .0072 * fore - .0056 * middle
	var key := edge + Vector3(sign_x * span, height * pose.size, (-.026 + .003 * lift) * pose.size)
	var grip := palm.lerp(key, play)
	grip.y += .061 * sin(PI * play)
	var pole := Vector3(.45 + .41 * pose.sleeve_room, -.84, -.63)
	pose.grasp(side, sign_x, grip, wrist, pole)
	# The striking finger drops from the knuckle, keeping its last
	# joint soft. The outer fingers carry a fraction of that motion.
	_finger(pose, side, sign_x, "Index", Vector3(.14, .38, .21) + Vector3(.32, .13, .05) * fore, play)
	_finger(pose, side, sign_x, "Middle", Vector3(.11, .33, .20) + Vector3(.32, .12, .04) * middle, play)
	_finger(pose, side, sign_x, "Ring", Vector3(.085 + .08 * middle, .26, .19), play)
	_finger(pose, side, sign_x, "Pinky", Vector3(.12 + .06 * press, .28, .18), play)
	pose.turns["Thumb_01_" + side] = Quaternion(Vector3.UP, sign_x * (.27 + .07 * fore) * play)
	pose.turns["Thumb_02_" + side] = Quaternion(Vector3.BACK, -sign_x * .15 * play)


static func _finger(pose: Pose, side: String, sign_x: float, finger: String, arc: Vector3, play: float) -> void:
	for i in 3:
		var bone := finger + "_0" + str(i+1) + "_" + side
		pose.turns[bone] = Quaternion(Vector3.BACK, -sign_x * lerpf(.19, arc[i], play))


# On a long, closed sleeve the cloth starts at the palm and covers
# the fingers completely. Fold the extra length back before reaching,
# then carry the remaining pad with the wrist over the white keys.
static func _cuff(pose: Pose, side: String, bend: float, play: float) -> void:
	var sleeve := "Sp_El_Sleeve0_" + side
	var root := sleeve + "_00"
	var end := sleeve + "_02"
	if not pose.rest.has_all([root, sleeve + "_01", end]) or pose.rest[root].distance_to(pose.rest[end]) < .18 * pose.size:
		return
	var tuck := smoothstep(.12, .86, bend)
	pose.gathers[root] = lerpf(1., .39, tuck)
	pose.gathers[sleeve + "_01"] = lerpf(1., .61, tuck)
	var wrist := "Wrist_" + side
	var pad := pose.rest["Hand_Attach_" + side] - pose.rest[wrist] + Vector3.UP * (.021 * pose.size)
	pose.offsets[root] = (pose.rest[wrist] - pose.rest[root] + pose.turns[wrist] * pad) * play
	pose.turns[root] = Quaternion.IDENTITY.slerp(pose.turns[wrist], play)


# The shared seated follow-through points the tail past the side of a
# narrow chair. On a wide bench guide it over the rear edge instead. The
# chain is written by Gait.transfer, so resolve this contact afterwards.
static func drape_tail(pose: Pose, bend: float, depth: float, elapsed: float) -> void:
	if bend <= .0 or not pose.rest.has("Tail_Ctrl"):
		return
	var tail := pose.rest.Tail_Ctrl + pose.shift
	var reach := (tail.z + depth * .5) / pose.size
	var lift := smoothstep(.015, .205, reach)
	var arc := smoothstep(.0, .41, bend)
	var phrase := maxf(elapsed, 0.) * TAU / (8. * Audio.BEAT)
	var follow := smoothstep(0., .6, elapsed) * bend
	var sway := .071 * sin(pose.clock * 2.17) + .049 * sin(phrase - .75) * follow
	var root := Quaternion.from_euler(Vector3(.27 + .55 * lift, sway, .04))
	pose.turns.Tail_Ctrl = pose.turns.Tail_Ctrl.slerp(pose.turns.Hip.inverse() * root, arc)
	var curve := [.0, .03 + .04 * lift, -.22 + .05 * lift, -.18 - .24 * lift, -.015 - .125 * lift]
	for i in curve.size():
		var name := "Sp_Hi_Tail0_B_%02d" % i
		if pose.turns.has(name):
			var roll := .048 * sin(2.17 * pose.clock - i * .75)
			roll += .037 * sin(phrase - .8 - i * .45) * follow
			var fold := Quaternion.from_euler(Vector3(curve[i], .0, roll))
			pose.turns[name] = pose.turns[name].slerp(fold, arc)
	pose.apply()
