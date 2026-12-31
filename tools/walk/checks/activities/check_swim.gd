## Additional 60 Hz contact and control sweeps, using the real pool and applied rigs.
extends "res://tools/walk/walk_driver.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")
const Pool := preload("res://game/main/activities/swimming/pool.gd")
const Swim := preload("res://game/main/activities/swimming/swim_pose.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const DT := 1.0 / 60
const EAST := Vector3(151.92, 1.74, -49)
const JOINTS := ["Hip", "Waist", "Spine", "Chest", "Head", "Neck", "Shoulder_L", "Shoulder_R",
	"Arm_L", "Arm_R", "Elbow_L", "Elbow_R", "Wrist_L", "Wrist_R", "Knee_L", "Knee_R", "Tail_Ctrl"]
var pool: Pool
var gait: Gait
var slug: String
var peaks := {}
var back_trials := 0
var flips := 0
var support_min := 999
var twist_max := 0.0
var breaths := 0
var open_frames := 0
var lip_range := Vector2(INF, -INF)
var raised := 0
var high_wrist := 0
var reversal := 0.0
var yaw_peak := 0.0
var palm_error := 0.0
var exit_bend := 0.0
var digit_gap := INF
var wrist_room := INF
var fingertip_room := INF
var toe_room := INF
var previous := {}
var hip_step := 0.0
var toe_spacing := INF
var dry_tip := INF
var pressure := INF


func _run() -> void:
	_start_game()
	await _ticks(8)
	player.set_physics_process(false)
	gait = player.gait
	pool = player.activity.pool
	var rigs := 0
	for i in player.roster.size():
		slug = player.roster[i]
		if not OS.get_cmdline_user_args().is_empty() and slug not in OS.get_cmdline_user_args():
			continue
		player.reset_position()
		player.select_character(i)
		for yaw: float in [PI/2, .0, -PI/2]:
			_exit_at(yaw, 75, 0)
		_exit_at(-PI/2, 41, 0)
		_exit_at(-PI/2, 74, 34)
		# Exit around the centre of a block and a ladder on the opposite wall.
		_exit_at(PI/2, 75, 0, Vector3(1.25, 0, Pool.HALF.z - .74), Vector3.BACK)
		_exit_at(.0, 75, 0, Vector3(.74 - Pool.HALF.x, 0, 11.16), Vector3.LEFT)
		# Trigger E without a coasting interval after a full-speed approach.
		_exit_at(PI/2, 75, 95, Vector3(2.5, 0, 0), Vector3.RIGHT, true)
		_surface(true)
		_surface(false)
		for fast in [false, true]:
			_stroke(fast)
			_steer(fast)
		rigs += 1
		await physics_frame
	_check(rigs > 0, "installed rigs")
	for phase in peaks:
		_check(peaks[phase][0] < 20.0, "%s rotation %s" % [phase, peaks[phase]])
	_check(dry_tip > .018 and dry_tip < INF and pressure > .52 and pressure <= 1.0, "dry recovery and rearward pull")
	_check(hip_step < .018 and toe_spacing > .08 and toe_spacing < INF, "steady hips and uncrossed kicks")
	_check(yaw_peak < 20.0, "exit yaw")
	_check(palm_error < .0394, "loaded palm contact")
	_check(exit_bend > 0 and exit_bend < 30, "forearm to palm bend during exit")
	_check(digit_gap > .005 and digit_gap < .02, "distal fingers above coping on support")
	_check(lip_range.x >= .02 and lip_range.y <= .04, "open-mouth water clearance")
	_check(wrist_room > .11 and wrist_room < INF, "wrist clear of the rails and blocks")
	_check(fingertip_room > .10 and fingertip_room < INF, "fingertips clear of the rails and blocks")
	_check(toe_room > .06 and toe_room < INF, "both boots clear the coping before landing")
	print("Exit box gaps (mm) wrist %.2f, fingertip %.2f, toe %.2f" % [
			wrist_room * 1000, fingertip_room * 1000, toe_room * 1000])
	print("Peaks (degrees/tick) ", peaks)
	print("Exit yaw degrees/tick ", yaw_peak, ", loaded palm error m ", palm_error)
	print("Exit wrist bend %.2f degrees, distal digit gap %.2f mm" % [exit_bend, digit_gap * 1000])
	print("Back exit flips ", flips, "/", back_trials, ", minimum double support ", support_min)
	print("Breaths ", breaths, ", open frames ", open_frames, ", lips in m ", lip_range)
	print("High wrist ", high_wrist, "/", raised, ", maximum twist ", twist_max, ", turn offset m ", reversal)
	print("Peak hip step %.1f mm, minimum toe spacing %.1f cm, recovery fingertip %.1f cm, palm back %.2f" %
			[1000 * hip_step, 100 * toe_spacing, 100 * dry_tip, pressure])
	print("Swim controls ", checks - failed, "/", checks, " on ", rigs, " rigs")
	quit(1 if failed else 0)


func _marker(name: String) -> Vector3:
	var rig := gait.pose.rig
	return (rig.global_transform * rig.get_bone_global_pose(rig.find_bone(name))).origin


func _measure(phase: String, tick: int) -> float:
	var peak := .0
	var q := gait.pose.turns
	for bone in JOINTS:
		var turn := q.get(bone, Quaternion.IDENTITY) as Quaternion
		if previous.has(bone):
			var angle := rad_to_deg(turn.angle_to(previous[bone]))
			if not is_finite(angle):
				angle = INF
			if angle > peak:
				peak = angle
				if not peaks.has(phase) or peak > peaks[phase][0]:
					peaks[phase] = [peak, slug, bone, tick]
		previous[bone] = turn
	return peak


func _enter(frames: int) -> void:
	player.reset_position()
	pool.reset()
	player.position = EAST
	player.facing.rotation.y = -PI/2
	pool.enter()
	_check(pool.plan_exit().is_empty() and pool.hint() != I18n.t("campus.hint.swim", ["E"]), slug + " entering")
	for i in frames:
		pool.tick(DT, Vector2.ZERO, Vector3.ZERO)
	previous.clear()
	_measure("tread", 0)


func _exit_at(yaw: float, wait: int, travel: int, start := Vector3.ZERO,
		normal := Vector3.RIGHT, fast := false) -> void:
	_enter(wait)
	if not start.is_zero_approx():
		start.y = pool.basin.to_local(player.global_position).y
		player.global_position = pool.basin.to_global(start)
	player.facing.rotation.y = yaw
	pool.fast_stroke = fast
	for i in travel:
		pool.tick(DT, Vector2.RIGHT if fast else Vector2.LEFT, Vector3.RIGHT if fast else Vector3.LEFT)
		_measure("start", i)
	if fast:
		_check(pool._speed > 3.34 and pool.stage == Pool.Stage.CRAWL, slug + " racing approach")
	var name := "back" if yaw < 0 else ("side" if player.facing.global_basis.z.dot(normal) < .5 else "front")
	var plan := pool.plan_exit()
	_check(plan.get("normal") == normal and pool.hint() == I18n.t("campus.hint.swim", ["E"]), slug + " exit plan")
	if plan.is_empty():
		return
	var rim: Vector3 = plan.deck.clamp(-Pool.HALF, Pool.HALF)
	rim.y = Pool.DECK + .051
	if not start.is_zero_approx() and not fast:
		_check((rim - start).slide(normal).slide(Vector3.UP).length() > .65, slug + " offset landing")
	pool.release()
	var peak := .0
	var support := 0
	var loaded := 0
	var consecutive := 0
	for i in 145:
		var before: float = player.facing.rotation.y
		var live := pool.tick(DT, Vector2.ZERO, Vector3.ZERO)
		yaw_peak = maxf(yaw_peak, rad_to_deg(absf(angle_difference(before, player.facing.rotation.y))))
		peak = maxf(peak, _measure(name, i))
		var contact := true
		for hand in ["Hand_Attach_L", "Hand_Attach_R"]:
			_plant(hand.right(1))
			var palm := pool.basin.to_local(_marker(hand))
			contact = contact and (palm - rim).dot(normal) > -.024 and absf(palm.y - Pool.DECK - .032) < .043
			if pool.stage == Pool.Stage.BRACE:
				var side := 1. if hand.ends_with("_L") else -1.
				var mark := rim + normal * .018 + Vector3.UP.cross(normal) * (.244 * side * gait.pose.size)
				palm_error = maxf(palm_error, palm.distance_to(mark))
		support += int(contact)
		consecutive = consecutive + 1 if contact and pool.stage == Pool.Stage.BRACE else 0
		loaded = maxi(loaded, consecutive)
		if not live:
			break
	if yaw < 0:
		back_trials += 1
		flips += int(peak > 90)
	support_min = mini(support_min, support)
	_check(not pool.active and loaded >= 5, "%s %s %d ticks loaded" % [slug, name, loaded])


# Conservative pool-local boxes around the projecting rungs and both
# tubes, and the sloping cap of every starting block. A positive gap
# means the marker clears at least one axis of each obstacle.
func _hardware_gap(point: Vector3) -> float:
	var ladder := maxf(7.21 - absf(point.x), absf(absf(point.z) - 11.16) - .382)
	var board := maxf(12.34 - point.z, absf(fposmod(point.x, 2.5) - 1.25) - .335)
	return minf(ladder, maxf(board, point.y - 2.29))


# Hand_Attach is below the metacarpals. Its height alone cannot tell
# whether flexed fingers are dipping through the top of the coping.
func _plant(side: String) -> void:
	var wrist := _marker("Wrist_" + side)
	var hand := _marker("Middle_01_" + side) - wrist
	exit_bend = maxf(exit_bend, rad_to_deg(hand.angle_to(wrist - _marker("Elbow_" + side))))
	wrist_room = minf(wrist_room, _hardware_gap(pool.basin.to_local(wrist)))
	var tip := pool.basin.to_local(_marker("Middle_03_" + side))
	fingertip_room = minf(fingertip_room, _hardware_gap(tip))
	# Unlike an infinite plane, the finite raised lip permits a flat
	# landing on the lower deck beyond its outside edge.
	var toe := pool.basin.to_local(_marker("Toe_" + side)).abs()
	var long_edge := maxf(7.468 - toe.x, toe.x - 7.945)
	var short_edge := maxf(12.46 - toe.z, toe.z - 12.98)
	toe_room = minf(toe_room, maxf(minf(long_edge, short_edge), toe.y - Pool.COPING))
	if pool.stage == Pool.Stage.BRACE:
		for digit in ["Thumb_02_", "Index_03_", "Middle_03_", "Ring_03_", "Pinky_03_"]:
			var finger := pool.basin.to_local(_marker(digit + side))
			digit_gap = minf(digit_gap, finger.y - Pool.COPING)


# With forward held, the hair, tail and eyelids must follow the same
# handoff as the body. An unpowered entry ends in a different pose.
func _surface(dive: bool) -> void:
	player.reset_position()
	player.position = Vector3(144, 1.73, -44)
	player.facing.rotation.y = PI
	if not dive:
		gait.speed = 7.0
	pool.enter(dive)
	previous.clear()
	var last := .0
	var jump := .0
	var glide := .0
	var lost := .0
	var steps := ceili(pool.entry.duration / DT)
	for i in range(steps + 45):
		pool.tick(DT, Vector2.UP, Vector3.FORWARD)
		if i >= steps - 6:
			_measure("surface", i)
			jump = maxf(jump, absf(gait.pose.effort - last))
		if pool.swimming():
			lost = maxf(lost, glide - gait.pose.effort)
			glide = gait.pose.effort
		last = gait.pose.effort
	_check(lost < .001, slug + " hold forward through glide")
	_check(jump < .08 and pool.stage == Pool.Stage.CRAWL, slug + " smooth entry into crawl")


# Use the applied skeleton. A smooth local rotation can still swing the
# entire lock upright when combined with the trunk and the breathing turn.
func _long_locks() -> Dictionary[StringName, StringName]:
	var ends: Dictionary[StringName, StringName] = {}
	var rest := gait.pose.rest
	for bone in rest:
		var name := String(bone)
		if not name.ends_with("_00"):
			continue
		var rear := name.begins_with("Sp_He_Hair") and rest[bone].z < rest.Head.z
		if not rear and not name.begins_with("Sp_He_Ribbon"):
			continue
		var tip := bone
		for i in range(1, 16):
			var next := StringName(name.trim_suffix("00") + "%02d" % i)
			if not rest.has(next):
				break
			tip = next
		if rest[tip].y < rest[bone].y and rest[bone].distance_to(rest[tip]) > .24 * gait.pose.size:
			ends[bone] = tip
	return ends


func _sample_stroke(p: Pose, beat: float, t: float, speed: float) -> void:
	Swim.stroke(p, beat, t, 1.0)
	p.water_speed = speed


func _stroke(fast: bool) -> void:
	gait.reset()
	var speed := 3.35 if fast else 2.1
	var locks := _long_locks()
	var last_lock: Dictionary[StringName, Vector3] = {}
	var trail := INF
	var rise := .0
	var step := .0
	player.position = pool.basin.to_global(Vector3(1.25, Pool.WATER - 1.23 * gait.pose.size, 0))
	var air := 0
	var windows := 0
	var high := 0
	var lifted := 0
	var clearance := INF
	var twist := .0
	var last_y := .0
	var forward: Vector3 = player.facing.global_basis.z
	var left: Vector3 = player.facing.global_basis.x
	previous.clear()
	for i in 660:
		var t := i * DT
		var beat := Swim.phase_at(t, t * speed)
		gait.update(DT, 0.0, _sample_stroke.bind(beat, t, speed), 1.0)
		_measure("fast" if fast else "crawl", i)
		for bone in locks:
			var tip := locks[bone]
			var strand := _marker(tip) - _marker(bone)
			var length := gait.pose.rest[bone].distance_to(gait.pose.rest[tip])
			trail = minf(trail, -strand.dot(forward) / length)
			rise = maxf(rise, absf(strand.y) / length)
			if i:
				step = maxf(step, strand.distance_to(last_lock[bone]) / gait.pose.size)
			last_lock[bone] = strand
		var hip_y := _marker("Hip").y
		if i:
			hip_step = maxf(hip_step, absf(hip_y - last_y))
		last_y = hip_y
		toe_spacing = minf(toe_spacing, (_marker("Toe_L") - _marker("Toe_R")).dot(left))
		if gait.face.opening >= .30:
			var gap := minf(_marker("Mouth_up_01_C").y, _marker("Mouth_bottom_01_C").y) - Pool.WATER
			lip_range = Vector2(minf(gap, lip_range.x), maxf(gap, lip_range.y))
			clearance = minf(gap, clearance)
			air += 1
			open_frames += 1
		elif air > 0:
			_check(air >= 3, slug + " sustained breath")
			windows += 1
			air = 0
		for side in ["L", "R"]:
			var cycle := fposmod(beat / TAU + (0.0 if side == "L" else .5), 1.0)
			# A high elbow alone used to pass with the whole hand submerged.
			if cycle >= .65 and cycle <= .82:
				dry_tip = minf(dry_tip, _marker("Middle_03_" + side).y - Pool.WATER)
			if cycle >= .24 and cycle <= .32:
				var fingers := _marker("Middle_01_" + side) - _marker("Wrist_" + side)
				var across := _marker("Index_01_" + side) - _marker("Pinky_01_" + side)
				var palm := fingers.cross(across).normalized() * (1.0 if side == "L" else -1.0)
				pressure = minf(pressure, -palm.dot(forward))
			var y := _marker("Elbow_" + side).y
			if y > Pool.WATER:
				lifted += 1
				high += int(_marker("Wrist_" + side).y > y)
			var q := gait.pose.turns["Elbow_" + side]
			var axis := gait.pose.rest["Wrist_" + side].direction_to(gait.pose.rest["Elbow_" + side])
			twist = maxf(twist, absf(wrapf(2 * atan2(Vector3(q.x, q.y, q.z).dot(axis), q.w), -PI, PI)))
	twist_max = maxf(twist_max, rad_to_deg(twist))
	high_wrist += high
	raised += lifted
	breaths += windows
	_check(windows >= (7 if fast else 5) and clearance >= .02, slug + " lips above water")
	_check(lifted > 100 and high < .25 * lifted and twist < deg_to_rad(20), slug + " high elbow")
	if not locks.is_empty():
		_check(trail > .80 and rise < .35 and step < .04,
				"%s %.2f m/s hair trail %.3f, rise %.3f, step %.3f" % [slug, speed, trail, rise, step])


func _steer(fast: bool) -> void:
	_enter(75)
	player.position = pool.basin.to_global(Vector3(1.25, player.position.y, 0))
	player.facing.rotation.y = PI
	pool.fast_stroke = fast
	var splashed := false
	for i in 100:
		pool.tick(DT, Vector2.UP, Vector3.FORWARD)
		_measure("start", i)
		splashed = splashed or pool._spray.visible
	_check(splashed, slug + " stroke breaks the water")
	var x := player.position.x
	var offset := 0.0
	for i in 105:
		pool.tick(DT, Vector2.DOWN, Vector3.BACK)
		_measure("reverse", i)
		offset = maxf(offset, absf(player.position.x - x))
	reversal = maxf(reversal, offset)
	_check(offset < 1.25 and player.facing.global_basis.z.z > .99, slug + " turn within lane")
	player.position = pool.basin.to_global(Vector3(1.25, player.position.y, Pool.HALF.z - .74))
	for i in 40:
		pool.tick(DT, Vector2.DOWN, Vector3.BACK)
		_measure("wall", i)
	_check(pool.stage == Pool.Stage.TREAD and pool._speed < .01 and gait.pose.effort == 0, slug + " stop at wall")
	_check(not pool._spray.visible, slug + " clear stroke spray at rest")
