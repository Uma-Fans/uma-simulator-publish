# Exercise transfers which combine the normal capsule, proximity, poses and
# camera. Run from the project root with --headless --fixed-fps 60.
extends "res://tools/walk/checks/interactions/check_seat_path.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")
const ActivityController := preload("res://game/main/activities/activity_controller.gd")
const FurnitureActivity := preload("res://game/main/activities/furniture/furniture_activity.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const BOOK := Vector3(-15.803, 0.099, -127.647)
const DECK := Vector3(144, 1.73, -44.0)
var action: ActivityController
var max_grip := 0.0
var max_turn := 0.0


func _run() -> void:
	_start_game()
	action = player.activity
	await _ticks(10)
	var start := player.position
	for key in [KEY_B, KEY_L, KEY_T, KEY_K, KEY_E, KEY_C]:
		_tap(key)
		await _ticks(3)
		_check(action.mode == ActivityController.Mode.GROUND and player.position.distance_to(start) < 0.012,
				"no equipment, travel or activity at spawn with " + OS.get_keycode_string(key))
		if key == KEY_B:
			_check(player.process_mode == Node.PROCESS_MODE_DISABLED,
					"career book leaves free practice paused")
			_tap(KEY_B)
			await _ticks(2)
			_check(player.process_mode == Node.PROCESS_MODE_INHERIT, "closing the book restores campus controls")
	await _jump()
	await _walk_through()
	await _water()
	await _prompt()
	await _reading()
	await _meal()
	await _bed()
	await _chopstick_contacts()
	print("Peak book grip error %.2f mm, swimming arm change %.2f deg/tick" % [max_grip * 1000, rad_to_deg(max_turn)])
	print("Interactions %d/%d checks passed" % [checks - failed, checks])
	quit(1 if failed else 0)


func _stand_at(at: Vector3, direction := Vector3.FORWARD) -> void:
	_tap(KEY_R)
	player.global_position = at
	player.facing.rotation.y = atan2(direction.x, direction.z)
	await _ticks(12)


func _jump() -> void:
	var start := player.position
	_tap(KEY_SPACE)
	await _ticks(19)
	var rise := player.position.y - start.y
	_check(rise > 0.90 and rise < 0.96 and not player.is_on_floor(), "Space jumps from rest")
	_tap(KEY_SPACE)
	await _ticks(8)
	_check(player.velocity.y < -2.0, "no double jump")
	await _ticks(23)
	_check(player.is_on_floor() and not player.ground.airborne, "land on paving")
	_near(start, "same footprint")
	_key(KEY_W, true)
	_tap(KEY_SPACE)
	await _ticks(34)
	_tap(KEY_SPACE)
	await _ticks(11)
	_check(player.velocity.y > 2.0 and player.position.z < start.z - 1.4, "buffered jump while moving")
	_key(KEY_W, false)
	await _ticks(50)
	_check(player.is_on_floor(), "return to floor after second jump")


# Reverse the panel before the first reach has completed. At walking
# pace the player must keep progressing on every tick of both gestures.
func _walk_through() -> void:
	await _stand_at(Vector3(8.527, .12, -119.82))
	player.orbit.rotation.y = 0
	var panel = action.target.get("node")
	_check(action.target.get("kind") == "door", "classroom walk-through target")
	if action.target.get("kind") != "door":
		return
	var peak := 0.0
	var step := INF
	for i in 106:
		if i == 5 or i == 92:
			_key(KEY_W, i == 5)
		if i in [8, 27]:
			_tap(KEY_E)
		var before := player.position.z
		var previous: Dictionary = player.gait.pose.turns.duplicate()
		await physics_frame
		if i in [10, 29]:
			_check(panel.want_open == (i == 29) and player.gait.gesture.kind == player.gait.Gesture.Kind.DOOR,
					"moving reach follows door reversal")
		if i > 6 and i < 92:
			step = minf(step, before - player.position.z)
		for bone in previous:
			var angle: float = previous[bone].angle_to(player.gait.pose.turns.get(bone, Quaternion.IDENTITY))
			peak = maxf(peak, rad_to_deg(angle))
	print("Walking reversal peak ", peak, " deg/tick, minimum forward step ", step, " m")
	_check(step > .03 and player.position.z < -122.6, "door gesture allows uninterrupted movement")
	_check(peak > 0 and peak < 20, "continuous walk-through and release")


func _water() -> void:
	await _stand_at(Vector3(148.38, 1.73, -44.39))
	_check(not action.pool.available(), "clear the block before sweeping the arms")
	# Standing on the board should not divert the start sideways into a
	# gap on the lower deck, even when first facing across the pool.
	for lane in 6:
		var centre := 144.0 + (lane - 2.5) * action.pool.entry.LANE
		await _stand_at(Vector3(centre, 2.29, -44.27), Vector3.RIGHT if lane % 2 else Vector3.FORWARD)
		_tap(KEY_E)
		await _ticks(21)
		_check(action.pool.active and absf(player.position.x - centre) < .005
				and player.position.y > 2.21, "push off board %d" % lane)
		await _surface()
		_check(action.pool.swimming() and absf(player.position.x - centre) < .01, "surface in lane %d" % lane)
	await _stand_at(DECK)
	_check(action.nearby().get("kind") == "swim", "pool prompt")
	_tap(KEY_E)
	await _surface()
	_check(action.mode == ActivityController.Mode.SWIM and absf(player.position.x - 144) >= 0.7, "enter beside the lane rope")
	if action.mode != ActivityController.Mode.SWIM:
		return
	var idle := player.position
	await _ticks(42)
	_near(idle, "tread in place")
	_key(KEY_W, true)
	var rig: Skeleton3D = player.gait.pose.rig
	var arm := rig.find_bone("Arm_L")
	var prior := rig.get_bone_pose_rotation(arm)
	for i in 295:
		if i == 190:
			_key(KEY_W, false)
		await physics_frame
		var q := rig.get_bone_pose_rotation(arm)
		max_turn = maxf(max_turn, q.angle_to(prior))
		prior = q
	_check(max_turn < deg_to_rad(27), "continuous tread, stroke and coast")
	_check(player.position.z < idle.z - 6.0 and player.position.z > idle.z - 7.0, "move along the lane")
	_tap(KEY_E)
	await _ticks(50)
	_check(action.mode == ActivityController.Mode.SWIM, "no mid-water exit")
	_tap(KEY_TAB)
	await _ticks(4)
	_check(action.mode == ActivityController.Mode.SWIM and player.facing.visible, "swimmer rebind")
	_key(KEY_D, true)
	await _ticks(298)
	_key(KEY_D, false)
	await _ticks(36)
	_check(player.position.x > 150.4 and player.position.x < 151.1, "swimming stays in basin")
	await _exit_pool("east")
	for edge in [
		["west rail", Vector3(136.04, 1.74, -45.84), Vector3.RIGHT],
		["north", Vector3(142.75, 1.74, -70.0), Vector3.BACK],
		["south", DECK, Vector3.FORWARD],
	]:
		await _stand_at(edge[1], edge[2])
		_tap(KEY_E)
		await _surface()
		_check(action.mode == ActivityController.Mode.SWIM, "enter from " + edge[0])
		# The glide ends beyond arm's reach. Swim back to the original wall.
		player.orbit.rotation.y = atan2(edge[2].x, edge[2].z)
		_key(KEY_W, true)
		for i in 190:
			await physics_frame
			if action.pool.edge_distance(action.pool.basin.to_local(player.position)) <= 1.08:
				break
		_key(KEY_W, false)
		await _ticks(32)
		await _exit_pool(edge[0])
	for leap in [false, true]:
		await _stand_at(DECK + Vector3.BACK * 0.51)
		_key(KEY_W, true)
		if leap:
			_tap(KEY_SPACE)
		var peak := 0.0
		var joint: StringName
		for i in 106:
			var previous: Dictionary = player.gait.pose.turns.duplicate()
			await physics_frame
			if action.mode != ActivityController.Mode.SWIM:
				continue
			for bone: StringName in player.gait.pose.turns:
				var before: Quaternion = previous.get(bone, Quaternion.IDENTITY)
				var angle := rad_to_deg(before.angle_to(player.gait.pose.turns[bone]))
				if angle > peak:
					peak = angle
					joint = bone
		print("Automatic entry (jump ", leap, ") peak ", peak, " deg/tick on ", joint)
		_check(peak < 20, "smooth automatic pool entry")
		_key(KEY_W, false)
		_check(action.mode == ActivityController.Mode.SWIM, "automatic water entry, jump = %s" % leap)
	_tap(KEY_R)
	await _ticks(15)
	_check(action.mode == ActivityController.Mode.GROUND and player.is_on_floor(), "reset from pool")


func _surface() -> void:
	# The input is consumed by the player's next physics tick.
	await _ticks(2)
	var steps := ceili(action.pool.entry.approach_time * 60.0)
	for tick in (145 + steps):
		await physics_frame
		if action.pool.swimming():
			break
	_check(action.pool.swimming(), "entry completes at surface")


func _exit_pool(edge: String) -> void:
	_tap(KEY_E)
	await _ticks(55)
	_check(action.mode == ActivityController.Mode.GROUND and player.is_on_floor()
			and absf(player.position.y - 1.661) < 0.025 and not action.pool.inside(player.position), "exit to " + edge)


func _prompt() -> void:
	await _stand_at(Vector3(8.15, .105, -68.3), Vector3.LEFT)
	player.orbit.rotation.y = PI * .5
	_check(action.prompt().is_empty(), "no remote prompt")
	_key(KEY_SHIFT, true)
	_key(KEY_W, true)
	for n in 25:
		await physics_frame
		if action.target.get("kind") == "sit":
			break
	var selected := action.target
	_check(action.prompt() == I18n.t("campus.action.sit") and player.velocity.length() > 5, "approach prompt while running")
	_tap(KEY_E)
	await _ticks(1)
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	_check(action.mode == ActivityController.Mode.FURNITURE and action.target.is_empty()
			and selected.get("slot") == action.furniture.spot.get("slot"), "E locks the displayed bench place")
	_tap(KEY_R)
	await _stand_at(Vector3(-16.914, .099, -123.44), Vector3.RIGHT)
	var chair := action.target
	_check(chair.get("kind") == "sit", "classroom chair identified")
	if chair.get("kind") == "sit":
		var body := chair.host.get_node("ChairClearance") as StaticBody3D
		var before := body.global_transform
		var shadow := chair.host.get_node_or_null("Footprint") as Decal
		var at_rest := shadow.global_transform if shadow else Transform3D.IDENTITY
		_tap(KEY_E)
		await _ticks(49)
		var offset: Vector3 = chair.host.global_position - chair.frame.origin
		_check(offset.length() > .15 and (body.global_position - before.origin).distance_to(offset) < .001,
				"chair and its physics body withdraw together")
		_check(shadow and shadow.is_visible_in_tree() and (shadow.global_position - at_rest.origin).distance_to(offset) < .001,
				"contact shadow follows the chair on the floor")
		_tap(KEY_E)
		await _ticks(55)
		_check(chair.host.global_transform.is_equal_approx(chair.frame) and body.global_transform.is_equal_approx(before),
				"cancel restores chair and physics")
		_check(shadow and shadow.global_transform.is_equal_approx(at_rest), "cancel restores the chair shadow")
		_tap(KEY_E)
		await _ticks(49)
		_tap(KEY_R)
		_check(chair.host.global_transform.is_equal_approx(chair.frame) and body.global_transform.is_equal_approx(before),
				"reset restores chair and physics")
		_check(shadow and shadow.global_transform.is_equal_approx(at_rest), "reset restores the chair shadow")
	await _stand_at(BOOK)
	var spot := action.target
	_check(spot.get("kind") == "read" and action.prompt() == I18n.t("campus.action.read"), "read prompt")
	if spot.get("kind") != "read":
		return
	spot.book.host.hide()
	_tap(KEY_E)
	await _ticks(1)
	_check(action.mode == ActivityController.Mode.GROUND and action.target.get("node") != spot.book.host,
			"no stale selection or substitute action for hidden book")
	spot.book.host.show()
	await _ticks(2)
	_tap(KEY_E)
	await _ticks(15)
	spot.book.host.hide()
	await _ticks(105)
	_check(not action.furniture.reading.book.visible and action.mode == ActivityController.Mode.GROUND, "no phantom pickup")
	spot.book.host.show()


func _reading() -> void:
	await _stand_at(BOOK)
	var spot := action.nearby()
	_check(spot.get("loose", false), "desk book is a separate object")
	if not spot.get("loose", false):
		return
	var active := action.furniture
	var reading := active.reading
	var original: Mesh = spot.book.host.mesh
	_tap(KEY_E)
	await _ticks(29)
	_check(not reading.book.visible and spot.book.available(), "book stays on desk during approach")
	await _ticks(19)
	_check(reading.book.visible and reading.held and not spot.book.available() and spot.book.host.visible
			and original != spot.book.host.mesh, "one real exercise book lifted from the stack")
	_tap(KEY_E)
	await _ticks(54)
	_check(not reading.book.visible and spot.book.available() and original == spot.book.host.mesh, "interrupt and put back")
	_tap(KEY_E)
	await _ticks(126)
	for i in maxi(1, player.roster.size()):
		if not player.roster.is_empty():
			player.select_character(i)
		await _ticks(1)
		var pose: Pose = player.gait.pose
		for side in ["L", "R"]:
			var hand := pose.rig.get_bone_global_pose(pose.rig.find_bone("Hand_Attach_" + side))
			var grip: Vector3 = player.facing.to_global(reading.grip(side == "L"))
			max_grip = maxf(max_grip, pose.rig.to_global(hand.origin).distance_to(grip))
	_check(max_grip < 0.002, "both hands hold the book across roster")
	# Changing models consumes one frame per installed character. Sample
	# the book's own clock so the same test includes the training rig.
	await _ticks(maxi(1, roundi((3.75 - active.elapsed) * 60)))
	_check(reading.page.visible and absf(reading.page.rotation.z + PI * .5) < .14,
			"page crosses the spine halfway through the turn")
	_tap(KEY_R)
	await _ticks(8)
	_check(not reading.book.visible and spot.book.available() and not active.active, "reset returns book")


func _meal() -> void:
	await _stand_at(Vector3(-53.687, .10, -51.645))
	var place := action.nearby()
	_check(place.get("kind") == "eat", "meal accessible")
	if place.get("kind") != "eat":
		return
	var props := action.furniture.props
	place.tray.position += Vector3.RIGHT * .25
	_tap(KEY_E)
	await _ticks(1)
	_check(action.mode == ActivityController.Mode.GROUND and action.target.get("kind") != "eat", "moved tray cancels meal prompt")
	place.tray.global_transform = place.tray_frame
	await _ticks(3)
	_tap(KEY_E)
	await _ticks(14)
	place.tray.hide()
	await _ticks(20)
	_check(action.mode == ActivityController.Mode.GROUND and not props.sticks.visible, "removed tray cancels the approach")
	place.tray.show()
	await _ticks(3)
	_tap(KEY_E)
	await _ticks(25)
	_check(place.tray.mesh == place.serving and not props.sticks.visible, "chopsticks remain on tray")
	var ticks := ceili(action.furniture.duration * 60)
	# Measure the lift from the food, before the first .10 of the bite.
	# At tick 25 the tips are already 6 cm up on the shortest seated rig.
	await _ticks(ticks - 16)
	var height := props.sticks.global_position.y
	_check(props.sticks.visible and not props.bite.visible, "chopsticks at the food before lifting")
	await _ticks(16)
	_check(props.bite.visible and props.sticks.visible and props.sticks.global_position.y > height
			and place.tray.mesh != place.serving, "chopsticks carry food from this tray")
	await _ticks(48)
	_check(not props.bite.visible and props.sticks.global_position.y > height + 0.12, "lift and eat a bite")
	_tap(KEY_E)
	await _ticks(ticks + 5)
	_check(place.tray.visible and not props.sticks.visible and place.tray.mesh == place.serving,
			"interrupted meal remains available")


func _bed() -> void:
	await _stand_at(Vector3(-56.89, .45, 55.454), Vector3.RIGHT)
	var yaw: float = player.orbit.rotation.y
	_tap(KEY_E)
	await _ticks(137)
	_check(action.mode == ActivityController.Mode.FURNITURE and player.facing.visible and player.orbit.get_hit_length() > 1.0,
			"bed visible from aisle")
	var pose: Pose = player.gait.pose
	var hip := pose.rig.get_bone_global_pose(pose.rig.find_bone("Hip"))
	var head := pose.rig.get_bone_global_pose(pose.rig.find_bone("Head"))
	var diff := pose.rig.to_global(head.origin) - pose.rig.to_global(hip.origin)
	_check(diff.z > 0.35 and diff.y < 0.25, "reclined with head at pillow")
	_tap(KEY_E)
	await _ticks(137)
	_check(absf(angle_difference(yaw, player.orbit.rotation.y)) < 0.01 and player.is_on_floor(),
			"standing restores camera")


# Resolve reach at each actual serving, including the three deeper stools.
# Sample one complete bite, leaving all food in place between independent rigs.
func _chopstick_contacts() -> void:
	var activity := action.furniture
	var worst := 0.0
	var count := 0
	furniture = action.furniture_index
	capsule = player.get_node("Capsule")
	clearance.shape = capsule.shape
	clearance.collision_mask = player.collision_mask
	space = player.get_world_3d().direct_space_state
	var settings: Array[Dictionary] = []
	for raw in furniture.spots:
		if raw.kind == "eat":
			var route := _find_route(raw)
			if route:
				var place := raw.duplicate()
				place.route = route
				place.forward = route.forward
				settings.append(place)
	for i in maxi(1, player.roster.size()):
		player.gait.reset()
		if not player.roster.is_empty():
			player.select_character(i)
		var rig: Skeleton3D = player.gait.pose.rig
		var hand := rig.find_bone("Hand_Attach_R")
		for place in settings:
			player.global_position = place.route.path[0]
			activity.start(place)
			activity.weight = 1.0
			for sample in 20:
				activity.elapsed = sample * FurnitureActivity.BITE_TIME / 20.0
				activity.tick(0.0001, Vector2.ZERO, Vector3.ZERO)
				var grip: Vector3 = player.facing.to_global(activity.props.grip())
				var palm := rig.to_global(rig.get_bone_global_pose(hand).origin)
				worst = maxf(worst, palm.distance_to(grip))
				count += 1
			activity.reset()
		await physics_frame
	_check(count == maxi(1, player.roster.size()) * 97 * 20, "every serving sampled on every rig")
	_check(worst < 0.002, "right palm stays on chopsticks throughout a bite")
	print("Chopstick contacts %d, maximum error %.3f mm" % [count, worst * 1000])
