## Reversible diagonal steps. A planted hand and opposite boot stay on
## their own rungs as the body travels between them, even while reversing.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const Tower := preload("res://game/main/activities/climbing/diving_tower.gd")

var step := 0.0
var transfer := 0.0
var sidestep := 0.0
var gap := .32
var height := Tower.DECK


static func support(n: int) -> float:
	return Tower.DECK if n < 0 else Tower.rung(n) + Tower.RADIUS


static func root_height(progress: float) -> float:
	var lower := floori(progress)
	return lerpf(support(lower - 1), support(lower), progress - lower) + .008


static func side_travel(t: float) -> float:
	# Keep weight on the low boot until the leading foot clears the upright.
	return .59 * smoothstep(.22, .59, t) + (Tower.SIDE_OFFSET - .59) * smoothstep(.58, 1., t)


func sample(pose: Pose) -> void:
	var n := floori(step)
	var t := step - n
	var reach := smoothstep(0., 1., t)
	var swing := sin(PI * reach)
	var side := 1.0 if n % 2 == 0 else -1.0
	var sway := side * swing
	var press := sin(PI * transfer)
	var lean := sin(PI * sidestep)
	pose.motion = Pose.Motion.CLIMB
	pose.progress = fposmod(step * .5, 1.)
	pose.effort = swing
	pose.lateral = sway
	pose.impact = press
	pose.shift = Vector3(.028 * sway + .045 * lean, -.107 - .064 * press, .035 + .066 * press) * pose.size
	pose.turns.Hip = Quaternion.from_euler(Vector3(.054, .10 * sway, -.044 * sway))
	pose.turns.Waist = Quaternion.from_euler(Vector3(.086 + .21 * press, -.09 * sway, .026 * sway))
	pose.turns.Spine = Quaternion.from_euler(Vector3(.064 + .16 * press, -.09 * sway, .024 * sway))
	pose.turns.Chest = Quaternion.from_euler(Vector3(.054, -.04 * sway, .04 * sway))
	pose.turns.Neck = Quaternion.from_euler(Vector3(-.21, .074 * sway, 0))
	pose.turns.Head = Quaternion.from_euler(Vector3(-.20 + .06 * press, .05 * sway + .48 * lean, 0))
	pose.attend(.2 * sway + .62 * lean, .58 - press - .65 * lean, pose.mix)
	pose.sculpt(&"climb", pose.progress, 1.0 - press)
	pose.sculpt(&"mantle", transfer, press)
	# At the splice the higher hold sits 1.458 m above the low foot.
	# Allow another 17 cm for crouch and forward reach. Use a fixed offset
	# per rig so planted hands never change rungs partway through a step.
	var arm_reach := pose.rest.Arm_L.y + pose.rest.Arm_L.distance_to(pose.rest.Elbow_L)
	arm_reach += pose.rest.Elbow_L.distance_to(pose.rest.Wrist_L)
	var hold := n + (4 if arm_reach >= 1.63 else 3)
	for i in 2:
		var limb := "L" if i == 0 else "R"
		var sign_x := 1.0 if i == 0 else -1.0
		var moving_hand := i == n % 2
		var hand := _grip(hold, sign_x, pose.size)
		var sole := support(n)
		if moving_hand:
			hand = _grip(hold - 1, sign_x, pose.size).lerp(_grip(hold + 1, sign_x, pose.size), reach)
			hand.z -= .064 * swing
		else:
			sole = lerpf(support(n - 1), support(n + 1), reach)
		if sidestep > 0.:
			# Move the left hand to the upright first. The trailing hand
			# follows while the left boot takes the character's weight.
			var grip := smoothstep(.0, .26, sidestep) if i == 0 else smoothstep(.26, .56, sidestep)
			hand.x = lerpf(hand.x, Tower.HALF - .027, grip) - side_travel(sidestep)
		hand.y -= height
		hand.z += gap
		pose.grasp(limb, sign_x, hand, -.52, Vector3(.84, -.76, -.49), .04, .48)
		# Curl the fingers under the bar. The training rig has palm sockets
		# but no articulated fingers.
		if pose.rest.has("Index_01_" + limb):
			for digit in ["Index", "Middle", "Ring", "Pinky"]:
				pose.turns[digit + "_01_" + limb] = Quaternion(Vector3.BACK, sign_x * .63)
				pose.turns[digit + "_02_" + limb] = Quaternion(Vector3.BACK, sign_x * .86)
				pose.turns[digit + "_03_" + limb] = Quaternion(Vector3.BACK, sign_x * .49)
		_boot(pose, limb, sign_x, sole, 0.0 if moving_hand else swing)


func _grip(index: int, sign_x: float, size: float) -> Vector3:
	if index < Tower.RUNG_COUNT:
		return Vector3(sign_x * .174 * size, Tower.rung(index) + .008, -.016)
	# Above the last rung the hands move to the two vertical extensions.
	var y := minf(8.90, Tower.rung(Tower.RUNG_COUNT - 1) + (index - Tower.RUNG_COUNT + 1) * .279)
	return Vector3(sign_x * (Tower.HALF - .028), y, -.011)


func _boot(pose: Pose, limb: String, sign_x: float, sole: float, lift: float) -> void:
	var lead := limb == "R"
	var plant := smoothstep(.10 if lead else .36, .58 if lead else .96, transfer)
	var rocker := .24 * (1. - plant)
	var shoe := Quaternion(Vector3.RIGHT, rocker)
	var ankle := pose.rest["Ankle_" + limb]
	var toe := pose.rest["Toe_" + limb]
	var contact := toe - ankle + Vector3(0, -toe.y, .04 * pose.size)
	var target := Vector3(sign_x * .116 * pose.size, sole - height + .064 * lift, gap - .094 * lift)
	target.y = lerpf(target.y, Tower.TOP - height, plant) + .092 * sin(PI * plant)
	target.z += (.31 if lead else .52) * plant
	if sidestep > 0.:
		# Facing +X, the left foot steps around the pole onto the slab.
		var land := smoothstep(.34, .70, sidestep) if lead else smoothstep(.0, .40, sidestep)
		var swing := sin(PI * land)
		target.x = lerpf(target.x, .82 if lead else .62, land) - side_travel(sidestep)
		target.x = lerpf(target.x, sign_x * .116 * pose.size, smoothstep(.67, .96, sidestep))
		target.y = lerpf(target.y, Tower.MIDDLE - height, land) + .16 * swing
		target.z = lerpf(gap, .13, land) - .24 * swing
		shoe = shoe.slerp(Quaternion.IDENTITY, land)
	pose.leg(limb, target - shoe * contact, shoe, sign_x * .80)
