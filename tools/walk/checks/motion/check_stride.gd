## Dense, deterministic sampling. No course, camera or network required.
extends SceneTree

const Record := preload("res://tools/walk/motion/record/activity_record.gd")
const Roster := preload("res://game/main/player/character_roster.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Travel := preload("res://game/main/player/stride_speed.gd")
const PACES := [2.0, 6.0, 10.5, 15.0, Travel.MAX_RUN_SPEED, 22.0, 27.0]
const SIDES := ["L", "R"]
const PHASES := 240
const DT := 1.0 / 60.0

var gait := Gait.new()
var frame: Transform3D
var rig: Skeleton3D
var failed := false
var peaks := {}
var min_pad := INF
var walk_drift := 0.0
var pad_drift := 0.0
var velocity_jump := 0.0
var elbow_min := 180.0
var elbow_max := 0.0
var landing_reach := 0.0
var landing_flex := 180.0
var min_lift := INF
var max_lift := 0.0
var min_reach_bend := INF
var min_lean_gain := INF
var min_drive_gain := INF
var low := {}
var high := {}
var late_looks := 0
var turn_tail := 0.0
var stop_tail := 0.0
var peak_head := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var roster := Roster.discover()
	if roster.is_empty():
		printerr("Install the character roster first.")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	if args.has("--envelope") and not args.has("--out"):
		printerr("The cloth envelope needs an --out directory for Blender")
		quit(1)
		return
	if args.has("--out"):
		var index := args.find("--out") + 1
		if index >= args.size() or args[index].is_empty():
			printerr("Pass a capture folder after --out")
			quit(1)
			return
		if args.has("--envelope"):
			_envelope(roster, args[index])
			quit(1 if failed else 0)
			return
		_cruise(roster, args[index])
	for slug in roster:
		var model := Roster.instantiate(slug)
		root.add_child(model)
		gait = Gait.new()
		gait.bind(model)
		rig = gait.pose.rig
		frame = model.global_transform.affine_inverse() * rig.global_transform
		var campus := Vector2.ZERO
		for speed: float in PACES:
			var peaks_at_speed := _measure(slug, speed)
			if speed == 10.5:
				campus = peaks_at_speed
			elif speed == 22.0:
				var gain := peaks_at_speed - campus
				min_lean_gain = minf(min_lean_gain, gain.x)
				min_drive_gain = minf(min_drive_gain, gain.y)
				if gain.x < 8 or gain.y < 2:
					printerr(slug, " insufficient race lean or knee drive ", gain)
					failed = true
		_articulation(slug)
		_refocus()
		model.free()
	print("Pivot eye misses %d/%d. Head after pivot %.3f°, after stop %.3f°, peak %.3f°/tick" % [
			late_looks, roster.size() * 4, turn_tail, stop_tail, peak_head])
	failed = failed or late_looks > 0 or turn_tail > 2 or stop_tail > 2 or peak_head > 12
	print("Rigs ", roster.size(), ", samples per cycle ", PHASES)
	for speed: float in PACES:
		print(speed, " m/s   ", peaks[speed], "   hip range (m) ", low[speed], " to ", high[speed])
	print("Pad height min %.4f mm, support drift %.4f mm, velocity jump %.4f m/s" % [
			min_pad * 1000, pad_drift * 1000, velocity_jump])
	print("Walking heel and forefoot drift %.4f mm" % (walk_drift * 1000))
	print("Running elbow angle %.2f to %.2f degrees" % [elbow_min, elbow_max])
	print("Touchdown ankle lead at most %.1f cm, minimum knee flexion %.1f degrees" % [
			100 * landing_reach, landing_flex])
	print("Flight lift above takeoff %.1f to %.1f cm" % [min_lift * 100, max_lift * 100])
	print("At 22 m/s, minimum knee flexion at peak reach %.1f degrees" % min_reach_bend)
	print("From 10.5 to 22 m/s, minimum extra torso lean %.1f and thigh drive %.1f degrees" % [
			min_lean_gain, min_drive_gain])
	for speed: float in PACES:
		if speed >= 6:
			failed = failed or peaks[speed][0] >= 20 or high[speed] <= 0
	failed = failed or peaks[22.0][0] > 18.2
	failed = failed or min_pad < -.001 or pad_drift > .001 or walk_drift > .001 or velocity_jump > .35
	failed = failed or landing_reach > .16 or landing_flex < 10 or min_lift < .025
	failed = failed or elbow_min < 74 or elbow_max > 116
	quit(1 if failed else 0)


# A free-running clock can miss contact between two independently moving
# surfaces. Cross every footfall phase with both ends of the chest curve.
# These are static poses for BVH checks, not consecutive 60 Hz frames.
func _envelope(roster: PackedStringArray, folder: String) -> void:
	var track := Gait.Curves.BREATH
	var low_at := 0
	var high_at := 0
	for i in track.size():
		if track[i].x < track[low_at].x:
			low_at = i
		if track[i].x > track[high_at].x:
			high_at = i
	var record := Record.new()
	var paces := [10.5, 15.0, 18.0, 19.0, Travel.MAX_RUN_SPEED, 21.0, 22.0, 27.0]
	var total := 0
	for slug in roster:
		var model := Roster.instantiate(slug)
		root.add_child(model)
		var runner := Gait.new()
		runner.bind(model, slug)
		record.bind(model, runner.pose, slug, folder, true)
		for speed: float in paces:
			for sample: int in [low_at, high_at]:
				runner.reset()
				runner.speed = speed
				runner.update(Gait.BREATH_PERIOD * sample / (track.size() - 1), speed)
				var extreme := "low" if sample == low_at else "high"
				record.begin("%s%d" % [extreme, int(speed * 10)])
				for i in PHASES:
					runner.phase = float(i) / PHASES
					runner.update(.0, speed)
					record.capture(Transform3D.IDENTITY, {"speed": speed, "phase_step": runner.phase})
		total += record.count
		record.finish()
		model.free()
	failed = record.invalid or total != roster.size() * paces.size() * 2 * PHASES
	print("Breath and stride envelope ", total, " poses on ", roster.size(), " rigs")


# The phase sweep below measures a single ideal stride. Keep a second,
# uninterrupted take for cloth, including inertia from the preceding strides.
func _cruise(roster: PackedStringArray, folder: String) -> void:
	var record := Record.new()
	for slug in roster:
		var model := Roster.instantiate(slug)
		root.add_child(model)
		var runner := Gait.new()
		runner.bind(model, slug)
		record.bind(model, runner.pose, slug, folder, true)
		for speed: float in PACES:
			runner.reset()
			runner.speed = speed
			for i in 60:
				runner.update(DT, speed)
			record.begin("speed%d" % int(speed * 10))
			for i in 120:
				runner.update(DT, speed)
				var root_at := Transform3D(Basis.IDENTITY, Vector3.BACK * (speed * DT * i))
				record.capture(root_at, {"speed": speed, "phase_step": runner.phase,
					"lids": [runner.face.lids.x, runner.face.lids.y]})
		record.finish()
		model.free()
	record.report()
	for key in record.peaks:
		var angle: float = record.peaks[key][0]
		if angle >= 20.0 or (key == "speed220" and angle > 18.2):
			printerr("Steady rotation peak at ", key, " ", record.peaks[key])
			failed = true
	failed = failed or record.invalid or record.peaks.size() != PACES.size()


func _point(bone: StringName) -> Vector3:
	return frame * rig.get_bone_global_pose(rig.find_bone(bone)).origin


# Turn away from an idle glance on both sides. The eyes should acquire
# the new heading before halfway, then stay there as the trailing foot lands.
func _refocus() -> void:
	var facing := Node3D.new()
	for angle: float in [-.83, .83, -1.57, 1.57]:
		facing.rotation.y = 0
		gait.reset()
		gait.update(2.13 if angle < 0 else 6.30, 0)
		var sign_x := signf(angle)
		var opposed := gait.face.eyes.x * sign_x < -.5
		var acquired := false
		var last := gait.pose.head_frame().basis
		gait.turn.start(facing, angle)
		for tick in 58:
			var before := facing.rotation.y
			gait.turn.advance(facing, DT, true)
			var rate := angle_difference(before, facing.rotation.y) / DT
			gait.update(DT, 0, Callable(), 0, rate)
			var head := gait.pose.head_frame().basis
			var change := last.get_rotation_quaternion().angle_to(head.get_rotation_quaternion())
			peak_head = maxf(peak_head, rad_to_deg(change))
			last = head
			if gait.turn.running and gait.turn.phase < .35 and gait.face.eyes.x * sign_x > .15:
				acquired = true
			if not gait.turn.running:
				turn_tail = maxf(turn_tail, absf(rad_to_deg(atan2(head.z.x, head.z.z))))
		if not opposed or not acquired:
			late_looks += 1
	facing.free()
	# Stop as the idle clip would have looked aside on the global clock.
	gait.reset()
	gait.speed = Travel.WALK_SPEED
	gait.update(1.58, Travel.WALK_SPEED)
	for tick in 60:
		gait.update(DT, 0)
		var aim := gait.pose.head_frame().basis.z
		stop_tail = maxf(stop_tail, absf(rad_to_deg(atan2(aim.x, aim.z))))


func _articulation(slug: String) -> void:
	# At a quarter turn the left foot is behind and the left hand is in front.
	for speed: float in [2, 6, 10.5, Travel.MAX_RUN_SPEED, 22]:
		gait.speed = speed
		gait.phase = .25
		gait.update(0, speed)
		if _point("Ankle_L").z >= _point("Ankle_R").z or _point("Wrist_L").z <= _point("Wrist_R").z:
			printerr(slug, " arm and leg timing at ", speed)
			failed = true
	var channels := ["Hip", "Waist", "Spine", "Chest", "Neck", "Head", "Tail_Ctrl"]
	for side: String in SIDES:
		channels.append("Toe_" + side)
		channels.append("Shoulder_" + side)
		for joint in range(1, 4):
			channels.append("Ear_0%d_%s" % [joint, side])
	for joint in 5:
		channels.append("Sp_Hi_Tail0_B_%02d" % joint)
	var initial := gait.pose.turns.duplicate()
	for i in 24:
		gait.phase = i / 24.0
		gait.update(0, 22)
		for bone in channels.duplicate():
			if gait.pose.rest.has(bone) and initial[bone].angle_to(gait.pose.turns[bone]) > .01:
				channels.erase(bone)
	if not channels.is_empty():
		printerr(slug, " missing or static joints ", channels)
		failed = true


func _measure(slug: String, speed: float) -> Vector2:
	gait.speed = speed
	gait.phase = 0
	gait.update(DT, speed)
	var stride := speed * DT / gait.phase
	var size := gait.pose.size
	for side: String in SIDES:
		if speed >= 6:
			_contact(side, speed, stride, size)
		elif speed == 2:
			_walking_contact(side, stride, size)
	var ids := PackedInt32Array()
	for name in gait.pose.turns:
		var id := rig.find_bone(name)
		if id >= 0:
			ids.append(id)
	var last := PackedVector4Array()
	last.resize(ids.size())
	var profile := Vector2.ZERO
	var reach := { "L": -INF, "R": -INF }
	var bend := { "L": 0.0, "R": 0.0 }
	for i in PHASES:
		gait.phase = float(i) / PHASES
		gait.update(0, speed)
		var y := gait.pose.shift.y
		low[speed] = minf(low.get(speed, INF), y)
		high[speed] = maxf(high.get(speed, -INF), y)
		for j in ids.size():
			var q := rig.get_bone_pose_rotation(ids[j])
			last[j] = Vector4(q.x, q.y, q.z, q.w)
		if speed >= 6:
			if speed == 10.5 or speed == 22:
				var torso := _point("Neck") - _point("Hip")
				profile.x = maxf(profile.x, rad_to_deg(atan2(torso.z, torso.y)))
			for side: String in SIDES:
				var elbow := _point("Elbow_" + side)
				var angle := rad_to_deg((_point("Arm_" + side) - elbow).angle_to(_point("Wrist_" + side) - elbow))
				elbow_min = minf(elbow_min, angle)
				elbow_max = maxf(elbow_max, angle)
				min_pad = minf(min_pad, _pad(side, 0, size).y)
				# The lead knee can straighten in flight well before touchdown.
				if speed == 10.5 or speed == 22:
					var thigh := _point("Knee_" + side) - _point("Thigh_" + side)
					var shin := _point("Ankle_" + side) - _point("Knee_" + side)
					profile.y = maxf(profile.y, rad_to_deg(atan2(thigh.z, -thigh.y)))
					if thigh.z + shin.z > reach[side]:
						reach[side] = thigh.z + shin.z
						bend[side] = rad_to_deg(thigh.angle_to(shin))
		gait.update(DT, speed)
		for j in ids.size():
			var q := rig.get_bone_pose_rotation(ids[j])
			var angle := rad_to_deg(2.0 * acos(clampf(absf(last[j].dot(Vector4(q.x, q.y, q.z, q.w))), 0, 1)))
			if not is_finite(angle):
				failed = true
			if not peaks.has(speed) or angle > peaks[speed][0]:
				peaks[speed] = [angle, slug, rig.get_bone_name(ids[j]), i]
	if speed == 22:
		for side: String in SIDES:
			min_reach_bend = minf(min_reach_bend, bend[side])
			if bend[side] < 55:
				printerr(slug, " straight leading knee ", side, " at reach ", reach[side])
				failed = true
	return profile


func _pad(side: String, travel: float, size: float, heel := false) -> Vector3:
	var id := rig.find_bone(("Ankle_" if heel else "Toe_") + side)
	var joint := frame * rig.get_bone_global_pose(id)
	var rest := frame * rig.get_bone_global_rest(id)
	var offset := Vector3(0, -rest.origin.y, (-.04 if heel else .045) * size)
	return joint.origin + joint.basis * (rest.basis.inverse() * offset) + Vector3.BACK * travel


func _walking_contact(side: String, stride: float, size: float) -> void:
	var centre := .5 if side == "R" else 0.0
	gait.phase = centre
	gait.update(0, gait.speed)
	for heel: bool in [true, false]:
		var anchor := _pad(side, 0, size, heel)
		for i in range(1, 61):
			var step := (-.25 if heel else .25) * i / 60.0
			gait.phase = fposmod(centre + step, 1.0)
			gait.update(0, gait.speed)
			var at := _pad(side, step * stride, size, heel)
			walk_drift = maxf(walk_drift, at.distance_to(anchor))
		gait.phase = centre
		gait.update(0, gait.speed)


func _at(side: String, step: float, stride: float, size: float) -> Vector3:
	gait.phase = fposmod(step + (.5 if side == "R" else 0.0), 1.0)
	gait.update(0.0, gait.speed)
	return _pad(side, step * stride, size)


func _contact(side: String, speed: float, stride: float, size: float) -> void:
	var half := Gait.support(stride / size)
	var anchor := _at(side, 0, stride, size)
	_at(side, .25, stride, size)
	var apex := gait.pose.shift.y
	for sign_x: float in [-1.0, 1.0]:
		var phase := sign_x * half
		var h := .00002
		var at := _at(side, phase, stride, size)
		if sign_x < 0:
			var knee := _point("Knee_" + side)
			var ankle := _point("Ankle_" + side)
			var hip := _point("Thigh_" + side)
			landing_reach = maxf(landing_reach, ankle.z - hip.z)
			landing_flex = minf(landing_flex, rad_to_deg((knee - hip).angle_to(ankle - knee)))
		else:
			var lift := apex - gait.pose.shift.y
			min_lift = minf(min_lift, lift)
			max_lift = maxf(max_lift, lift)
		pad_drift = maxf(pad_drift, at.distance_to(anchor))
		var before := (at - _at(side, phase - h, stride, size)) / h
		var after := (_at(side, phase + h, stride, size) - at) / h
		velocity_jump = maxf(velocity_jump, before.distance_to(after) * speed / stride)
