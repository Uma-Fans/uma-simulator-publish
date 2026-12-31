## Upper-body actions ride the existing support pose. No gesture takes
## ownership of a character's travel, collision, object or input state.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
enum Kind { NONE, DOOR, GREET, DRY, DUST, NOTICE, PEER }
const REACH_RATE := 17.0  # radians per second

var kind := Kind.NONE
var hand := "R"
var progress := 0.0
var _facing: Node3D
var _target: Node3D
var _offset := Vector3.ZERO
var _goal := Vector3.ZERO
var _duration := 0.0
var _pull := false
var _previous := {}


func reset() -> void:
	kind = Kind.NONE
	progress = 0.0
	_facing = null
	_target = null
	_previous.clear()


func _start(event: Kind, seconds: float) -> void:
	kind = event
	progress = 0.0
	_duration = seconds


func reach(facing: Node3D, leaf: Node3D, latch: Vector3, pull: bool, stepping := false) -> void:
	# Give a pull step time to clear the arc while tracking the same latch.
	_start(Kind.DOOR, .82 if stepping else .60)
	_facing = facing
	_target = leaf
	_offset = latch
	_pull = pull
	_goal = facing.to_local(leaf.to_global(_offset))
	hand = "L" if _goal.x > 0 else "R"


func greet(facing: Node3D, friend: Node3D, reply := false) -> void:
	_start(Kind.GREET, 1.18 if reply else 1.06)
	_facing = facing
	_target = friend
	_offset = Vector3.ZERO
	_goal = facing.to_local(friend.global_position)
	hand = "L" if _goal.x > .08 else "R"
	if reply:
		progress = -.095


func notice(facing: Node3D, passer: Node3D, peer := false, reply := false) -> void:
	if kind != Kind.NONE and (peer or kind != Kind.PEER):
		return
	_start(Kind.PEER if peer else Kind.NOTICE, .96 if peer else 1.26)
	if reply:
		progress = -.115
	_facing = facing
	_target = passer
	_offset = Vector3.ZERO
	_goal = facing.to_local(passer.global_position)
	hand = "L" if _goal.x > 0 else "R"


func settle(wet: bool) -> void:
	_start(Kind.DRY if wet else Kind.DUST, .79 if wet else .89)


func sample(p: Pose, delta: float, speed: float) -> void:
	if kind == Kind.NONE:
		return
	progress += delta / _duration
	if progress < 0:
		return
	if progress >= 1.0 or p.mix > 0.0:
		_release(p, delta)
		return
	if kind in [Kind.DOOR, Kind.GREET, Kind.NOTICE, Kind.PEER]:
		if is_instance_valid(_facing) and is_instance_valid(_target):
			var aim := _facing.to_local(_target.to_global(_offset))
			# Release the handle when the shoulder passes it. Tracking
			# through a reversal would twist the free elbow into the hip.
			if kind == Kind.DOOR and speed > .1 and aim.z < -.12:
				_release(p, delta)
				return
			var tracking := 3.9 if kind == Kind.DOOR else 11.0
			_goal = _goal.move_toward(aim, tracking * delta)
	var u := progress
	var sign_x := 1.0 if hand == "L" else -1.0
	var ground := p.turns.duplicate()
	var amount := 1.0 - smoothstep(2.3, 6, speed)
	match kind:
		Kind.DOOR:
			p.handle_reach = true
			_door(p, u, sign_x, speed)
			amount *= _pulse(u, .0, .33, .56, 1.0)
			# Fold a loose wrist bow back toward the cuff as the palm
			# meets the panel. Keep the solved hand target unchanged.
			var bow := StringName("Sp_Ao_Ribbon0_" + hand + "_00")
			if p.rest.has(bow) and p.rest[bow].distance_to(p.rest["Wrist_" + hand]) < .12 * p.size:
				p.gathers[bow] = 1.0 - .37 * amount
				p.offsets[bow] = Vector3(-.018 * sign_x, 0, 0) * amount
		Kind.GREET:
			_wave(p, u, sign_x)
			# Spot the friend before the hand comes up. Open on the call
			# and close into a smile while the wrist finishes its wave.
			p.attend(_goal.x * 1.43, .054, _pulse(u, 0, .135, .68, 1.) * amount)
			amount *= _pulse(u, .0, .32, .68, 1.0)
			p.joy *= amount
			p.jaw = (.077 + (.215 + .042 * p.style.energy) * _pulse(u, .15, .32, .38, .57)) * p.joy
			p.shut = (.21 + .09 * p.style.energy) * _pulse(u, .24, .41, .43, .66) * p.joy
		Kind.NOTICE, Kind.PEER:
			# Keep both arms, the torso and the route independent.
			var glance := _pulse(u, .0, .205, .54, 1.0)
			var yaw := clampf(atan2(_goal.x, maxf(.27, _goal.z)), -1.12, 1.12)
			var lift := clampf(_goal.y * .19, -.12, .12)
			p.turns.Neck *= Quaternion.from_euler(Vector3(-.48 * lift, .29 * yaw, -.034 * sign_x))
			p.turns.Head *= Quaternion.from_euler(Vector3(-.52 * lift, .33 * yaw, -.027 * sign_x))
			p.perk_ear(hand, .205 + .055 * p.style.energy, .11 + .082 * sin(TAU * 1.87 * u))
			p.attend(.92 * yaw, lift, _pulse(u, 0, .093, .55, .87))
			if kind == Kind.PEER:
				var nod := _pulse(u, .14, .35, .40, .72) * (1. + .11 * p.style.poise)
				p.turns.Neck *= Quaternion(Vector3.RIGHT, .075 * nod)
				p.turns.Head *= Quaternion(Vector3.RIGHT, .083 * nod)
				p.joy = (.50 + .053 * p.style.energy) * glance
			else:
				p.joy = (.18 + .051 * p.style.energy) * glance
			amount = glance
		Kind.DRY, Kind.DUST:
			_settle(p, u, kind == Kind.DRY)
			amount *= _pulse(u, .0, .26, .60, 1.0)
	if kind in [Kind.DOOR, Kind.GREET, Kind.PEER, Kind.NOTICE]:
		# Give a side lock room before the cheek or sleeve reaches it.
		p.gesture_sweep = smoothstep(.01, .55, amount)
	if kind == Kind.DOOR:
		p.attend(_goal.x * 1.43, -.71, amount)
	# Damp a sudden reversal of the panel, rapid repeated E presses or a
	# target passing behind the shoulder. Never filter either leg.
	for bone in p.turns:
		var before: Quaternion = ground.get(bone, Quaternion.IDENTITY)
		if before == p.turns[bone] and not _previous.has(bone):
			continue
		var q := before.slerp(p.turns[bone], amount)
		if bone == "Arm_" + hand and kind in [Kind.DOOR, Kind.GREET]:
			# A curved recovery around the skirt. No offset at full grasp.
			q = Quaternion(Vector3.BACK, sign_x * .156 * 4 * amount * (1 - amount)) * q
			if kind == Kind.GREET and p.wave_room != Vector3.ZERO:
				q = Quaternion.from_euler(p.wave_room * Vector3(1, sign_x, sign_x) * amount) * q
		elif kind == Kind.DOOR and bone in [&"Arm_L", &"Arm_R"]:
			q = Quaternion(Vector3.BACK, -sign_x * .085 * 4 * amount * (1 - amount)) * q
		if _previous.has(bone):
			var last: Quaternion = _previous[bone]
			var distance := last.angle_to(q)
			if distance > .0001:
				q = last.slerp(q, minf(1, REACH_RATE * delta / distance))
		_previous[bone] = q
		p.turns[bone] = q


# A captured takeoff already includes the gesture. Do not wave twice
# over that blend. Keep following the changed joints until the incoming
# pose has taken over, even if its leg transition finishes first.
func _release(p: Pose, delta: float) -> void:
	progress = 1.0
	var settled := p.mix <= 0.0 or p.mix >= 1.0
	for bone in _previous:
		var last: Quaternion = _previous[bone]
		var goal: Quaternion = p.turns.get(bone, Quaternion.IDENTITY)
		var distance := last.angle_to(goal)
		if distance > REACH_RATE * delta and distance > .0001:
			goal = last.slerp(goal, REACH_RATE * delta / distance)
			p.turns[bone] = goal
			settled = false
		_previous[bone] = goal
	if settled:
		reset()


static func _pulse(u: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, u) * (1.0 - smoothstep(c, d, u))


func _door(p: Pose, u: float, s: float, speed: float) -> void:
	var yaw := clampf(atan2(_goal.x, maxf(.18, _goal.z)), -.89, .89)
	var drive := _pulse(u, .10, .37, .45, .90)
	var pull := smoothstep(.52, .86, u) if _pull else 0.0
	var lean := (.098 + .135 * (1.0 - smoothstep(.87, .96, p.size))) * drive - .126 * pull
	p.turns.Spine *= Quaternion.from_euler(Vector3(lean * .62, .13 * yaw - .09 * s, .018 * s))
	p.turns.Chest *= Quaternion.from_euler(Vector3(lean * .38, .16 * yaw - .086 * s, 0))
	p.turns.Neck *= Quaternion.from_euler(Vector3(.104, .35 * yaw + .11 * s, 0))
	p.turns.Head *= Quaternion.from_euler(Vector3(.135, .24 * yaw + .06 * s, .026 * s))
	p.turns["Shoulder_" + hand] *= Quaternion.from_euler(Vector3(0, -s * (.12 + .24 * drive), .042 * s))
	p.sculpt(&"door", u, 1.0, s > 0)
	# Counter the reach with the free arm as it passes the walking knee.
	# A voluminous hem needs more room when swapping hands mid-stride.
	var other := "Arm_L" if s < 0 else "Arm_R"
	var space := lerpf(.157, .028 + .23 * p.sleeve_room, smoothstep(.1, 1.7, speed))
	p.turns[other] = Quaternion(Vector3.BACK, -s * space) * p.turns[other]
	# Long-range toggles point at the handle. Close reaches meet the
	# actual moving patch. Compress the return once the latch is released.
	var aim := _goal / p.size
	aim.x = s * clampf(s * aim.x, -.06, .60)
	aim.y = clampf(aim.y, .89, 1.64)
	aim.z = clampf(aim.z, .27, .74) - .09 * pull
	# Let the forearm lead the palm as the latch crosses the chest.
	# Keep the actual attachment fixed while pivoting the wrist about it.
	var pole := Vector3(.86, -.86, -.48)
	p.grasp(hand, s, aim * p.size, .15 - .32 * drive, pole, .0, .79)
	p.fingers(hand, s, .29 + (.70 if _pull else .22) * drive)


func _wave(p: Pose, u: float, s: float) -> void:
	var yaw := clampf(atan2(_goal.x, maxf(.16, _goal.z)), -.94, .94)
	var nod := _pulse(u, 0, .235, .25, .48) * (1.0 + .17 * p.style.poise)
	var beat := TAU * (u - .305) * (4.18 + .45 * p.style.energy)
	var wave := _pulse(u, .17, .34, .62, .78) * (1.0 + .24 * p.style.energy)
	var flick := sin(beat) * wave * (1. + .12 * p.style.energy)
	var follow := sin(beat - .63) * wave
	p.turns.Spine *= Quaternion.from_euler(Vector3(.085 * nod, .18 * yaw, .025 * s))
	p.turns.Chest *= Quaternion.from_euler(Vector3(.036 * nod, .20 * yaw, .014 * s))
	p.turns.Neck *= Quaternion.from_euler(Vector3(.097 * nod - .034, .37 * yaw, -.042 * s))
	p.turns.Head *= Quaternion.from_euler(Vector3(.061 * nod - .019, .23 * yaw, -.048 * s))
	p.turns["Shoulder_" + hand] = Quaternion.from_euler(Vector3(0, -.16 * s, .158 * s))
	var other := "Arm_L" if s < 0 else "Arm_R"
	var balance := .183 + .16 * p.sleeve_room + .067 * smoothstep(.47, .89, absf(yaw))
	p.turns[other] = Quaternion(Vector3.BACK, -balance * s) * p.turns[other]
	# Open the elbow with the wider sweep and keep it out through
	# the return so a long side lock clears the forearm.
	var room := .092 * maxf(0., p.style.energy) * _pulse(u, .24, .48, .76, 1.)
	var upper := Quaternion(Vector3.RIGHT * s, Vector3((.62 + room) * s, -.61, .49 - .45 * room).normalized())
	var lower := Quaternion(Vector3.RIGHT * s, Vector3(s * (.055 + .19 * flick + room), .88, .39).normalized())
	p.turns["Arm_" + hand] = upper
	p.turns["Elbow_" + hand] = upper.inverse() * lower
	p.turns["Wrist_" + hand] = Quaternion.from_euler(Vector3(.21, .174 * s, -.14 * s * follow))
	# Keep the palm open. Let the outer digits trail the forearm
	# reversal with a soft crease in the middle phalanges.
	p.fingers(hand, s, .073 + .029 * follow)
	p.turns["Index_01_" + hand] *= Quaternion(Vector3.UP, .095 * s)
	p.turns["Ring_01_" + hand] *= Quaternion(Vector3.UP, -.062 * s)
	p.turns["Pinky_01_" + hand] *= Quaternion(Vector3.UP, -.153 * s)
	p.turns["Ring_02_" + hand] *= Quaternion(Vector3.BACK, -.063 * s)
	p.turns["Pinky_02_" + hand] *= Quaternion(Vector3.BACK, -(.128 + .038 * follow) * s)
	p.turns.Tail_Ctrl *= Quaternion(Vector3.BACK, .080 * s * _pulse(u, .25, .52, .58, .94))
	for ear in ["L", "R"]:
		var lead := .047 if ear == hand else 0.0
		var perk := _pulse(u + lead, 0, .21, .45, .84)
		p.perk_ear(ear, .176 * perk, .084 * perk + .056 * flick)
	p.joy = minf(1., .84 + .048 * p.style.energy + .14 * nod)
	p.sculpt(&"wave", u, 1.0, s > 0)


func _settle(p: Pose, u: float, wet: bool) -> void:
	var release := _pulse(u, 0, .16, .20, .72)
	var shake := sin(TAU * u * 2.8) * _pulse(u, .10, .32, .54, .91)
	p.turns.Spine *= Quaternion(Vector3.RIGHT, .086 * release)
	p.turns.Chest *= Quaternion.from_euler(Vector3(.063 * release, .056 * shake, -.019 * shake))
	p.turns.Neck *= Quaternion.from_euler(Vector3(.08 * release, .14 * shake if wet else 0.0, .06 * shake))
	p.turns.Head *= Quaternion.from_euler(Vector3(.044 * release, .091 * shake if wet else 0.0, .037 * shake))
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var brush := sin(TAU * u * 2.85 + .8 * s) * .5 + .5
		p.turns["Shoulder_" + side] *= Quaternion(Vector3.BACK, .073 * s * release)
		p.turns["Arm_" + side] = Quaternion(Vector3.BACK, s * (.095 + .074 * brush)) * p.turns["Arm_" + side]
		p.turns["Arm_" + side] = Quaternion(Vector3.RIGHT, -.177 if wet else -.44) * p.turns["Arm_" + side]
		p.turns["Elbow_" + side] *= Quaternion(Vector3.UP, -s * (.44 if wet else .64) * brush)
		p.turns["Wrist_" + side] *= Quaternion.from_euler(Vector3(.13 * shake, s * (.13 - .37 * brush), .18 * s * shake))
		p.turns["Ear_02_" + side] *= Quaternion(Vector3.RIGHT, .114 * s * shake)
	p.turns.Tail_Ctrl *= Quaternion(Vector3.UP, -.126 * shake)
	p.sculpt(&"dry" if wet else &"dust", u)
