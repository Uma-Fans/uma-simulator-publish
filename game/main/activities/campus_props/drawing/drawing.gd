## Register real writing surfaces, then solve the right hand for the same
## stroke the player sees. The controller owns approach and crossfades.
extends RefCounted

const Marks := preload("res://game/main/activities/campus_props/drawing/drawing_marks.gd")
const Pose := preload("res://game/main/animation/pose.gd")

const CUFF := &"Sp_El_Sleeve0_R_00"
const FOLD := &"Sp_El_Sleeve0_R_01"

var marks := Marks.new()
var tip: Vector3
var grip: Vector3
var _stance: Transform3D
var _center: Vector3
var _pose: Pose


static func covered(pose: Pose) -> bool:
	return pose.rest.has_all([CUFF, FOLD]) and pose.rest.Wrist_R.x - pose.rest[CUFF].x > .05


static func surfaces(host: MeshInstance3D) -> Array[Dictionary]:
	# Ignore the lamps, chalk tray, stool and rear easel legs. The slate
	# and stretched canvas are the frontmost broad faces of each frame.
	var board := host.mesh.resource_name.get_basename().ends_with("Chalkboard and tray")
	var toward := Vector3.LEFT if board else Vector3.BACK
	var faces := host.mesh.get_faces()
	var front := Plane()
	var bounds := AABB()
	for i in range(0, faces.size(), 3):
		var a := faces[i]
		var b := faces[i + 1]
		var c := faces[i + 2]
		var normal := (c - a).cross(b - a)
		if normal.dot(toward) < (3.0 if board else .43):
			continue
		var plane := Plane(normal.normalized(), a)
		if plane.d > front.d:
			front = plane
			bounds = AABB(a, Vector3.ZERO).expand(b).expand(c)
	if front.normal.is_zero_approx():
		return []
	var patches: Array[Dictionary] = []
	var center := bounds.get_center()
	if board:
		# Two blank strips either side of the radius formula. Keep clear
		# of the existing clock, daily schedule and calendar column too.
		center.y -= .32 * bounds.size.y
		for fraction: float in [-.173, .134]:
			var point := center + Vector3.BACK * bounds.size.z * fraction
			var spot := _patch(host, point, front.normal, true)
			spot.letter = fraction < 0
			patches.append(spot)
	else:
		# The miniature landscapes have several layers of relief. Use the
		# highest pigment layer within the canvas, including its tilt.
		center.x -= .21 * bounds.size.x if bounds.size.x > .9 else .32 * bounds.size.x
		center.y += .124
		var relief := 0.0
		for vertex in faces:
			if absf(vertex.x - center.x) < .115 and absf(vertex.y - center.y) < .115:
				relief = maxf(relief, front.distance_to(vertex))
		var point := front.project(center) + front.normal * relief
		patches.append(_patch(host, point, front.normal, false))
	return patches


static func _patch(host: MeshInstance3D, local: Vector3, outward: Vector3, board: bool) -> Dictionary:
	var normal := (host.global_basis.inverse().transposed() * outward).normalized()
	var point := host.to_global(local)
	var inward := -normal.slide(Vector3.UP).normalized()
	var left := Vector3.UP.cross(inward)
	# Work from the side of the easel, leaving the artist's stool in
	# place. Turn slightly towards the canvas and lead with the right foot.
	var stance := point - inward * (.439 if board else .396) + left * (.148 if board else .246)
	stance.y = host.global_position.y
	return {"kind": "chalk" if board else "paint", "point": point, "normal": normal,
			"forward": inward if board else (inward - .23 * left).normalized(),
			"stance": stance, "floor": stance.y}


func start(player: CharacterBody3D, spot: Dictionary) -> void:
	_stance = Transform3D(Basis.looking_at(-spot.forward), spot.stance)
	_center = _stance.affine_inverse() * Vector3(spot.point)
	marks.start(player, spot)


func sample(pose: Pose, time: float) -> void:
	_pose = pose
	tip = marks.position_at(time)
	var local := _stance.affine_inverse() * tip
	# A centred tangent keeps the wrist moving through stroke corners.
	# Re-sampling the same instant (costume switch or exit) has no lag state.
	var past := marks.position_at(time - .075)
	var next := marks.position_at(time + .075)
	var velocity := _stance.basis.inverse() * (next - past) / .15
	var shaft := marks.tool_offset()
	var lag := .018 if marks.board else .053
	var axis := (shaft + velocity * lag).normalized()
	var target := local - axis * shaft.length()
	grip = _stance * target
	var scale := pose.size
	var breath := sin(2.25 * time)
	var beat := Marks.phase(time)
	var pleased := smoothstep(6.6, 7.25, beat) * (1.0 - smoothstep(7.52, 8, beat))
	var follow := _stance.affine_inverse() * past
	if marks.board:
		# The hand follows every stroke. The torso and chin track the
		# overall line of writing, leaving the eyes to follow the tip.
		var center := _center
		if marks.letter:
			var lower := smoothstep(.36, 5.38, beat) - smoothstep(6.96, 8., beat)
			center.y += .052 - .103 * lower
			pleased = smoothstep(5.33, 6.13, beat) - smoothstep(6.93, 7.95, beat)
		follow = center.lerp(follow, .24 * (1. - pleased))
	var pressure := smoothstep(.04, .49 if marks.board else .44, velocity.length()) * (1.0 - pleased)
	var lean := lerpf(.265, .12, smoothstep(.875, 1.1, scale)) - .050 * pleased
	var across := follow.x + .15
	pose.motion = Pose.Motion.READ
	pose.effort = .23 + .14 * pressure - .08 * pleased
	pose.progress = beat / 8.0
	pose.shift = Vector3(.095 * follow.x, -.017 + .003 * breath, .034 - .011 * pleased) * scale
	pose.turns.Waist = Quaternion.from_euler(Vector3(lean * .66, .044, .017 - .089 * across))
	pose.turns.Spine = Quaternion.from_euler(Vector3(lean * .34, .059 + .28 * follow.x, .012 * breath))
	pose.turns.Chest = Quaternion(Vector3.RIGHT, .016 * breath)
	pose.turns.Shoulder_R = Quaternion.from_euler(Vector3(.044 * pressure, .027 * breath, .037 * pleased))
	_look(pose, follow, local, breath, pressure, pleased)
	for side in ["L", "R"]:
		var ankle: Vector3 = pose.rest["Ankle_" + side]
		ankle.z += (.038 if side == "R" else -.024) * scale
		pose.leg(side, ankle, Quaternion.IDENTITY)
	# The free hand drifts opposite the writing shoulder, then relaxes
	# toward the waist as the artist leans back to see the whole mark.
	var balance := Vector3(.199 - .078 * across, .969 + .008 * breath - .024 * pleased,
			.128 + .013 * breath - .021 * pleased)
	pose.grasp("L", 1, balance * scale, .48 + .09 * breath, Vector3(.99, -.5, -.69), .62, .24)
	pose.fingers("L", 1, .29 + .036 * breath - .07 * pleased)
	var pitch := clampf(.86 * (pose.rest.Arm_R.y - target.y) - .38, -.64, -.16)
	pitch -= .11 * velocity.y
	var inward := .18 + .18 * velocity.x
	# Raise the bent arm before reaching over the chalk tray. Reverse
	# the arc on cancellation even halfway through a low underline.
	var swing := sin(PI * pose.mix) if marks.board else 0.0
	var reach := target + Vector3(-.03, .118, -.165) * swing
	var pole := Vector3(.68 + pose.sleeve_room * .28, -.98, -.39)
	var hand := pose.grasp("R", -1, reach, pitch, pole, inward, .55)
	_hold(pose, hand.inverse() * axis, pressure)
	# On closed sleeves the visible tip extends past the entire hand.
	# Gather it behind the chalk, then carry it with the wrist.
	if covered(pose):
		var tuck := smoothstep(.0, .64, pose.mix)
		pose.gathers[CUFF] = lerpf(1., .37, tuck)
		pose.gathers[FOLD] = lerpf(1., .61, tuck)
		pose.offsets[CUFF] = (pose.rest.Wrist_R - pose.rest[CUFF]) * .60 * tuck
		pose.turns[CUFF] = pose.turns.Wrist_R


func _look(pose: Pose, follow: Vector3, point: Vector3, breath: float, pressure: float, pleased: float) -> void:
	# Let the head follow a little behind the tip. The eyes cover the
	# remaining angle in the final head frame, including torso lean.
	var eye := Vector3(0, .042, .077) * pose.size
	var focus := pose.head_frame().affine_inverse() * follow - eye
	var yaw := .72 * atan2(focus.x, focus.z)
	var tilt := clampf(-.71 * atan2(focus.y, focus.z), -.59, .52)
	pose.turns.Neck = Quaternion.from_euler(Vector3(.61 * tilt, .55 * yaw, -.021))
	pose.turns.Head = Quaternion.from_euler(Vector3(.39 * tilt, .45 * yaw, .021 * breath + .076 * pleased))
	var look := (pose.head_frame().affine_inverse() * point - eye).normalized()
	pose.attend(look.x * 3.1, look.y * 3.1, pose.mix)
	pose.grit = pose.mix * .31 * pressure
	pose.joy = pose.mix * (.20 + .43 * pleased)
	pose.shut = pose.mix * .24 * pleased
	pose.perk = .17 + .52 * pleased + .14 * pressure


func _hold(pose: Pose, axis: Vector3, pressure: float) -> void:
	var grip_point := pose.rest.Hand_Attach_R
	var size := pose.size
	# Oppose thumb and index to either side of the shaft. Keep the
	# middle pad underneath and the outer fingers clear of the surface.
	var up := Vector3.UP.slide(axis).normalized()
	var side := up.cross(axis)
	var pad := .015 - .002 * pressure
	var curl := .77 if marks.board else .55
	pose.fingers("R", -1, curl + .044 * pressure)
	if marks.board:
		pose.turns.Pinky_02_R = Quaternion(Vector3.BACK, 1.23)
		pose.turns.Ring_02_R = Quaternion(Vector3.BACK, 1.11)
	pose.pinch_pad("Index", grip_point + (.034 * axis + pad * up + .005 * side) * size,
			Vector3(-.68, .87, .54))
	pose.pinch_pad("Middle", grip_point + (.027 * axis - .008 * up - .012 * side) * size,
			Vector3(-.85, .36, -.18))
	pose.pinch_pad("Thumb", grip_point + (-.005 * axis - .011 * up + pad * side) * size,
			Vector3(.22, -.68, 1.0))


func tick(time: float, weight: float) -> void:
	if not _pose or not _pose.rig or weight <= 0.0:
		return
	var rig := _pose.rig
	var hand := rig.get_bone_global_pose(rig.find_bone("Hand_Attach_R"))
	marks.update(time, weight, rig.global_transform * hand.origin, tip - grip)


func reset() -> void:
	_pose = null
	marks.reset()
