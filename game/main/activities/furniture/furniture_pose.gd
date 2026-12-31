## Apply the shared torso layer before solving grip, feet and mattress contacts.
extends RefCounted

const Face := preload("res://game/main/animation/face.gd")
const MealProps := preload("res://game/main/activities/furniture/meals/meal_props.gd")
const MotionLayer := preload("res://game/main/animation/actions/motion_layer.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const Seating := preload("res://game/main/activities/furniture/seating.gd")


var seating: Seating
var props: MealProps
var facing: Node3D
var layers: Dictionary[String, MotionLayer]


func _init(model: Node3D, chair: Seating, meal: MealProps, motions: Dictionary[String, MotionLayer]) -> void:
	facing = model
	seating = chair
	props = meal
	layers = motions


static func gesture(pose: Pose, layer: MotionLayer, phase: float) -> void:
	for bone in layer.tracks:
		var strength := 0.22 if bone == "Neck" else 0.43
		pose.turns[bone] = pose.turns[bone].slerp(layer.rotation(bone, phase * 59.0 / 30.0), strength)


func sit(pose: Pose, breath: float, spot: Dictionary, floor_y: float,
		elapsed: float, weight: float, rising: float, finished: bool) -> void:
	var size := pose.size
	var hip := seating.pose_base(pose, spot, floor_y, elapsed * weight)
	var lean := (.13 if seating.route.scoot else .39) * sin(PI * seating.bend)
	var eating: bool = spot.kind == "eat" and not finished and seating.seated > .0
	var turns := MealProps.turns_at(elapsed) if eating else 0.0
	var cycle := fposmod(turns, 1.0)
	var plate := facing.to_local(spot.tray.global_position) if eating else Vector3.ZERO
	var dining := props.hold(seating.seated, turns) if eating else 0.0
	var raised := props.lift_at(turns, seating.seated) if eating else 0.0
	var reach := smoothstep(.392, .545, plate.z / size)
	var counter := smoothstep(.9, 1, plate.y)
	lean += (.135 * reach + .17 * counter) * (1.0 - raised) * dining
	var transfer := sin(PI * seating.bend)
	var quiet := seating.seated * (1 - dining)
	var glance := sin(1.17 * elapsed) * .047
	var look := fposmod(elapsed, 8.2)
	var notice := smoothstep(1.58, 2.28, look) * (1.0 - smoothstep(2.85, 3.39, look)) * quiet
	var brace := transfer * smoothstep(.21, .68, seating.bend)
	var push := smoothstep(0, 1, rising)
	lean += .067 * seating.compression + .095 * brace * push - .027 * quiet
	var pitch := lean + lerpf(.055, .19 + .048 * raised, dining)
	pose.turns.Waist = Quaternion.from_euler(Vector3(.79 * pitch, -.043 * seating.aisle * transfer, 0))
	pose.turns.Spine = Quaternion.from_euler(Vector3(.21 * pitch, -.048 * dining, .029 * seating.aisle * transfer))
	pose.turns.Chest = Quaternion(Vector3.RIGHT, 0.026 * breath)
	pose.turns.Neck = Quaternion(Vector3.RIGHT, lerpf(-.047, .154, dining) - lean * .6)
	gesture(pose, layers[spot.kind], lerpf(seating.bend, .5 + .5 * cos(TAU * cycle), dining))
	pose.turns.Head = Quaternion.from_euler(Vector3(.019 * breath + dining * (.098 - .056 * raised),
			glance - .055 * dining, .026 * sin(.87 * elapsed)))
	pose.turns.Neck *= Quaternion.from_euler(Vector3(-.037 * quiet, .136 * notice, -.028 * notice))
	pose.turns.Head *= Quaternion.from_euler(Vector3(.026 * seating.compression, .089 * notice, .018 * notice))
	pose.perk = sin(TAU * smoothstep(1.39, 1.94, look)) * quiet * .76
	pose.attend(.63 * notice - .24 * dining, -.54 * dining, pose.mix)
	pose.sculpt(&"sit", seating.bend)
	pose.sculpt(&"settle", fposmod(elapsed / 8.2, 1), quiet)
	pose.sculpt(&"brace", seating.bend, brace * (.57 + .43 * push))
	if spot.kind == "eat":
		_bite(pose, turns, cycle, raised, dining)
	for side in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		# Cross the fingertips inwards over the draped thigh, leaving
		# the wrist clear of the table edge as the chair scoots in.
		var relax := quiet
		var pressure := push * smoothstep(.46, .82, seating.bend)
		var lane := minf(.191, maxf(.139, seating.route.front / size - .052))
		if spot.kind == "eat":
			lane = .084 if side == "L" else .12
		var idle := Vector3(s * .19, .135, .184)
		var drape := pose.lap_height.y if spot.kind == "eat" else pose.lap_height.x
		var palm := Vector3(s * .123, drape, lane)
		if spot.kind == "eat" and side == "L":
			palm.x += .047
		var grip := idle.lerp(palm, seating.bend)
		var fidget := sin(2.26 * elapsed + s) * relax
		grip += Vector3(s * (.009 * fidget + .022 * pressure), .003 * breath * relax, .008 * fidget)
		grip.y += .034 * transfer - .045 * brace - .011 * pressure
		grip = hip + grip * size
		var across := (.62 + fidget * .085 - .19 * pressure) * seating.bend
		var wrist := lerpf(-.18, -.028 + .058 * fidget + .06 * pressure, seating.bend)
		wrist += .16 * transfer
		var pole := Vector3(.6 + pose.sleeve_room * .51, -.77, -.68)
		var curl := .23 - .094 * brace - .096 * pressure + .047 * relax * breath
		if eating:
			var target: Vector3
			var inward: float
			var pitch_hand: float
			if side == "R":
				target = props.serve(Face.lips(pose), raised, turns, seating.seated)
				var pinch := props.on_rest(seating.seated, turns)
				# Longer ring fingers need extra clearance over the lacquer.
				var pad := .037 + .009 * smoothstep(1.04, 1.14, size)
				target += Vector3(-.010, pad, -.021) * (size * pinch)
				inward = .45 - .16 * raised
				pitch_hand = -.19 - .51 * raised + .31 * pinch
				pole = pole.lerp(Vector3(.47 + .4 * pose.sleeve_room, -.64, -.57), dining)
			else:
				# Let the pads rest beyond the left rim. The counter tray
				# is smaller and sits further from the diner.
				var tray: Transform3D = facing.global_transform.affine_inverse() * spot.tray.global_transform
				var margin := .2175 * tray.basis.x.length() + .081 * size
				var reach_back := .11 + .060 * counter + pose.table_rest.y
				target = plate - tray.basis.x.normalized() * margin
				target += tray.basis.z.normalized() * reach_back
				target.y = plate.y + .0335 * size + pose.table_rest.x
				pole = pole.lerp(Vector3(1.12 + .30 * pose.sleeve_room, -.82, -.32), dining)
				inward = .14 - .43 * smoothstep(.25, .375, target.x / size) + .021 * breath - .035 * raised
				pitch_hand = .067 + .012 * raised
			# Raise the left pads before swinging over the near edge.
			# Reverse the same arc when interrupted, even mid-pickup.
			grip = grip.lerp(target, dining)
			var arch := sin(PI * dining)
			if side == "L":
				grip += Vector3(.018, .079, -.054) * arch
			else:
				grip.y += .047 * arch
			wrist = lerpf(wrist, pitch_hand, dining)
			across = lerpf(across, inward, dining)
		var hand := pose.grasp(side, s, grip, wrist, pole, across, dining * (.60 if side == "R" else .0))
		if spot.kind == "eat" and side == "L" and pose.table_rest.y > 0 and pose.rest.has("Sp_El_Sleeve0_L_00"):
			_cuff(pose, dining)
		var free := sin(PI * pose.mix)
		var arm: String = "Arm_" + side
		pose.turns[arm] = Quaternion(Vector3.BACK, s * free * .54) * pose.turns[arm]
		pose.fingers(side, s, lerpf(curl, .155, dining))
		if eating and side == "L":
			_resting_fingers(pose, dining, breath, raised)
		if eating and side == "R":
			_pinch(pose, dining, hand, props.aperture(turns, seating.seated),
					props.on_rest(seating.seated, turns))


func _cuff(pose: Pose, dining: float) -> void:
	var cuff := &"Sp_El_Sleeve0_L_00"
	# The booth slides sideways under the table before the knees bend.
	# Fold a closed sleeve back from the wrist as soon as the pose blends in.
	var fit := pose.mix
	if pose.rest[cuff].x > pose.rest.Wrist_L.x:
		pose.gathers[cuff] = 1. - (.69 - .20 * dining) * fit
		pose.turns[cuff] = Quaternion(Vector3.BACK, (1.22 - .59 * dining) * fit)
	else:
		pose.gathers[cuff] = 1. - .34 * fit


# Only the two supporting fingers curl freely. Oppose the thumb to
# the two controlling fingertips using the actual phalanx lengths.
const FOLDS := {
	"Ring": Vector3(.53, .68, .41),
	"Pinky": Vector3(.50, .56, .37),
}


func _pinch(pose: Pose, holding: float, hand: Quaternion, opening: float, dock: float) -> void:
	for finger: String in FOLDS:
		var fold: Vector3 = FOLDS[finger]
		for i in 3:
			var bone := finger + "_0" + str(i + 1) + "_R"
			pose.turns[bone] = pose.turns[bone].slerp(Quaternion(Vector3.BACK, fold[i]), holding)
	var shaft := hand.inverse() * -props.sticks.basis.x.normalized()
	var center := pose.rest.Hand_Attach_R
	var pinch := Vector3(-.010, -.021, .004) * pose.size * dock
	var edge := Vector3(-.006, .007 + .004 * opening, .006) * pose.size
	pose.pinch_pad("Index", center + shaft * .021 + edge + pinch, Vector3(-1, .6, .43), holding)
	pose.pinch_pad("Middle", center + shaft * .014 + pinch + Vector3(-.013, -.005, .0) * pose.size,
			Vector3(-1, .52, .12), holding)
	pose.pinch_pad("Thumb", center + shaft * .011 + Vector3(.014, -.006, .007) * pose.size + pinch * .4,
			Vector3(.12, -.6, 1), holding)


# The longer digits need less flexion. Keep the index light and
# let the outer fingers take the weight during a bite.
const RESTING := {
	"Index": Vector4(.25, .37, .18, .14),
	"Middle": Vector4(.24, .34, .18, .046),
	"Ring": Vector4(.19, .34, .20, -.058),
	"Pinky": Vector4(.27, .43, .22, -.17),
}


func _resting_fingers(pose: Pose, amount: float, breath: float, lift: float) -> void:
	for finger: String in RESTING:
		var angles: Vector4 = RESTING[finger]
		for i in 3:
			var bone := finger + "_0" + str(i + 1) + "_L"
			var flex := angles[i] + .009 * breath - .019 * lift
			pose.turns[bone] = pose.turns[bone].slerp(Quaternion(Vector3.BACK, -flex), amount)
			if i == 0:
				pose.turns[bone] = Quaternion(Vector3.UP, angles.w * amount) * pose.turns[bone]
	pose.turns.Thumb_01_L = Quaternion.from_euler(Vector3(-.13, .135, .085) * amount)
	pose.turns.Thumb_02_L = Quaternion(Vector3.BACK, -.105 * amount)


func _bite(pose: Pose, turns: float, cycle: float, raised: float, dining: float) -> void:
	pose.motion = Pose.Motion.EAT
	pose.progress = cycle
	pose.impact = raised
	var bite := mini(floori(turns), 3)
	var savor := (smoothstep(.39, .58, cycle) - smoothstep(.76, .966, cycle)) * dining
	var nod := (smoothstep(.19, .32, cycle) - smoothstep(.365, .52, cycle)) * dining
	var time: float = (cycle - .41) * MealProps.BARS[bite]
	var chew := (.5 - .5 * cos(TAU * (1.96 - .23 * time) * time)) * savor
	var relish := .5 - .5 * cos(TAU * smoothstep(.468, .758, cycle))
	var delight: float = [.25, .66, .14, .83][bite]
	pose.turns.Neck *= Quaternion(Vector3.RIGHT, .037 * nod - .079 * savor)
	pose.turns.Head *= Quaternion.from_euler(Vector3(.045 * nod - .055 * savor + .012 * chew,
			-.027 * savor, (.014 + .032 * delight) * savor))
	var open := smoothstep(.232, .313, cycle) - smoothstep(MealProps.DELIVER, .44, cycle)
	pose.jaw = .62 * open * dining + .115 * chew
	pose.joy = (.34 + .38 * delight) * savor
	pose.shut = delight * relish * dining
	pose.perk += (.23 + .36 * delight) * relish * dining
	pose.blink_guard = nod
	pose.attend(-.12 - .20 * raised + .34 * savor, -.65 + .33 * raised + .68 * savor, dining)
	pose.sculpt(&"eat", cycle, .72 * dining)
	pose.sculpt(&"savor", cycle, (.43 + .48 * delight) * dining)


func rest(pose: Pose, breath: float, spot: Dictionary, seat: Vector3,
		beside: float, elapsed: float, weight: float, rising: float) -> void:
	var height: float = spot.point.y - spot.floor
	var lift := smoothstep(.455, .65, weight)
	var recline := smoothstep(.56, 1.0, weight)
	var swing := sin(PI * smoothstep(.46, 1.0, weight))
	var seated := 1.0 - recline
	var exhale := sin(PI * smoothstep(.0, .82, elapsed)) * recline
	var stretch := smoothstep(0, .74, rising) * smoothstep(.58, .86, weight)
	var brace_weight := smoothstep(.32, .472, weight) * (1.0 - smoothstep(.569, .763, weight))
	pose.support_height = height
	pose.motion = Pose.Motion.REST
	pose.progress = weight
	pose.lateral = beside
	pose.effort = recline
	pose.impact = brace_weight
	# The wake blink finishes before the chest lifts off the mattress.
	var exhaling := smoothstep(.21, .64, elapsed)
	var wake := rising * .26
	var second := smoothstep(.086, .133, wake) * (1 - smoothstep(.144, .254, wake))
	pose.calm = recline * smoothstep(.0, .21, elapsed)
	pose.shut = exhaling * maxf(1.0 - smoothstep(.0, .106, wake), .77 * second)
	pose.joy = .37 * pose.calm
	# Clear the decorative upright cushion on the aisle side of each cot.
	# Settle just beside the bolster. Share the pillow height between
	# the ribcage and neck, accounting for the actual length of the back.
	var raise := clampf(.225 + .60 * (1.0 - pose.size), .152, .302) * recline
	var hip := Vector3(-.292 * beside * recline,
		height + .128 * pose.size + .048 * recline + .027 * sin(PI * recline), -.03 * pose.size * recline)
	pose.shift = hip - pose.rest.Hip
	pose.turns.Hip = Quaternion(Vector3.LEFT, PI * 0.5 * recline)
	pose.turns.Waist = Quaternion.from_euler(Vector3(.168 + .057 * seated + .10 * recline + .74 * raise, -.087 * swing * beside, 0))
	pose.turns.Spine = Quaternion.from_euler(Vector3(.067 + .033 * seated + .009 * breath + .26 * raise, -.038 * swing * beside, 0))
	pose.turns.Head = Quaternion.from_euler(Vector3(-.055 * recline, .146 * recline * beside, .012 * breath))
	pose.turns.Chest = Quaternion(Vector3.RIGHT, 0.018 * breath)
	pose.turns.Neck = Quaternion(Vector3.RIGHT, .20 - .10 * recline - raise)
	gesture(pose, layers[spot.kind], 0.5 - 0.5 * cos(elapsed * 1.13))
	pose.turns.Spine *= Quaternion(Vector3.RIGHT, .10 * stretch - .029 * exhale)
	pose.turns.Chest *= Quaternion(Vector3.RIGHT, .069 * stretch - .019 * exhale)
	# Bring the loaded shoulder over the palm before the leg swing.
	pose.turns.Waist *= Quaternion(Vector3.BACK, -(.178 + .226 * pose.sleeve_room) * brace_weight * beside)
	pose.turns.Spine *= Quaternion(Vector3.BACK, -(.124 + .160 * pose.sleeve_room) * brace_weight * beside)
	pose.turns.Neck *= Quaternion(Vector3.BACK, .159 * brace_weight * beside)
	pose.turns.Neck *= Quaternion(Vector3.RIGHT, .108 * stretch - .060 * exhale)
	pose.turns.Head *= Quaternion.from_euler(Vector3(-.039 * exhale, .079 * exhale * beside, -.036 * stretch))
	pose.attend(-.4 * beside * swing, -.43 * brace_weight + .37 * stretch, pose.mix)
	pose.perk = .42 * stretch - .43 * exhale
	for side in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var brace := .5 * (1.0 + s * beside)
		pose.turns["Shoulder_" + side] = Quaternion.from_euler(Vector3(.023 * breath, .065 * brace * swing, .063 * s * swing))
		pose.turns["Arm_" + side] = Quaternion(Vector3.RIGHT, .38 * brace * swing - .14 * (1 - brace) * swing) * Quaternion(Vector3.BACK, -(.899 - 1.80 * pose.sleeve_room) * s)
		pose.turns["Elbow_" + side] = Quaternion(Vector3.UP, -s * (.40 + .41 * (1 - brace) * swing))
		pose.turns["Wrist_" + side] = Quaternion(Vector3.RIGHT, .12 * recline - .42 * brace * swing)
		pose.turns["Thigh_" + side] = Quaternion(Vector3.LEFT, 1.49 * seated + .41 * swing) * Quaternion(Vector3.BACK, 0.067 * s)
		pose.turns["Knee_" + side] = Quaternion(Vector3.RIGHT, 0.02 + 1.47 * (1.0 - lift) + .25 * swing)
		pose.turns["Ankle_" + side] = Quaternion(Vector3.RIGHT, 0.32 * recline)
		pose.turns["Toe_" + side] = Quaternion(Vector3.LEFT, .09 * swing + .04 * recline)
		pose.fingers(side, s, .27 - .08 * recline + .018 * breath)
		if brace < .5:
			var arm: String = "Arm_" + side
			pose.turns[arm] = Quaternion(Vector3.BACK, .205 * s * stretch) * Quaternion(Vector3.LEFT, .91 * stretch) * pose.turns[arm]
			pose.turns["Elbow_" + side] *= Quaternion(Vector3.UP, -.59 * s * stretch)
			pose.turns["Wrist_" + side] *= Quaternion(Vector3.RIGHT, .27 * stretch)
	pose.sculpt(&"rest", weight, 1.0, beside < 0)
	pose.sculpt(&"stretch", weight, stretch, beside < 0)
	if brace_weight > 0:
		# Brace the pillow-side hand on one mattress patch during the
		# transfer, then take the weight off it before rolling back.
		var hand := "L" if beside > 0 else "R"
		# Only the bracing arm changes during the transfer. Keep the
		# torso, leg and free arm channels untouched.
		var shoulder := "Shoulder_" + hand
		var arm := "Arm_" + hand
		var elbow := "Elbow_" + hand
		var wrist := "Wrist_" + hand
		var clavicle := pose.turns[shoulder]
		var upper := pose.turns[arm]
		var lower := pose.turns[elbow]
		var palm_turn := pose.turns[wrist]
		var forward: Vector3 = spot.forward
		var patch := seat - forward * ((.348 + .122 * pose.sleeve_room) * pose.size)
		patch += Vector3.UP.cross(forward) * (.44 * beside)
		patch.y = spot.point.y + .025 * pose.size
		var palm: Vector3 = facing.to_local(patch)
		pose.turns[shoulder] *= Quaternion(Vector3.BACK, -(.135 + .34 * pose.sleeve_room) * beside)
		pose.grasp(hand, beside, palm, 1.27, Vector3(1.14, -.04, -.66), 0.0, .55)
		pose.fingers(hand, beside, lerpf(.27 - .08 * recline + .018 * breath, .096, brace_weight))
		pose.turns[shoulder] = clavicle.slerp(pose.turns[shoulder], brace_weight)
		pose.turns[arm] = upper.slerp(pose.turns[arm], brace_weight)
		pose.turns[elbow] = lower.slerp(pose.turns[elbow], brace_weight)
		pose.turns[wrist] = palm_turn.slerp(pose.turns[wrist], brace_weight)
