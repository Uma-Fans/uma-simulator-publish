## Run with --headless --fixed-fps 60. Use the live map, input dispatcher,
## capsule and rig. Replay every installed rig at each representative prop.
extends "res://tools/walk/walk_driver.gd"

const Controller := preload("res://game/main/activities/activity_controller.gd")
const Props := preload("res://game/main/activities/campus_props/campus_props_activity.gd")
const SeatPath := preload("res://game/main/activities/furniture/seat_path.gd")
const Venues := preload("res://game/main/career/workouts/venue_data.gd")
const DT := 1.0 / 60
const RIGS := ["special-week", "tamamo-cross", "hishi-akebono"]
const HOLD := {"bell": 1., "wish": 2.7, "stage": 5.24, "piano": 5., "paint": 4.6, "chalk": 4.6}

var action: Controller
var props: Props
var access := SeatPath.new()
var samples := {}
var track := ""
var peaks := {}
var strike_gap := INF
var coin_error := .0
var pen_error := .0
var peak := .0
var worst := ""
var steps := 0
var fastest_step := .0
var min_key := INF
var max_key := -INF
var knee_gap := INF
var writing_error := .0
var finger_gap := INF
var bell_gap := .0
var stage_gap := INF
var venue_count := 0
var hand_probe := PhysicsShapeQueryParameters3D.new()


func _run() -> void:
	var game := _start_game()
	await _ticks(12)
	action = player.activity
	props = action.props
	var fingertip := SphereShape3D.new()
	fingertip.radius = .009
	hand_probe.shape = fingertip
	hand_probe.collision_mask = player.collision_mask
	_check(action.target.is_empty(), "no prop at spawn")
	# Drive the player's normal physics tick at 60 Hz, independently of
	# rendering. Input goes through E, including rechecking a stale marker.
	player.set_physics_process(false)
	_survey(game.get_node("Campus").get_child(0))
	_from_spawn()
	_legacy()
	await _obstruction()
	await _blocked_bench()
	for who in RIGS:
		_check(player.roster.has(who), "installed test rig " + who)
	for index in player.roster.size():
		var who: String = player.roster[index]
		player.reset_position()
		player.select_character(index)
		print(who, " scale ", player.gait.pose.size)
		for kind in samples:
			var spot: Dictionary = samples[kind]
			if who == RIGS[0]:
				_replay(spot, "cancel")
				_replay(spot, "reset")
			if spot.kind in ["chalk", "paint"] and Props.Drawing.covered(player.gait.pose):
				_replay(spot, "cancel")
				_replay(spot, "interrupt")
			if spot.kind in ["bell", "stage", "wish"]:
				_replay(spot, "interrupt")
			_replay(spot, "complete")
			await _ticks(2)
		print("Peak so far %.3f degrees on %s" % [peak, worst])
	# Let the mixer relinquish the last generator before closing the tree.
	await _ticks(20)
	print("Frames %d, peak %.3f deg on %s, root step %.4f m" % [steps, peak, worst, fastest_step])
	print("Key delta %.2f..%.2f mm, knee %.2f mm, drawing error %.3f mm, finger %.2f mm, bell %.2f mm, mic %.2f mm" % [
			min_key * 1000, max_key * 1000, knee_gap * 1000, writing_error * 1000,
			finger_gap * 1000, bell_gap * 1000, stage_gap * 1000])
	print("Joint peaks on ", player.roster.size(), " rigs ", peaks)
	print("Key finger lead %.3f mm, max pen tip error %.4f mm, pinch error %.4f mm" %
			[strike_gap * 1000, pen_error * 1000, coin_error * 1000])
	_check(peak <= 20 and fastest_step < .065, "joint and root continuity " + worst)
	print("Campus props %d/%d passed" % [checks - failed, checks])
	quit(int(failed > 0))


func _place(at: Vector3, direction: Vector3) -> void:
	player.reset_position()
	player.global_position = at
	player.facing.rotation.y = atan2(direction.x, direction.z)
	for i in 8:
		player._physics_process(DT)


func _approach(s: Dictionary) -> Vector3:
	if s.kind == "piano":
		return s.stance + s.node.global_basis.x * .8 - s.forward * .1
	return s.stance - s.forward * .205 + Vector3.UP * .06


func _aim(s: Dictionary) -> bool:
	var at := _approach(s)
	_place(at, (s.marker - at).slide(Vector3.UP).normalized())
	return action.target.get("slot") == s.slot and action.target.get("kind") == s.kind \
			and action.target.node == s.node and not action.prompt().is_empty()


func _survey(campus: Node3D) -> void:
	var counts := {}
	var hosts := {}
	var stools := 0
	var benches := 0
	for s in action.props_index.spots:
		counts[s.kind] = counts.get(s.kind, 0) + 1
		hosts[s.node] = true
		var label := "%s %d at %s" % [s.kind, s.slot, s.stance]
		_check(s.node.get_parent() == campus and s.node.mesh != null and s.node.has_meta("source_name"),
				"real campus mesh " + label)
		_check(_aim(s), "matching visible prompt " + label + " got " + str(action.target.get("kind")))
		_check(player.is_on_floor() and access.standing_clear(player, player.global_position),
				"clear approach " + label)
		var live := action.nearby(action.target)
		_check(live.get("kind") == s.kind and live.get("slot") == s.slot and live.node == s.node,
				"live recheck " + label)
		var variant: String = s.node.mesh.resource_name.get_basename()
		if variant.begins_with("Easel   /"):
			variant = "Easel"
		if variant.ends_with("Chalkboard and tray"):
			variant = "Letter" if s.get("letter", false) else "Chalkboard"
		if not samples.has(variant):
			samples[variant] = s
		if s.kind in ["paint", "piano"]:
			var seat := action.furniture_index.nearest(player, player.facing.global_basis.z)
			if seat.get("kind") == "sit":
				_place(player.global_position, seat.point - player.global_position)
				_check(action.target.get("kind") == "sit" and action.target.node == seat.node,
						"aim at original seat " + label)
				if s.kind == "piano":
					benches += 1
				else:
					stools += 1
	for kind in Props.ACTIONS:
		_check(counts.get(kind, 0) > 0, "found " + kind)
	_check(stools >= 4 and benches >= 3, "all previously usable studio seats")
	print("Bound ", counts, " on ", hosts.size(), " hosts, retained ", stools, " stools and ", benches, " benches")
	_place(player.spawn, Vector3.BACK)
	var start := Time.get_ticks_usec()
	for i in 5000:
		action.props_index.nearest(player, player.facing.global_basis.z)
	print("Empty-cell lookup %.3f us" % ((Time.get_ticks_usec() - start) / 5000.0))


func _legacy() -> void:
	# Established routes from check_interactions and check_object_targets.
	for row in [
		["door", Vector3(8.527, .12, -119.82), Vector3.FORWARD],
		["sit", Vector3(-16.914, .099, -123.44), Vector3.RIGHT],
		["read", Vector3(-15.803, .099, -127.647), Vector3.FORWARD],
		["eat", Vector3(-53.687, .10, -51.645), Vector3.FORWARD],
		["rest", Vector3(-56.89, .45, 55.454), Vector3.RIGHT],
		["swim", Vector3(144, 1.73, -44), Vector3.FORWARD],
		["track", Controller.Practice.START - Vector3.RIGHT * .55, Vector3.RIGHT],
		["wall", Vector3(24.5, .045, .7205), Vector3.FORWARD],
		["bike", Vector3(49.0085, .09, -38.89), Vector3.BACK],
		["kick", Vector3(-148.04, .05, -57.404), Vector3(-.38, 0, .817).normalized()],
	]:
		_place(row[1], row[2])
		_check(action.target.get("kind") == row[0], "preserve " + row[0] + " got " + str(action.target.get("kind")))
	_venue_points(Venues.CURRENT)
	_check(venue_count > 0, "real career markers")
	print("Career coordinates checked ", venue_count)


func _from_spawn() -> void:
	for spot in action.props_index.spots:
		if spot.kind != "wish":
			continue
		var center: Vector3 = spot.node.to_global(spot.node.get_aabb().get_center())
		for pace in ["walk", "jog", "accelerate"]:
			player.reset_position()
			var aim := center - player.global_position
			player.orbit.rotation.y = atan2(-aim.x, -aim.z)
			_key(KEY_W, true)
			_key(KEY_SHIFT, pace != "walk")
			_accelerate(pace == "accelerate")
			for i in 600:
				player._physics_process(DT)
				if action.target.get("kind") == "wish":
					break
			_key(KEY_W, false)
			_key(KEY_SHIFT, false)
			_accelerate(false)
			_check(action.target.get("kind") == "wish", pace + " from courtyard to coping")
			_tap(KEY_E)
			_step(pace)
			_check(action.mode == Controller.Mode.CAMPUS_PROP, pace + " into wish")
			for i in 360:
				if action.mode == Controller.Mode.GROUND:
					break
				_step(pace)
			_check(action.mode == Controller.Mode.GROUND and player.is_on_floor(), pace + " automatic return")
		return


func _venue_points(value: Variant) -> void:
	if value is Array:
		for v in value:
			_venue_points(v)
	elif value is Dictionary:
		if value.has_all(["x", "y", "z"]):
			var at := Vector3(value.x, value.y, value.z)
			venue_count += 1
			player.global_position = at
			for s in action.props_index.spots:
				if at.distance_squared_to(s.stance) < 4:
					_check(action.props_index.nearest(player, s.forward).is_empty(), "training point " + str(at))
			_check(action.props_index.nearest(player, Vector3.FORWARD).is_empty(), "venue " + str(at))
		else:
			for key in value:
				_venue_points(value[key])


func _obstruction() -> void:
	for s: Dictionary in samples.values():
		if not _aim(s):
			continue
		s.node.hide()
		_tap(KEY_E)
		player._physics_process(DT)
		_check(action.mode == Controller.Mode.GROUND, "hidden target rejected " + s.kind)
		s.node.show()
		if s.kind != "wish":
			continue
		for block_stance in [false, true]:
			_check(_aim(s), "visible before obstruction")
			var barrier := StaticBody3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(.12, .12, .12)
			var part := CollisionShape3D.new()
			part.shape = shape
			barrier.add_child(part)
			root.add_child(barrier)
			var eye := player.global_position + Vector3.UP * 1.31
			barrier.global_position = s.stance + Vector3.UP * .58 if block_stance else eye.lerp(s.marker, .65)
			await _ticks(2)
			_tap(KEY_E)
			player._physics_process(DT)
			_check(action.mode == Controller.Mode.GROUND, "reject blocked stance" if block_stance else "reject blocked view")
			barrier.free()


func _blocked_bench() -> void:
	for s in action.props_index.spots:
		if s.kind != "piano" or not _aim(s):
			continue
		_tap(KEY_E)
		_step("approach blocked bench")
		if action.mode != Controller.Mode.CAMPUS_PROP:
			_check(false, "enter piano before blocking the aisle")
			return
		var stand: Vector3 = props.spot.route.path[-1]
		for i in 220:
			if props.weight == 1:
				break
			_step("sit down")
		var barrier := StaticBody3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(.12, 1.28, .12)
		var part := CollisionShape3D.new()
		part.shape = box
		barrier.add_child(part)
		barrier.position = stand + Vector3.UP * .65
		root.add_child(barrier)
		await _ticks(2)
		_tap(KEY_E)
		for i in 16:
			_step("blocked exit")
		_check(props.piano.waiting and action.hint() == Props.I18n.t("campus.hint.blocked", ["E"]), "wait clear of obstacle")
		_tap(KEY_E)
		_step("resume")
		_check(not props.piano.waiting and not props.piano.returning and props.weight == 1, "resume playing")
		barrier.free()
		await _ticks(2)
		_tap(KEY_E)
		for i in 260:
			if action.mode == Controller.Mode.GROUND:
				break
			_step("exit after obstruction")
		_check(action.mode == Controller.Mode.GROUND and access.standing_clear(player, player.global_position),
				"stand at cleared bench")
		return


func _step(label: String) -> void:
	var previous: Dictionary = player.gait.pose.turns.duplicate()
	var before := player.global_position
	player._physics_process(DT)
	steps += 1
	fastest_step = maxf(fastest_step, before.distance_to(player.global_position))
	var current: Dictionary = player.gait.pose.turns
	var highest := .0
	for bone in current:
		var q: Quaternion = previous.get(bone, Quaternion.IDENTITY)
		var change := rad_to_deg(q.angle_to(current[bone]))
		highest = maxf(highest, change)
		if change > peak:
			peak = change
			worst = "%s %s step %d" % [label, bone, steps]
	for bone in previous:
		if not current.has(bone):
			var change := rad_to_deg(previous[bone].angle_to(Quaternion.IDENTITY))
			highest = maxf(highest, change)
			if change > peak:
				peak = change
				worst = label + " clearing " + bone
	if not track.is_empty():
		peaks[track] = maxf(peaks.get(track, 0.), highest)


func _bone(name: String) -> Vector3:
	var rig: Skeleton3D = player.gait.pose.rig
	return rig.to_global(rig.get_bone_global_pose(rig.find_bone(name)).origin)


func _replay(s: Dictionary, run: String) -> void:
	track = "lectern" if s.get("lectern", false) else s.kind
	var label := "%s %s %d %s" % [player.roster[player.selected], s.kind, s.slot, run]
	if not _aim(s):
		_check(false, "approach " + label)
		return
	var children := player.get_child_count()
	_tap(KEY_E)
	_step(label)
	_check(action.mode == Controller.Mode.CAMPUS_PROP and props.spot.slot == s.slot
			and not action.hint().is_empty() and action.target.is_empty(), "E " + label)
	var smile := .0
	var motion := .0
	var sound := false
	var sampled := false
	var first := Vector3.ZERO
	var tap := INF
	var palm := INF
	var effect := false
	var released := false
	var safe := true
	var looking := Vector2(INF, -INF)
	var closed_sleeve := false
	var first_axis := Vector3.ZERO
	var sweep := .0
	var chalk_down := false
	var strokes := 0
	var reveal := 0
	var speech := Vector2(INF, -INF)
	var lead := Vector2(INF, -INF)
	var folded := 0
	var strikes := 0
	var pinched := 0
	var pose: Props.Pose = player.gait.pose
	for i in 720:
		if action.mode != Controller.Mode.CAMPUS_PROP:
			break
		if run == "cancel" and i == 12:
			_tap(KEY_E)
			released = true
		if s.kind == "bell" or s.get("lectern", false):
			var side := "R" if s.kind == "bell" else "L"
			for joint in ["Middle_03_", "Hand_Attach_", "Wrist_"]:
				hand_probe.transform.origin = _bone(joint + side)
				if player.get_world_3d().direct_space_state.intersect_shape(hand_probe, 1):
					safe = false
		if props.weight == 1 and not released:
			if run == "reset" and props.elapsed > .54:
				action.reset()
				break
			var pos := _bone("Hand_Attach_R")
			if not sampled:
				first = pos
				sampled = true
			var glance := pose.gaze.x if s.kind == "stage" else pose.gaze.y
			looking.x = minf(looking.x, glance)
			looking.y = maxf(looking.y, glance)
			smile = maxf(smile, player.gait.face.smile)
			motion = maxf(motion, pos.distance_to(first))
			sound = sound or is_instance_valid(props._audio._voice)
			safe = _contact(s, pos) and safe
			if s.kind == "bell":
				tap = minf(tap, _bone("Middle_03_R").distance_to(s.point))
			if s.get("lectern", false) and s.has("palm"):
				palm = minf(palm, _bone("Hand_Attach_L").distance_to(s.palm))
			if s.kind == "stage":
				var height := pos.y - _bone("Hand_Attach_L").y
				lead.x = minf(lead.x, height)
				lead.y = maxf(lead.y, height)
				speech.x = minf(speech.x, pose.jaw)
				speech.y = maxf(speech.y, pose.jaw)
			if s.kind == "wish":
				effect = effect or (props._wish._ring.visible and pose.shut > .85)
				if props.elapsed < Props.StandingPose.THROW:
					var pinch := _bone("Thumb_03_R").lerp(_bone("Index_03_R"), .5)
					var radius := pinch.distance_to(props._wish._coin.global_position)
					coin_error = maxf(coin_error, absf(radius - .013))
					pinched += 1
				if pose.shut > .95 and pose.perk < 0 and _bone("Middle_03_R").distance_to(_bone("Middle_03_L")) < .05:
					folded += 1
			if s.kind == "piano":
				var beat := roundi(props.elapsed / Props.PropAudio.BEAT)
				if absf(props.elapsed - beat * Props.PropAudio.BEAT) < DT * .5:
					var side := "L" if beat % 2 == 0 else "R"
					var gap := _bone("Middle_03_" + side).y - _bone("Index_03_" + side).y
					strike_gap = minf(strike_gap, gap if beat % 4 < 2 else -gap)
					strikes += 1
			if s.kind in ["paint", "chalk"]:
				var ink := props.drawing.marks._marks.multimesh
				if s.get("letter", false) and props.elapsed * Props.PropAudio.STROKES < 8.:
					var down := (props.drawing.tip - Vector3(s.point)).dot(s.normal) < .006
					# Returning to the top after the reveal adds no ink.
					if down and not chalk_down and ink.visible_instance_count < ink.instance_count:
						strokes += 1
					chalk_down = down
					if not down and ink.visible_instance_count == ink.instance_count:
						reveal += 1
				if Props.Drawing.covered(pose):
					var edge := _bone(Props.Drawing.CUFF)
					closed_sleeve = true
					safe = safe and (edge - s.point).dot(s.normal) > .06
				var axis := props.drawing.grip.direction_to(props.drawing.tip)
				if first_axis == Vector3.ZERO:
					first_axis = axis
				sweep = maxf(sweep, first_axis.angle_to(axis))
				effect = effect or ink.visible_instance_count == ink.instance_count
			if (run == "interrupt" and props.elapsed >= .36) or \
					(props.elapsed >= HOLD[s.kind] and not Props.DURATION.has(s.kind)):
				_tap(KEY_E)
				released = true
		_step(label)
	_check(action.mode == Controller.Mode.GROUND and props.spot.is_empty()
			and not is_instance_valid(props._audio._voice), "released " + label)
	if action.mode != Controller.Mode.GROUND:
		action.reset()
		return
	_check(safe, "hand and body clearance " + label)
	if run == "complete":
		_check(sampled and motion > .025 and smile > .15, "moving and smiling " + label)
		_check(s.kind == "stage" or sound, "sound feedback " + label)
		if s.kind in ["paint", "chalk", "wish"]:
			_check(effect, "visible performance " + label)
		match s.kind:
			"wish": _check(pinched >= 24 and coin_error < .001 and folded >= 30, "pinch, release and prayer " + label)
			"piano": _check(strikes >= 16 and strike_gap > .008, "alternating key strikes " + label)
			"paint", "chalk":
				_check(sweep > deg_to_rad(5.), "articulated strokes " + label)
				if s.get("letter", false):
					_check(strokes == 7 and reveal >= 42, "seven strokes and clear reveal " + label)
			"stage":
				_check(looking.y - looking.x > 1., "scan audience " + label)
				_check(speech.x < .04 and speech.y > .6, "speech and pause " + label)
				if not s.lectern:
					_check(lead.x < -.18 and lead.y > .18, "alternating speech gestures " + label)
		if closed_sleeve:
			var back: float = (s.stance - player.global_position).dot(s.forward)
			_check(back > .14 and back < .21, "step clear before unfolding sleeve " + label)
		_check(looking.y - looking.x > .10, "moving gaze " + label)
		if s.get("lectern", false):
			_check(palm < .018, "hand rests on lectern " + label)
		if s.kind == "bell":
			bell_gap = maxf(bell_gap, tap)
			_check(tap < .016, "bell button " + label)
	if run == "cancel":
		_check(released and not sampled, "cancel before contact " + label)
	if run == "interrupt":
		_check(released and sampled, "cancel in motion " + label)
	for i in 4:
		_step(label)
	_check(player.is_on_floor() and access.standing_clear(player, player.global_position), "safe landing " + label)
	var active := 0
	for child in player.get_children():
		if not child.is_queued_for_deletion():
			active += 1
	_check(active <= children, "clean transient nodes " + label)
	_check(pose.jaw == 0 and pose.joy == 0 and pose.shut == 0 and pose.gaze == Vector2.ZERO,
			"release expression " + label)


func _contact(s: Dictionary, hand: Vector3) -> bool:
	if s.kind == "piano":
		for side in ["L", "R"]:
			var knee: Vector3 = s.marker - _bone("Knee_" + side)
			knee_gap = minf(knee_gap, knee.dot(s.forward))
			for digit in ["Index_03_", "Middle_03_"]:
				var tip: Vector3 = _bone(digit + side) - s.marker
				min_key = minf(min_key, tip.y)
				max_key = maxf(max_key, tip.y)
				if tip.y < .006 or tip.y > .07 or tip.dot(s.forward) < -.002 or tip.dot(s.forward) > .055:
					return false
		return knee_gap > .06
	if not access.standing_clear(player, player.global_position):
		return false
	match s.kind:
		"paint", "chalk":
			var marks := props.drawing.marks
			var end := marks._pen.to_global(Vector3.UP * marks.tool_offset().length())
			pen_error = maxf(pen_error, end.distance_to(props.drawing.tip))
			var axis := props.drawing.grip.direction_to(props.drawing.tip)
			for digit in ["Thumb_03_R", "Index_03_R", "Middle_03_R"]:
				if (_bone(digit) - hand).slide(axis).length() > .025:
					return false
			var wrist := _bone("Wrist_R")
			if (wrist - _bone("Elbow_R")).angle_to(_bone("Middle_01_R") - wrist) > deg_to_rad(28):
				return false
			writing_error = maxf(writing_error, hand.distance_to(props.drawing.grip))
			for bone in ["Hand_Attach_R", "Middle_03_R", "Index_03_R", "Head"]:
				finger_gap = minf(finger_gap, (_bone(bone) - s.point).dot(s.normal))
			var clearance: float = (props.drawing.tip - s.point).dot(s.normal)
			return pen_error < .001 and writing_error < .002 and finger_gap > .012 and clearance > .0 and clearance < .055
		"stage":
			for bone in ["Hand_Attach_R", "Hand_Attach_L", "Head"]:
				stage_gap = minf(stage_gap, _bone(bone).distance_to(s.point))
			return stage_gap > .12 and player.gait.pose.jaw > 0
		"bell":
			var tip: Vector3 = _bone("Middle_03_R") - s.point
			var radius: float = s.node.get_aabb().size.x * .5
			return (tip.slide(Vector3.UP).length() > radius or tip.y > .004) and _bone("Head").y > s.point.y
		"wish":
			return (_bone("Head") - s.marker).dot(s.forward) < 0 and is_instance_valid(props._wish._coin)
	return false
