## One model-space pose per character. Activities write the targets,
## then solve contact constraints before the final skeleton update.
extends RefCounted

const Edits := preload("res://game/main/animation/baked/activity_edits.tres")
const RigBinding := preload("res://game/main/animation/rig_binding.gd")

enum Support { CHAIR, NARROW_AISLE, BED, BIKE, TRAINER }
enum Motion { GROUND, JUMP, LEAP, SET, SWIM, CLIMB, BIKE, KICK, SIT, EAT, READ, REST }

const CUFFS := [&"Sp_El_Sleeve0_L_00", &"Sp_El_Sleeve0_R_00", &"Sp_El_Sleeve1_R_00"]
const RESET_BONES := [&"Hip", &"Waist", &"Spine", &"Chest", &"Neck", &"Head",
			&"Shoulder_L", &"Shoulder_R", &"Wrist_L", &"Wrist_R",
			&"Thumb_01_L", &"Thumb_02_L", &"Thumb_01_R", &"Thumb_02_R"]
const HEAD_CHAIN := [&"Hip", &"Waist", &"Spine", &"Chest", &"Neck", &"Head"]
const THIGH := [&"Thigh_L", &"Thigh_R"]
const KNEE := [&"Knee_L", &"Knee_R"]
const ANKLE := [&"Ankle_L", &"Ankle_R"]
const TOE := [&"Toe_L", &"Toe_R"]

var _binding := RigBinding.new()
var style := preload("res://game/main/animation/performance_style.gd").new()
var rig: Skeleton3D:
	get: return _binding.rig
var rest := _binding.rest
var facial_bones := _binding.facial_bones
var size: float:
	get: return _binding.size

# The sampler owns this frame's event clock. No activity reads a walking phase.
var motion := Motion.GROUND
var progress := 0.0
var effort := 0.0
var immersion := 0.0
var water_speed := 0.0
# The last applied contact plane, in facing space. Scratch samples for
# planning, or a second begin() during a crossfade, must not advance it.
var _planes: Dictionary[String, Vector3] = {}
var _pending_planes: Dictionary[String, Vector3] = {}
var impact := 0.0
# Positive when rising on the pedals, negative when taking a foot off.
var pedal_load := 0.0
var perk := 0.0
var resume_stride := false

# Activities supply facial targets in their own clocks. The face pass runs
# once after body blending, so a captured takeoff never freezes a blink.
var gaze := Vector2.ZERO
var grit := 0.0
var rival_turn := 0.0
var race_hold := 0.0
var tape_dip := 0.0
var arm_sweep := 0.0
var gesture_sweep := 0.0
var handle_reach := false
var joy := 0.0
var jaw := 0.0
var clench := 0.0
var shut := 0.0
var blink_guard := 0.0
var calm := 0.0
var features: Dictionary[StringName, Vector3] = {}
# Forefoot anchor offsets in model space, with contact weight in w.
var toe_pins: Dictionary[String, Vector4] = {}
var lateral := 0.0
var use_sculpts := true
var mix := 0.0
# A folded panel has a shorter projected length. Only cloth roots can
# gather. Bone scales on the body, equipment and contact chains stay fixed.
var gathers: Dictionary[StringName, float] = {}
var offsets: Dictionary[StringName, Vector3] = {}
var reference_events := {}
var clock := 0.0
var sleeve_room := 0.0
var wave_room := Vector3.ZERO
var rail_space := 0.0
var support_height := 0.0
var seat_back := Vector2.ZERO  # height and rear reach, relative to the occupant
var table_rest := Vector2.ZERO  # Additional palm height and setback for cuffs (metres).
var lap_height := Vector2(.14, .14)
var shift := Vector3.ZERO
var turns: Dictionary[StringName, Quaternion] = {}



func bind(model: Node3D) -> void:
	features.clear()
	_planes.clear()
	_pending_planes.clear()
	_binding.bind(model)


func begin() -> void:
	motion = Motion.GROUND
	if not use_sculpts:
		reference_events.clear()
	progress = 0.0
	effort = 0.0
	immersion = 0.0
	water_speed = 0.0
	_pending_planes.clear()
	support_height = 0.0
	seat_back = Vector2.ZERO
	impact = 0.0
	pedal_load = 0.0
	perk = 0.0
	gaze = Vector2.ZERO
	shut = 0.0
	blink_guard = 0.0
	grit = 0.0
	rival_turn = 0.0
	race_hold = 0.0
	tape_dip = 0.0
	arm_sweep = 0.0
	gesture_sweep = 0.0
	handle_reach = false
	joy = 0.0
	jaw = 0.0
	clench = 0.0
	calm = 0.0
	features.clear()
	resume_stride = false
	toe_pins.clear()
	lateral = 0.0
	turns.clear()
	gathers.clear()
	offsets.clear()
	mix = 0.0
	shift = Vector3.ZERO
	for cuff in CUFFS:
		if rest.has(cuff):
			turns[cuff] = Quaternion.IDENTITY
	# Explicitly release optional channels when leaving a clip.
	for bone in RESET_BONES:
		turns[bone] = Quaternion.IDENTITY


# The training mannequin has no face, ears or tail segments. These
# accents only layer onto channels present in the current full pose.
func perk_ear(side: String, base: float, tip: float) -> void:
	var root := "Ear_01_" + side
	var middle := "Ear_02_" + side
	if turns.has(root):
		turns[root] *= Quaternion(Vector3.RIGHT, base)
	if turns.has(middle):
		turns[middle] *= Quaternion(Vector3.RIGHT, tip)


func attend(horizontal: float, vertical: float, strength := 1.0) -> void:
	gaze = gaze.lerp(Vector2(horizontal, vertical).limit_length(), strength)


# Apply local Blender corrections before solving any dependent contacts.
# Reflection across the sagittal plane changes the sign of two axial components.
func sculpt(clip: StringName, phase: float, strength := 1.0, mirror := false) -> void:
	if not use_sculpts:
		reference_events[clip] = [phase, strength, mirror]
		return
	if strength <= 0 or not Edits.CLIPS.has(clip):
		return
	var tracks: Dictionary = Edits.CLIPS[clip]
	var loop := clip in Edits.LOOPS
	var last := 0
	var i := 0
	var previous := 0
	var following := 0
	var fraction := 0.0
	for name: StringName in tracks:
		var bone := name
		if mirror and (name.ends_with("_L") or name.ends_with("_R")):
			bone = String(name).left(-1) + ("L" if name.ends_with("_R") else "R")
		if not rest.has(bone):
			continue
		var keys: Array = tracks[name]
		if last != keys.size() - 1:
			last = keys.size() - 1
			var at := clampf(phase, 0, 1) * last
			i = mini(floori(at), last - 1)
			previous = posmod(i-1, last) if loop else maxi(0, i-1)
			following = posmod(i+2, last) if loop else mini(last, i+2)
			fraction = at - i
		var v: Vector3 = keys[i].cubic_interpolate(keys[i+1], keys[previous], keys[following], fraction)
		if mirror:
			v *= Vector3(1, -1, -1)
		if v.length_squared() > 1e-12:
			turns[bone] = turns.get(bone, Quaternion.IDENTITY) * Quaternion(v.normalized(), v.length()*strength)


func blend(from: Dictionary, origin: Vector3, amount: float) -> void:
	# Blend the union. A channel missing from either sample means rest there.
	for bone in turns:
		turns[bone] = from.get(bone, Quaternion.IDENTITY).slerp(turns[bone], amount)
	for bone in from:
		if not turns.has(bone):
			turns[bone] = from[bone].slerp(Quaternion.IDENTITY, amount)
	shift = origin.lerp(shift, amount)


func apply() -> void:
	var previous := _planes
	_planes = _pending_planes
	_pending_planes = previous
	_binding.apply(shift, turns, offsets, features, gathers)


# Reuse joint names across the field. Closing both hands used to build
# 24 bone keys per runner per pose sample.
const LEFT_FINGERS := [
	"Index_01_L", "Index_02_L", "Index_03_L",
	"Middle_01_L", "Middle_02_L", "Middle_03_L",
	"Ring_01_L", "Ring_02_L", "Ring_03_L",
	"Pinky_01_L", "Pinky_02_L", "Pinky_03_L",
]
const RIGHT_FINGERS := [
	"Index_01_R", "Index_02_R", "Index_03_R",
	"Middle_01_R", "Middle_02_R", "Middle_03_R",
	"Ring_01_R", "Ring_02_R", "Ring_03_R",
	"Pinky_01_R", "Pinky_02_R", "Pinky_03_R",
]


func fingers(side: String, sign_x: float, curl: float) -> void:
	var fold := Quaternion(Vector3.BACK, -sign_x * curl)
	for key in (LEFT_FINGERS if side == "L" else RIGHT_FINGERS):
		turns[key] = fold


# Place a right-hand distal joint in hand-local space. Keep a slight bend
# at full reach, and layer over the previous finger curl during pickup.
func pinch_pad(finger: String, pad: Vector3, pole: Vector3, amount := 1.0) -> void:
	var base := finger + "_01_R"
	var mid := finger + "_02_R"
	var tip := finger + "_03_R"
	if not rest.has(tip):
		return
	var first := rest[mid] - rest[base]
	var second := rest[tip] - rest[mid]
	var to := pad - rest[base]
	var axis := to.normalized()
	var total := first.length() + second.length()
	var length := clampf(to.length(), .68 * total, .916 * total)
	var upper := first_link(first.length(), second.length(), length, axis, pole.slide(axis).normalized())
	var joint := Quaternion(first.normalized(), upper.normalized())
	var lower := joint.inverse() * (axis * length - upper)
	turns[base] = turns[base].slerp(joint, amount)
	turns[mid] = turns[mid].slerp(Quaternion(second.normalized(), lower.normalized()), amount)
	if finger != "Thumb":
		turns[tip] = turns[tip].slerp(Quaternion(Vector3.BACK, .32), amount)


# The hinge travels with the boot. The pad underneath it must stay fixed.
func toe_anchor(side: String, ankle: Vector3, boot: Quaternion, bend: float) -> Vector3:
	var hinge: Vector3 = rest.get(TOE[0 if side == "L" else 1], ankle + Vector3(0, -.08, .08) * size)
	var pad := Vector3(0, -hinge.y, .045 * size)
	var sole := boot * Quaternion(Vector3.LEFT, bend)
	return hinge + pad - boot * (hinge - ankle) - sole * pad


# Crossfading joint rotations alone loses the contact point when the hip
# drops. Re-solve only planted legs after the final hip and boot are known.
func hold_feet(weight: float) -> void:
	if weight <= 0.0:
		return
	for side in toe_pins:
		var pin := toe_pins[side]
		if pin.w <= 0.0:
			continue
		var thigh := "Thigh_" + side
		var knee := "Knee_" + side
		var ankle := "Ankle_" + side
		var upper := turns.Hip * turns[thigh]
		var lower := upper * turns[knee]
		var boot := lower * turns[ankle]
		var toe: Quaternion = turns["Toe_" + side]
		var bend := -2.0 * atan2(toe.x, toe.w)
		var point := toe_anchor(side, rest[ankle], boot, bend) + Vector3(pin.x, pin.y, pin.z)
		var start := rest.Hip + shift + turns.Hip * (rest[thigh] - rest.Hip)
		var femur := upper * (rest[knee] - rest[thigh])
		var current := start + femur + lower * (rest[ankle] - rest[knee])
		var pole := femur.slide(start.direction_to(current))
		var target := current.lerp(point, pin.w * weight)
		_solve(thigh, knee, ankle, start, turns.Hip, target, boot, pole)


func leg(side: String, target: Vector3, pitch: Quaternion, spread := 0.0) -> void:
	var i := 0 if side == "L" else 1
	var thigh := rest[THIGH[i]]
	var pelvis := turns.Hip
	var origin := rest.Hip + shift + pelvis * (thigh - rest.Hip)
	_solve(THIGH[i], KNEE[i], ANKLE[i],
			origin, pelvis, target, pitch, Vector3(spread, 0.0, 1.0))


# The tip of a held prop needs the current head frame before the arm
# solve. Do not read a Skeleton3D still showing last tick's nod.
func head_frame() -> Transform3D:
	var origin := rest.Hip + shift
	var axes := Quaternion.IDENTITY
	var last := rest.Hip
	for bone: StringName in HEAD_CHAIN:
		origin += axes * (rest[bone] - last)
		axes *= turns[bone]
		last = rest[bone]
	return Transform3D(Basis(axes.normalized()), origin)


func grasp(side: String, sign_x: float, contact: Vector3, pitch := 0.0,
		pole := Vector3(.45, -1.0, -.65), inward := 0.0, align := 0.0) -> Quaternion:
	# Include all shoulder ancestors, even on rigs with intervening control bones.
	var origin := rest.Hip + shift
	var parent := Quaternion.IDENTITY
	var previous := rest.Hip
	for bone in ["Hip", "Waist", "Spine", "Chest", "Shoulder_" + side]:
		origin += parent * (rest[bone] - previous)
		parent *= turns[bone]
		previous = rest[bone]
	origin += parent * (rest["Arm_" + side] - previous)
	var hand := Quaternion(Vector3.RIGHT, pitch) * Quaternion(Vector3.UP, -sign_x * PI * 0.5)
	hand = Quaternion(Vector3.UP, -sign_x * inward) * hand
	var offset := rest["Hand_Attach_" + side] - rest["Wrist_" + side]
	var wrist := contact - hand * offset
	if motion == Motion.CLIMB:
		# Select a reachable patch of wall before extending the elbow.
		# Keep the wall normal and lateral grip coordinate exact.
		var span := rest["Arm_" + side].distance_to(rest["Elbow_" + side])
		span += rest["Elbow_" + side].distance_to(rest["Wrist_" + side])
		var across := (wrist - origin).slide(Vector3.UP).length_squared()
		var high := origin.y + sqrt(maxf(0, pow(span - .018 * size, 2) - across))
		var gap := high - wrist.y
		var slip := .5 * (gap - sqrt(gap * gap + .0004))
		wrist.y += slip
		contact.y += slip
	if align > 0:
		# A target pitch alone can break the wrist as a deep bowl or a
		# higher stool changes the forearm angle. Predict the elbow, steer
		# the metacarpals towards the forearm and re-solve at fixed contact.
		var a := rest["Arm_" + side].distance_to(rest["Elbow_" + side])
		var b := rest["Elbow_" + side].distance_to(rest["Wrist_" + side])
		var span := clampf(origin.distance_to(wrist), absf(a - b) + .001, a + b - .001)
		var axis := origin.direction_to(wrist)
		var bend := Vector3(sign_x * pole.x, pole.y, pole.z).slide(axis).normalized()
		var lower := axis * span - first_link(a, b, span, axis, bend)
		var forward := hand * Vector3(sign_x, 0, 0)
		if motion == Motion.SWIM or motion == Motion.CLIMB or motion == Motion.REST:
			# A planted hand follows its actual middle metacarpal. The
			# practice rig has only a palm socket and no finger chains.
			var middle: Vector3 = rest.get("Middle_01_" + side, rest["Hand_Attach_" + side])
			forward = hand * rest["Wrist_" + side].direction_to(middle)
		lower = lower.normalized()
		var swing := Quaternion(forward, lower)
		if motion == Motion.CLIMB and impact < .50:
			# Rotate in the wall plane to preserve every digit's depth.
			# The signed sine fades through zero for an end-on forearm,
			# unlike a projected atan2 which can jump at the pole.
			var outward := Vector3.BACK
			var projection := forward.slide(outward).length() * lower.slide(outward).length()
			var roll := forward.cross(lower).z / maxf(.24, projection)
			swing = Quaternion(outward, clampf(roll, -.7, .7)).slerp(swing, smoothstep(.0, .50, impact))
		hand = Quaternion.IDENTITY.slerp(swing, align) * hand
		wrist = contact - hand * offset
	_solve("Arm_" + side, "Elbow_" + side, "Wrist_" + side, origin, parent,
			wrist, hand, Vector3(sign_x * pole.x, pole.y, pole.z),
			side == "R" and motion in [Motion.READ, Motion.SIT, Motion.EAT])
	fingers(side, sign_x, 1.07)
	return hand


static func first_link(a: float, b: float, reach: float, axis: Vector3, plane: Vector3) -> Vector3:
	var along := (a * a - b * b + reach * reach) / (2.0 * reach)
	return axis * along + plane * sqrt(maxf(0.0, a * a - along * along))


# Solve two links in a plane defined by the goal and preferred bend direction.
# Clamp just inside full extension to avoid unstable knee/elbow flips.
func _solve(root: StringName, middle: StringName, end: StringName, origin: Vector3, parent: Quaternion,
		target: Vector3, orientation: Quaternion, pole: Vector3, hinge := false) -> void:
	var first := rest[middle] - rest[root]
	var second := rest[end] - rest[middle]
	var a := first.length()
	var b := second.length()
	var axis := origin.direction_to(target)
	var reach := clampf(target.distance_to(origin), absf(a - b) + 0.001, a + b - 0.001)
	var boarding := motion == Motion.BIKE and mix < 1.0 and root.begins_with("Arm")
	if boarding or motion == Motion.SWIM or (motion == Motion.CLIMB and (root.begins_with("Thigh") or impact > 0.0)):
		# A foot unweights on the wall, or a palm leaves the coping.
		# Join full extension tangentially instead of locking the joint.
		var radius := size * (.053 if root.begins_with("Arm") else .029)
		if boarding:
			radius *= 1.0 - smoothstep(.79, 1.0, mix)
		var beyond := target.distance_to(origin) - (a + b - radius)
		if beyond > 0.0:
			reach = minf(reach, a + b - radius * radius / (radius + beyond))
	var plane := pole.slide(axis).normalized()
	if (motion == Motion.SWIM or motion == Motion.CLIMB) and root.begins_with("Arm"):
		plane = _contact_plane(root, axis, pole)
	var upper := first_link(a, b, reach, axis, plane)
	var lower := axis * reach - upper
	var first_turn := Quaternion(first.normalized(), upper.normalized())
	var second_turn := Quaternion(second.normalized(), lower.normalized())
	if hinge:
		# Transport the upper-arm frame through the elbow. A separate
		# shortest arc from the T pose flips as the hand crosses the chest.
		var bend := Quaternion(upper.normalized(), lower.normalized())
		second_turn = bend * first_turn * Quaternion(second.normalized(), first.normalized())
	turns[root] = parent.inverse() * first_turn
	turns[middle] = first_turn.inverse() * second_turn
	turns[end] = second_turn.inverse() * orientation


# Project the old bend into the new shoulder-wrist plane, then steer it
# towards the anatomical pole. As the pole crosses the axis its projection
# has no meaningful sign. Keep the transported plane through that cone.
func _contact_plane(root: String, axis: Vector3, pole: Vector3) -> Vector3:
	var projected := pole.normalized().slide(axis)
	var old := _planes.get(root, Vector3.ZERO) as Vector3
	var carried := old.slide(axis).normalized()
	if carried.is_zero_approx():
		carried = (Vector3.RIGHT if root.ends_with("_L") else Vector3.LEFT).slide(axis).normalized()
		if carried.is_zero_approx():
			carried = Vector3.DOWN.slide(axis).normalized()
	var weight := smoothstep(.07, .28, projected.length())
	if weight > 0.0:
		var turn := carried.signed_angle_to(projected.normalized(), axis)
		if not old.is_zero_approx():
			turn = clampf(turn, -.21, .21)
		carried = carried.rotated(axis, weight * turn)
	_pending_planes[root] = carried
	return carried
