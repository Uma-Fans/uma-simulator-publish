## Replay the real pose samplers on the installed campus at 60 Hz.
## -- [--out path] [--rig slug] [--verify] to export for Blender.
## --approaches records the separate coping, block and ladder stress tests.
extends "res://tools/walk/walk_driver.gd"

const MealProps := preload("res://game/main/activities/furniture/meals/meal_props.gd")
const Record := preload("res://tools/walk/motion/record/activity_record.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Travel := preload("res://game/main/player/stride_speed.gd")
const Footwork := preload("res://tools/walk/checks/activities/footwork.gd")
const Sports := preload("res://tools/walk/checks/activities/sports.gd")
const Contacts := preload("res://tools/walk/checks/activities/contacts.gd")
const Entries := preload("res://tools/walk/checks/activities/entries.gd")

# Measure the actual posed segments. Local wrist quaternions also include
# pronation, so their rotation angle alone cannot detect a broken wrist.
class ContactRecord extends Record:
	var kick_bend := 0.0
	var wall_bend := 0.0
	var read_bend := 0.0
	var page_bend := 0.0
	var bed_bend := 0.0
	var grip_bend := 0.0
	var grip_ticks := Vector2i.ZERO
	var step_height := 0.0
	var step_change := 0.0
	var _last_y := 0.0
	var _last_step := 0.0
	var clearance := INF

	func _bend(side: String) -> float:
		var wrist := _point("Wrist_" + side)
		var forearm := wrist - _point("Elbow_" + side)
		return rad_to_deg(forearm.angle_to(_point("Middle_01_" + side) - wrist))

	func capture(at: Transform3D, extra := {}) -> void:
		super.capture(at, extra)
		if _clip == "upstairs" or _clip == "downstairs":
			# Add back the instantaneous capsule step. The animated hip
			# offset by itself overstates the motion visible in the world.
			var y := (at * _point("Hip")).y
			var rise := y - _last_y
			if _tracks[_clip].length > 1:
				step_height = maxf(step_height, absf(rise))
			if _tracks[_clip].length > 2:
				step_change = maxf(step_change, absf(rise - _last_step))
			_last_y = y
			_last_step = rise
			return
		if _clip == "door":
			if _tracks[_clip].length == 1:
				grip_ticks = Vector2i.ZERO
			if extra.get("gap", INF) >= .001:
				return
			grip_ticks[0 if extra.hand == "L" else 1] += 1
			grip_bend = maxf(grip_bend, _bend(extra.hand))
			return
		if _clip != "kick" and _clip != "climb" and _clip != "read" and _clip != "rest":
			return
		if _pose.mix < .999 and (_clip == "kick" or _clip == "climb"):
			return
		for side: String in ["L", "R"]:
			var bend := _bend(side)
			if _clip == "read":
				read_bend = maxf(read_bend, bend)
				if side == "R" and _pose.impact > .02 and _pose.mix > .999:
					page_bend = maxf(page_bend, bend)
				continue
			if _clip == "rest":
				bed_bend = maxf(bed_bend, bend)
				continue
			if _clip == "kick":
				kick_bend = maxf(kick_bend, bend)
				continue
			wall_bend = maxf(wall_bend, bend)
			# This fixture faces world -Z. Above the lip the wall is clear.
			var lip: float = extra.lip if extra.lip != null else INF
			for digit: String in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
				var tip := at * _point(digit + "_03_" + side)
				clearance = minf(clearance, maxf(tip.z - extra.face, tip.y - lip))

	func _point(bone: String) -> Vector3:
		var rig := _pose.rig
		return _frame * rig.get_bone_global_pose(rig.find_bone(bone)).origin


var record := ContactRecord.new()
var subset := PackedStringArray()


func _run() -> void:
	_start_game()
	# A measured 15 percent incline above the campus isolates the
	# continuous grade response from the individual treads in the school.
	var ramp := StaticBody3D.new()
	var box := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4, .25, 12)
	box.shape = shape
	box.position.y = -.125
	ramp.add_child(box)
	ramp.rotation.x = -atan(Footwork.GRADE)
	ramp.position.y = Footwork.RAMP_HEIGHT
	root.add_child(ramp)
	await _ticks(8)
	player.set_physics_process(false)
	var gait: Gait = player.gait
	var args := OS.get_cmdline_user_args()
	var folder := args[args.find("--out")+1] if args.has("--out") else ""
	var only := args[args.find("--rig")+1] if args.has("--rig") else ""
	var approaches := args.has("--approaches")
	if approaches:
		subset = PackedStringArray(Entries.RAILS)
	elif args.has("--clips"):
		subset = args[args.find("--clips")+1].split(",")
	var export_detail := args.has("--verify") or args.has("--base")
	gait.pose.use_sculpts = not args.has("--base")
	record.expression = gait.face
	var footwork := Footwork.new(player, record, subset, export_detail, _check)
	var sports := Sports.new(player, record, subset, export_detail, _check)
	var contacts := Contacts.new(player, record, subset, export_detail, _check)
	var entries := Entries.new(player, record, subset, export_detail, _check)
	footwork.setup_ray()
	var rigs := 0
	for index in player.roster.size():
		var slug: String = player.roster[index]
		if not only.is_empty() and slug != only:
			continue
		player.reset_position()
		player.select_character(index)
		record.bind(player.model, gait.pose, slug, folder, export_detail)
		for speed: float in [0, 6, 10.5]:
			footwork.jump(speed)
		footwork.stairs(true)
		footwork.stairs(false)
		footwork.stairs(true, true)
		footwork.stairs(false, true)
		contacts.climb()
		contacts.swim()
		sports.bicycle()
		sports.kick()
		contacts.furniture("sit", Vector3(-16.914, .099, -123.44), Vector3.RIGHT, 501)
		contacts.furniture("read", Vector3(-32.014, .099, -127.056), Vector3.RIGHT, 306)
		contacts.furniture("eat", Vector3(-53.687, .1, -51.645), Vector3.FORWARD, ceili(MealProps.DURATION * 60) + 34)
		contacts.furniture("rest", Vector3(-56.89, .45, 55.454), Vector3.RIGHT, 100)
		sports.race()
		footwork.ramp(true)
		footwork.ramp(false)
		sports.bicycle(true)
		sports.dash(false)
		sports.dash(true)
		footwork.jump(Travel.MAX_RUN_SPEED)
		for entry: String in ["dive", "plunge", "ladder", "splash", "runin"]:
			entries.entry(entry)
		# Extra dimensions of the pool are available as focused exports.
		for entry: String in Entries.EDGES + Entries.RAILS:
			if subset.has(entry):
				entries.entry(entry)
		if approaches:
			entries.block_approach()
		contacts.rest()
		contacts.door()
		if gait.pose.use_sculpts and record.peaks.has("door"):
			_check(mini(record.grip_ticks.x, record.grip_ticks.y) >= 3, "both grips within 1 mm for at least three ticks")
		contacts.greet()
		record.finish()
		# Don't leave a physics sweep spanning the full campus when the
		# next rig starts on a different side of the map.
		player.reset_position()
		rigs += 1
		await physics_frame
	record.report()
	if gait.pose.use_sculpts:
		for name in record.peaks:
			_check(record.peaks[name][0] < 20.0, "60 Hz turn budget for " + name)
		if record.peaks.has("upstairs") or record.peaks.has("downstairs"):
			print("Stair hip rise %.2f mm, change %.2f mm/tick" % [record.step_height * 1000, record.step_change * 1000])
			_check(record.step_height > 0 and record.step_height < .038, "continuous pelvis across tread edges")
			_check(record.step_change < .015, "smooth reversal on stair landings")
		if record.peaks.has("door"):
			print("Wrist bend at latch %.2f deg" % record.grip_bend)
			_check(record.grip_bend > 0 and record.grip_bend < 14, "relaxed wrist while following latch")
		if record.peaks.has("read"):
			print("Wrist bend, pickup and return %.2f deg, page %.2f deg" % [record.read_bend, record.page_bend])
			_check(record.read_bend > 0 and record.read_bend < 23, "relaxed wrist throughout book transfer")
			_check(record.page_bend > 0 and record.page_bend < 20, "page turn with sustained grip")
		if record.peaks.has("rest"):
			print("Wrist bend, bed transfer %.2f deg" % record.bed_bend)
			_check(record.bed_bend > 0 and record.bed_bend < 17, "brace and release on mattress")
		if record.peaks.has("climb"):
			print("Climb wrist %.2f deg, distal digit gap %.2f mm" % [record.wall_bend, record.clearance * 1000])
			_check(record.wall_bend > 0 and record.wall_bend < 30, "wall wrist flexion")
			_check(is_finite(record.clearance) and record.clearance > .006, "fingers clear wall and lip")
		if record.peaks.has("kick"):
			print("Kick wrist %.2f deg" % record.kick_bend)
			_check(record.kick_bend > 0 and record.kick_bend < 14, "strike wrist flexion")
	footwork.report()
	sports.report()
	contacts.report()
	entries.report(rigs)
	_check(rigs > 0 and record.count > 0 and not record.invalid, "finite poses with installed rigs")
	print("Activity motion: ", checks-failed, "/", checks, " passed on ", rigs, " rigs")
	quit(1 if failed else 0)
