## Read the actual posed pads and facial markers. --out exports the same
## 60 Hz tracks, including translation channels, to the Blender checks.
extends SceneTree

const Record := preload("res://tools/walk/motion/record/activity_record.gd")
const Roster := preload("res://game/main/player/character_roster.gd")
const Passive := preload("res://game/main/animation/chains/secondary_motion.gd")
const Travel := preload("res://game/main/player/stride_speed.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const DT := 1.0 / 60
var gait := Gait.new()
var record := Record.new()
var facing := Node3D.new()
var friend := Node3D.new()
var frame: Transform3D
var slug: String
var failed := 0
var checks := 0
var slip := 0.0
var lowest := INF
var least_lift := INF
var pad_frames := 0
var wrist_spread := 0.0
var elbow_spread := 0.0
var stops := 0
var wave_bend := 0.0
var eye_lead := 90
var signatures := {}
var minima := Vector3.INF
var maxima := -Vector3.INF


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", slug, " ", text)


func _run() -> void:
	root.add_child(facing)
	root.add_child(friend)
	var args := OS.get_cmdline_user_args()
	var folder := args[args.find("--out") + 1] if args.has("--out") else ""
	var roster := Roster.discover()
	if args.has("--rig"):
		var only := args[args.find("--rig") + 1]
		roster = PackedStringArray([only]) if roster.has(only) else PackedStringArray()
	var fallback := Gait.Face.new()
	fallback.bind(facing, gait.pose, "")
	fallback.sample(gait.pose, DT, 20, 4, 1, 0)
	_check(not fallback.active and gait.pose.features.is_empty(), "proxy")
	for name in roster:
		slug = name
		var model := Roster.instantiate(slug)
		facing.add_child(model)
		gait = Gait.new()
		gait.bind(model, slug)
		frame = model.global_transform.affine_inverse() * gait.pose.rig.global_transform
		record.bind(model, gait.pose, slug, folder, true)
		if folder and not "--cloth-only" in args:
			_bind_points(model, folder)
		_blink()
		_airflow()
		_pivot(false)
		_pivot(true)
		for tick in [8, 15, 22, 29]:
			_breakaway(tick)
		_greeting("L", .65)
		_greeting("R", -.65)
		_notice()
		_recover()
		_portrait()
		if args.has("--linger"):
			# Include several independent breathing, glance and weight cycles.
			_begin("linger")
			for tick in 1860:
				gait.update(DT, 0)
				_capture()
		record.finish()
		_rotation_channels()
		_face_channels()
		model.free()
	record.report()
	for clip in record.peaks:
		_check(record.peaks[clip][0] < 20, "rotation budget " + clip)
	print("Support ", pad_frames, " ticks. Max pad slip ", slip * 1000, " mm. Floor ", lowest * 1000, " mm. Lift ", least_lift * 1000, " mm.")
	_check(slip < .001, "planted pad")
	_check(lowest > -.001 and least_lift > .04, "swing clearance")
	if stops > 0:
		print("Recovery, wrist %.3f mm, elbow %.3f mm over %d arms" % [
			wrist_spread * 1000 / stops, elbow_spread * 1000 / stops, stops])
		if roster.size() == 39:
			_check(wrist_spread / stops < .13 and elbow_spread / stops < .07, "relaxed cooldown silhouette")
	print("Idle period / wave sweep / call openings ", minima, " to ", maxima)
	if roster.size() == 39:
		# The two holiday variants preserve their owner's mannerisms.
		_check(signatures.size() == 37, "37 distinct character signatures across 39 models")
		var spread := maxima - minima
		_check(spread.x > .55 and spread.y > .02 and spread.z > .06, "individual breath, wave and call")
	_check(not record.invalid and not roster.is_empty(), "valid tracks")
	print("Greeting wrist %.3f deg, eyes lead by at least %d ticks" % [wave_bend, eye_lead])
	print("Presence: %d/%d passed on %d rigs" % [checks - failed, checks, roster.size()])
	quit(1 if failed else 0)


# A change of activity may reorder the rotations or omit a whole suffix.
# Check actual skeleton slots, including a channel absent on this model.
func _rotation_channels() -> void:
	var p := gait.pose
	var rig := p.rig
	var left := rig.find_bone(&"Wrist_L")
	var right := rig.find_bone(&"Wrist_R")
	var rest := rig.get_bone_rest(right).basis.get_rotation_quaternion()
	p.turns.clear()
	p.turns.Wrist_L = Quaternion(Vector3.RIGHT, .3)
	p.turns.Wrist_R = Quaternion(Vector3.UP, -.4)
	p.apply()
	var expected := rig.get_bone_pose_rotation(left)
	p.turns.clear()
	p.turns.Wrist_R = Quaternion(Vector3.UP, -.1)
	p.turns.Wrist_L = Quaternion(Vector3.RIGHT, .3)
	p.turns[&"AbsentChannel"] = Quaternion.IDENTITY
	p.apply()
	var ordered := rig.get_bone_pose_rotation(left).is_equal_approx(expected)
	p.turns.clear()
	p.turns.Wrist_R = Quaternion(Vector3.UP, -.2)
	p.apply()
	var dropped := rig.get_bone_pose_rotation(left).angle_to(expected) > .28
	p.turns.clear()
	p.apply()
	_check(ordered and dropped and rig.get_bone_pose_rotation(right).is_equal_approx(rest),
			"reordered and released channels")


func _face_channels() -> void:
	var p := gait.pose
	var rig := p.rig
	var left := rig.find_bone(&"Eye_L")
	var right := rig.find_bone(&"Eye_R")
	var origin := rig.get_bone_rest(left).origin
	var target := Vector3(.002, .001, 0)
	p.features.clear()
	p.features.Eye_L = target
	p.features.Eye_R = -target
	p.apply()
	var first := rig.get_bone_pose_position(left)
	p.apply()
	var held := first == rig.get_bone_pose_position(left) and origin.distance_to(first) > .001
	p.features.clear()
	p.features.Eye_R = target
	p.features.Eye_L = target
	p.offsets.Eye_L = -target
	p.apply()
	var swapped := rig.get_bone_pose_position(left) == first
	p.features.erase(&"Eye_L")
	p.apply()
	var handed_off := rig.get_bone_pose_position(left).distance_to(first) > .003
	p.offsets.clear()
	p.features.clear()
	p.apply()
	_check(held and swapped and handed_off and rig.get_bone_pose_position(left) == origin
			and rig.get_bone_pose_position(right) == rig.get_bone_rest(right).origin,
			"held, reordered, overridden and released facial translations")


func _begin(clip: String) -> void:
	facing.transform = Transform3D.IDENTITY
	gait.reset()
	for i in 42:
		gait.update(DT, 0)
	record.begin(clip)


func _capture() -> void:
	var f := gait.face
	record.capture(facing.global_transform, {"lids":[f.lids.x, f.lids.y], "smile":f.smile,
		"focus":f.focus, "opening":f.opening, "gaze":[f.eyes.x, f.eyes.y],
		"speed":gait.speed, "breath":gait.recovery})


func _blink() -> void:
	var f := gait.face
	var p := gait.pose
	_check(f.active and p.facial_bones.size() >= 70 and not f._upper[0].is_empty() and not f._lower[1].is_empty(), "face calibrated")
	var close := -1
	var last := -1
	var times := 0
	var asymmetry := 0.0
	var cadence := true
	var travel := true
	for i in 1840:
		p.clock = DT * i
		p.begin()
		f.sample(p, DT, 0, 0, 0, 0)
		asymmetry = maxf(asymmetry, absf(f.lids.x - f.lids.y))
		if f.lids.x > .97 and close < 0:
			times += 1
			close = i
			for side in ["L", "R"]:
				var reach := 0.0
				for j in [2, 3, 4, 12, 13, 14]:
					var lid: Vector3 = p.features.get("Eye_up_%02d_%s" % [j, side], Vector3.ZERO)
					reach = maxf(reach, -lid.y)
				travel = travel and reach > .009
			if last >= 0:
				cadence = cadence and (i - last) * DT >= 3.2 and (i - last) * DT <= 5.4
			last = close
		if f.lids.x < .01 and close >= 0:
			cadence = cadence and (i - close) in range(8, 12)
			close = -1
	_check(travel and times >= 7 and cadence and asymmetry > .046, "blink timing and lid travel %s %s %s %s" % [travel,times,cadence,asymmetry])
	for i in 6:
		p.begin()
		f.sample(p, DT, 0, 3.1, 0, 0)
	_check(f.lids.x > .98, "brisk turn blink")


func _pad(side: String) -> Vector3:
	var rig := gait.pose.rig
	var bone := "Toe_" + side
	var offset := Vector3(0, -gait.pose.rest[bone].y, .045 * gait.pose.size)
	var n := rig.find_bone(bone)
	var rest := frame * rig.get_bone_global_rest(n)
	return facing.transform * frame * rig.get_bone_global_pose(n) * (rest.basis.inverse() * offset)


func _pivot(reply: bool) -> void:
	_begin("reply" if reply else "pivot")
	var warm := false
	for angle: float in ([-2.79] if reply else [PI / 2, -2.34, PI]):
		var heading := facing.rotation.y + angle
		var from := facing.rotation.y
		friend.position = Vector3.BACK.rotated(Vector3.UP, heading) * 1.84
		var lift := Vector2.ZERO
		for tick in (108 if reply else 62):
			if tick == 7:
				gait.turn.start(facing, heading)
				if reply:
					gait.gesture.greet(facing, friend, true)
			var before := facing.rotation.y
			gait.turn.advance(facing, DT * (1.39 if reply else 1.0), true)
			gait.update(DT, 0, Callable(), 0, angle_difference(before, facing.rotation.y) / DT)
			warm = warm or gait.face.smile > .75
			_capture()
			if gait.turn.running:
				var after := gait.turn.phase > .5
				var support := "L" if after == (gait.turn.angle > 0.0) else "R"
				var name := "Toe_" + support
				var goal: Vector3 = gait.pose.rest[name] + Vector3.BACK * .045 * gait.pose.size
				goal.y = 0.0
				var planted := _pad(support)
				var free := _pad("R" if support == "L" else "L")
				var j := 1 if after else 0
				lift[j] = maxf(lift[j], free.y)
				slip = maxf(slip, planted.distance_to(goal.rotated(Vector3.UP, heading if after else from)))
				lowest = minf(lowest, minf(planted.y, free.y))
				pad_frames += 1
		least_lift = minf(least_lift, minf(lift.x, lift.y))
		_check(absf(angle_difference(facing.rotation.y, heading)) < .001, "target heading")
	if reply:
		_check(warm and gait.face.smile < .01, "warm reply and release")


# Compare the actual forearm and metacarpal axes, not the wrist twist.
func _joint(bone: String) -> Vector3:
	var rig := gait.pose.rig
	return (frame * rig.get_bone_global_pose(rig.find_bone(bone))).origin


func _greeting(side: String, offset: float) -> void:
	facing.transform = Transform3D.IDENTITY
	gait.reset()
	friend.position = Vector3(offset, 0, 2.3)
	var wrist := "Wrist_" + side
	var outer := "Pinky_02_" + side
	var first := "Index_02_" + side
	var lift := 90
	var eyes := 90
	var bend := 0.
	var open := 0.
	var fold := INF
	var reach := Vector2(INF, -INF)
	var turns := gait.pose.turns
	for tick in 72:
		gait.update(DT, 0)
	_check(turns[first].angle_to(turns[outer]) > .09, "relaxed idle fingers " + side)
	var start := _joint(wrist)
	gait.gesture.greet(facing, friend)
	for tick in 90:
		gait.update(DT, 0)
		var palm := _joint(wrist)
		var angle := (palm - _joint("Elbow_" + side)).angle_to(_joint("Middle_01_" + side) - palm)
		bend = maxf(bend, rad_to_deg(angle))
		if absf(gait.face.eyes.x) > .52:
			eyes = mini(eyes, tick)
		if palm.y > start.y + .20:
			lift = mini(lift, tick)
		if tick >= 20 and tick <= 42:
			open = maxf(open, gait.face.opening)
			fold = minf(fold, turns[first].angle_to(turns[outer]))
			var lateral := (palm.x - _joint("Elbow_" + side).x) / gait.pose.size
			reach.x = minf(reach.x, lateral)
			reach.y = maxf(reach.y, lateral)
	if side == "R":
		var style := gait.pose.style
		var signature := Vector3(style.energy, style.poise, style.balance)
		signatures[signature] = true
		# Measure the side-to-side wrist excursion relative to the
		# elbow over the central, fully raised portion of the wave.
		var sample := Vector3(style.breath_period, reach.y - reach.x, open)
		minima = minima.min(sample)
		maxima = maxima.max(sample)
	wave_bend = maxf(wave_bend, bend)
	eye_lead = mini(eye_lead, lift - eyes)
	_check(bend < 24. and fold > .07, "soft wrist and fingers %s %.2f %.3f" % [side, bend, fold])
	_check(eyes + 2 <= lift and lift < 20, "eyes before hand " + side)
	_check(open > .21 and gait.face.opening < .01 and gait.face.smile < .01, "call and release " + side)


func _notice() -> void:
	_begin("pass")
	var saw := false
	for i in 122:
		friend.position = Vector3(-1.8, 0, 4.2 - .16 * i)
		if i == 6:
			gait.gesture.notice(facing, friend)
		gait.update(DT, 0)
		saw = saw or gait.face.eyes.x < -.77
		_capture()
	_check(saw and gait.gesture.kind == Gait.Gesture.Kind.NONE, "passing glance and release")


func _recover() -> void:
	_begin("cool")
	var v := Travel.MAX_RUN_SPEED
	gait.speed = v
	var breath := false
	var relaxed := false
	for i in 285:
		if i > 33:
			v = move_toward(v, 0, Travel.braking(v) * DT)
		facing.position.z += v * DT
		gait.update(DT, v)
		if i == 32:
			_check(gait.face.focus > .94 and gait.face.opening > .21, "top speed determination")
		if gait.recovery > .85 and gait.face.opening > .18:
			breath = true
		if i >= 100 and i < 204:
			for side in ["L","R"]:
				var s := 1 if side == "L" else -1
				var root_x := _joint_x("Arm_" + side)
				wrist_spread += s * (_joint_x("Wrist_" + side) - root_x)
				elbow_spread += s * (_joint_x("Elbow_" + side) - root_x)
				stops += 1
		if i == 284:
			relaxed = gait.recovery == 0.0 and gait.face.opening < .01
		_capture()
	_check(breath and relaxed, "recovery breath and settle")


func _joint_x(name: String) -> float:
	var rig := gait.pose.rig
	return (frame * rig.get_bone_global_pose(rig.find_bone(name))).origin.x


# Exercise both eye extremes, partial closure, the corners of the mouth
# and the actual full bite on the same skin. Activity tests cover timing.
func _portrait() -> void:
	_begin("portrait")
	var p := gait.pose
	var jaw := 0.0
	var study := gait.face
	for i in 150:
		p.clock += DT
		p.features.clear()
		p.joy = smoothstep(10, 36, i) * (1 - smoothstep(59, 85, i))
		p.jaw = smoothstep(68, 91, i) * (1 - smoothstep(101, 124, i))
		p.shut = smoothstep(34, 48, i) * (1 - smoothstep(53, 66, i))
		p.gaze = Vector2(sin(i * .15), cos(i * .15))
		study.sample(p, DT, 20 if i > 100 else 0, 0, 0, 0)
		p.apply()
		jaw = maxf(jaw, study.opening)
		_capture()
	_check(jaw > .99, "full mouth range")


# Capture the vertex buffers Godot actually bound. Blender checks every
# position in both directions, independent of importer vertex ordering.
func _bind_points(model: Node3D, folder: String) -> void:
	var file := FileAccess.open(folder.path_join(slug + ".bind"), FileAccess.WRITE)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var mat := part.mesh.surface_get_material(i)
			if not mat or not ("_face" in mat.resource_name or "_eye" in mat.resource_name or "_hair" in mat.resource_name):
				continue
			var points: PackedVector3Array = part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for j in points.size():
				points[j] = (points[j] - gait.pose.rest.Head) * 1000
			file.store_buffer(points.to_byte_array())
	file.close()


# Release the pivot on either planted foot under both walking and
# accelerating input. Reversing the camera must never hold the capsule.
func _breakaway(tick: int) -> void:
	_begin("exit%d" % tick)
	var control := Travel.new()
	var accelerated := tick in [15, 29]
	var angle := 3.06 if tick in [8, 29] else -3.06
	var v := Vector3.ZERO
	gait.turn.start(facing, angle)
	for i in 58:
		var before := facing.rotation.y
		gait.turn.advance(facing, DT, i < tick)
		if i >= tick:
			v = control.motion(Vector3.LEFT, v, facing, DT, false, accelerated)
			facing.position += v * DT
		gait.update(DT, v.length(), Callable(), 0, angle_difference(before, facing.rotation.y) / DT)
		_capture()
	_check(gait.turn.amount == 0 and facing.position.x < -.85, "return to locomotion %d" % tick)

# Separate the oscillator's response from the periodic input. A held step in
# wind must lag, converge to the static solution, then settle after release.
func _airflow() -> void:
	var p := gait.pose
	var flow := Passive.new()
	var still := Passive.new()
	flow.bind(p, slug)
	still.bind(p, slug)
	p.begin()
	flow.sample(p, 0, 0, 0)
	var base := p.turns.duplicate()
	flow.ground = Vector3(.87, 1, .2)
	still.ground = flow.ground
	still.sample(p, 0, 0, 0)
	var target := p.turns.duplicate()
	flow.sample(p, DT, 0, 0)
	var changed := .0
	var lag := .0
	for link in flow.links:
		changed = maxf(changed, base[link.bone].angle_to(target[link.bone]))
		lag = maxf(lag, p.turns[link.bone].angle_to(target[link.bone]))
	var first := p.turns.duplicate()
	for i in 25:
		flow.sample(p, 4 * DT, 0, 0)
	var error := .0
	for link in flow.links:
		error = maxf(error, p.turns[link.bone].angle_to(target[link.bone]))
	_check(changed > .025 and lag > .020 and error < .002, "lag and low-frequency convergence")
	flow.reset()
	flow.sample(p, 0, 0, 0)
	flow.ground = still.ground
	flow.sample(p, DT, 0, 0)
	var repeatable := true
	for link in flow.links:
		if not first[link.bone].is_equal_approx(p.turns[link.bone]):
			repeatable = false
	_check(repeatable, "deterministic secondary reset")
	flow.ground = Vector3.ZERO
	for i in 25:
		flow.sample(p, 4 * DT, 0, 0)
	var calm := true
	for link in flow.links:
		if not link.angle.is_finite() or p.turns[link.bone].angle_to(base[link.bone]) > .002:
			calm = false
	_check(calm, "airflow settles after braking")
