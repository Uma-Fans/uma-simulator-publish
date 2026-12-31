extends "res://tools/walk/checks/activities/motion_case.gd"

var wall_edge := 0.0
var wall_boot := 0.0
var deck_boot := 0.0
var wall_presses := 0
var deck_presses := 0
var idle_slip := 0.0
var latch_gap := 0.0
var bed_gap := 0.0


func climb() -> void:
	if not _begin("climb", Vector3(24.5,.045,.7205), Vector3.FORWARD):
		return
	var wall := action.wall
	var supported := 0
	_check(wall.start(), "take hold of wall")
	for i in 230:
		if not wall.active:
			break
		wall.tick(DT, Vector2.UP, Vector3.ZERO)
		var face := wall._anchor.z - wall._pose.gap
		if player.position.y > .18 and player.position.y < .75:
			var pad := INF
			for s: String in ["L", "R"]:
				pad = minf(pad, absf(_sole("Toe_" + s, .045).z - face))
			wall_edge = maxf(wall_edge, pad)
		if wall._pose.pull > .0:
			supported += _over_edge(Vector3(0, wall._end.y - .005, face), Vector3.FORWARD, false)
		record.capture(player.facing.global_transform, {"pull":wall._pose.pull,
				"lip":wall._end.y - .005 if wall._end.is_finite() else null, "face":face})
	wall_presses += supported
	_check(supported >= 8, "palm support before bringing a boot up")
	_check(not wall.active and player.position.y > 2.2, "stand on lip")
	for i in 56:
		gait.update(DT, 0)
		record.capture(player.facing.global_transform, {"pull":1.0, "lip":wall._end.y-.005,
				"face":wall._anchor.z-wall._pose.gap})
	wall.reset()


func swim() -> void:
	if not _begin("swim", Vector3(151.92,1.74,-49), Vector3.LEFT):
		return
	var pool := action.pool
	var supported := 0
	pool.enter()
	for i in 390:
		if i == 324:
			pool.release()
		var direction := Vector3.ZERO
		if i >= 75 and i < 242:
			direction = Vector3.FORWARD
		elif i >= 254 and i < 303:
			direction = Vector3.RIGHT
		var live := pool.tick(DT, Vector2.ZERO, direction)
		if i >= 324:
			var rim := pool.basin.to_global(Vector3(pool.HALF.x, pool.DECK + .015, 0))
			supported += _over_edge(rim, Vector3.RIGHT, true)
		record.capture(player.facing.global_transform, {"water":pool.WATER,"speed":pool._speed})
		if not live:
			break
	deck_presses += supported
	_check(supported >= 5, "hands brace at pool exit")
	_check(not pool.active, "swim to wall and climb out")
	for i in 49:
		gait.update(DT, 0)
		record.capture(player.facing.global_transform, {"water":pool.WATER, "speed":0.0})
	pool.reset()


# Test actual contact markers against the solid quadrant below the rim.
func _over_edge(edge: Vector3, forward: Vector3, pool: bool) -> int:
	var supported := true
	for s: String in ["L", "R"]:
		var palm: Vector3 = player.facing.global_transform * _marker("Hand_Attach_" + s) - edge
		supported = supported and palm.dot(forward) > -.024 and absf(palm.y - .017) < .043
		for pt: Vector3 in [_sole("Ankle_" + s, -.04), _sole("Toe_" + s, .045)]:
			var depth := minf((pt - edge).dot(forward), edge.y - pt.y)
			if pool:
				deck_boot = maxf(deck_boot, depth)
			else:
				wall_boot = maxf(wall_boot, depth)
	return int(supported)


func furniture(kind: String, at: Vector3, look: Vector3, hold: int) -> void:
	if not _begin(kind, at, look):
		return
	var place := action.furniture_index.nearest(player, look)
	if place.get("kind") != kind:
		_check(false, "missing " + kind + " at " + str(at))
		return
	var activity := action.furniture
	activity.start(place)
	var steps := ceili(activity.duration / DT)
	var docked := 0
	var completed := false
	for i in (steps * 2 + hold + 2):
		if i == steps + hold:
			activity.release()
		var live := activity.tick(DT, Vector2.ZERO, Vector3.ZERO)
		if kind == "rest" and activity.weight > .48 and activity.weight < .565:
			var hand := "L" if activity._beside > 0 else "R"
			var at_hand: Vector3 = player.facing.to_global(_marker("Hand_Attach_" + hand))
			bed_gap = maxf(bed_gap, absf(at_hand.y - place.point.y - .025 * gait.pose.size))
		if kind == "eat":
			completed = completed or activity.finished
			var turns := activity.elapsed / activity.BITE_TIME
			if turns >= activity.MealProps.DOCK and turns < activity.MealProps.RELEASE and not activity.props.sticks.visible:
				docked += 1
		var extra := {}
		if export_detail:
			record.stage.frame(extra, player.facing)
			record.stage.furniture(place, activity)
			extra.weight = activity.weight
			extra.elapsed = activity.elapsed
			extra.point = [place.point.x, place.point.y, place.point.z]
			extra.bend = activity.seating.bend
			extra.host = record.transform_row(place.host.global_transform)
			if kind == "read":
				extra.book = record.transform_row(activity.reading.book.global_transform)
				extra.opening = activity.reading._opening
				extra.page = activity.reading._turn
			if kind == "eat":
				extra.sticks = record.transform_row(activity.props.sticks.global_transform)
				extra.serving = record.transform_row(place.tray.global_transform)
				extra.served = activity.props.sticks.visible
		record.capture(player.facing.global_transform, extra)
		if not live:
			break
	_check(not activity.active, kind + " returns to aisle")
	activity.reset()
	if kind == "eat":
		_check(completed and docked >= 5 and place.tray.get_meta("eaten", false), "four bites, pause on rest, leave empty dishes")
		# This isolated replay serves the same tray to the next rig.
		place.tray.mesh = place.serving
		place.tray.remove_meta("eaten")


func rest() -> void:
	if not _begin("idle"):
		return
	var pads := {}
	var shift := 0.0
	for i in 552:
		gait.update(DT, 0)
		shift = maxf(shift, absf(gait.pose.shift.x))
		for side in ["L", "R"]:
			for toe in [false, true]:
				var name: String = ("Toe_" if toe else "Ankle_") + side
				var pad := _sole(name, .045 if toe else -.04)
				if not pads.has(name):
					pads[name] = pad
				idle_slip = maxf(idle_slip, pad.distance_to(pads[name]))
		record.capture(player.facing.global_transform)
	_check(shift > .011, "idle shifts weight inside the standing footprint")


func door() -> void:
	if not _begin("door", Vector3(7.97, .119, -120.86), Vector3.FORWARD):
		return
	for i in 12:
		_ground(Vector3.ZERO)
	var manager := action.doors
	var found := manager.nearby(player.position, player.facing.global_basis.z)
	_check(found.has("node") and found.node.kind == "classroom", "reachable classroom panel")
	if not found.has("node"):
		return
	var door: Action.Doors.Door = found.node
	var gesture := gait.gesture
	var hands := {}
	var gap := INF
	for i in 120:
		if i == 8 or i == 66:
			action.refresh_target()
			action.request(Action.Command.USE)
			_check(action.mode == Action.Mode.GROUND and gesture.kind == Gait.Gesture.Kind.DOOR, "E keeps player free")
			hands[gesture.hand] = true
			if gesture._target:
				var goal: Vector3 = player.facing.to_local(gesture._target.to_global(gesture._offset))
				_check((goal.x > 0) == (gesture.hand == "L"), "near hand selected")
		manager._physics_process(DT)
		_ground(Vector3.ZERO)
		var row := {"hand":gesture.hand, "panel":door.progress}
		if gesture.kind == Gait.Gesture.Kind.DOOR:
			var latch := gesture._target.to_global(gesture._offset)
			var palm: Vector3 = player.facing.to_global(_marker("Hand_Attach_" + gesture.hand))
			row["gap"] = latch.distance_to(palm)
			gap = minf(gap, row.gap)
		if export_detail:
			record.stage.frame(row, player.facing)
			record.stage.door(door.leaves)
		record.capture(player.facing.global_transform, row)
		if i in [62, 116]:
			latch_gap = maxf(latch_gap, gap)
			gap = INF
	_check(door.want_open and is_zero_approx(door.progress), "completed close and reopen")
	_check(hands.size() == 2, "both left and right door approaches")


func greet() -> void:
	if not _begin("greet", Practice.START, Vector3.RIGHT):
		return
	var friend := Node3D.new()
	player.get_tree().root.add_child(friend)
	friend.position = player.facing.to_global(Vector3(-.65, 0, 2.3))
	var progress := 0.0
	var high := -.5
	for i in 105:
		if i == 10:
			gait.gesture.greet(player.facing, friend)
		var before := player.global_position
		_ground(Vector3.RIGHT * 2 if i >= 27 else Vector3.ZERO)
		if i > 27 and gait.gesture.kind == Gait.Gesture.Kind.GREET:
			progress += player.global_position.distance_to(before)
			high = maxf(high, _marker("Hand_Attach_R").y - _marker("Head").y)
		record.capture(player.facing.global_transform)
	_check(high > -.12 and progress > 1.2, "wave visibly while walking")
	friend.free()


func report() -> void:
	if record.peaks.has("climb"):
		print("Wall edge ", wall_edge * 1000, " mm, cap intrusion ", wall_boot * 1000,
				" mm, supported hand ticks ", wall_presses)
		_check(wall_edge < .015 and wall_boot < .001, "toe edging and high step over wall")
	if record.peaks.has("swim"):
		print("Deck intrusion ", deck_boot * 1000, " mm, supported hand ticks ", deck_presses)
		_check(deck_boot < .012, "clear the coping")
	if record.peaks.has("rest"):
		print("Mattress palm error ", bed_gap * 1000, " mm")
		_check(bed_gap < .002, "brace on the mattress during the leg swing")
	if record.peaks.has("idle"):
		print("Planted idle drift ", idle_slip * 1000, " mm")
		_check(idle_slip < .001, "motionless idle toe and heel pads")
	if record.peaks.has("door"):
		print("Nearest palm to latch, worst rig ", latch_gap * 1000, " mm")
		_check(latch_gap < .002, "reach a moving door")
