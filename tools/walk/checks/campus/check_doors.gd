# Run against the packed map with --headless --fixed-fps 60.
extends "res://tools/walk/walk_driver.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")
const Doors := preload("res://game/main/campus/doors/doors.gd")
const Door := Doors.Door
const Walker := preload("res://game/main/npc/walker.gd")
var manager: Doors


func _run() -> void:
	manager = _start_game().get_node("Doors")
	await _ticks(8)
	var start := player.position
	if "--passages" in OS.get_cmdline_user_args():
		await _passages(start)
		print("Open-leaf passages %d/%d checks passed" % [checks - failed, checks])
		quit(1 if failed else 0)
		return
	_check(manager.doors.size() == 796, "campus door count")
	for door in manager.doors:
		for leaf in door.leaves:
			_check(leaf.panel.global_transform.is_equal_approx(door.global_transform), "rest pose " + door.kind)
	await _classroom()
	player.velocity = Vector3.ZERO
	for opened in [false, true]:
		player.position = start
		for door in manager.doors:
			if door.want_open != opened:
				manager.toggle(door)
		await _ticks(185)
		for door in manager.doors:
			_verify(door, opened)
	print("Original doors %d/%d checks passed" % [checks - failed, checks])
	player.position = start
	var room: Door
	for door in manager.doors:
		if door.kind == "room":
			room = door
			break
	await _hinge(room, start)
	await _furniture(room, start)
	await _walker(room, start)
	if not "--quick" in OS.get_cmdline_user_args():
		await _survey()
	print("Doors %d/%d checks passed" % [checks - failed, checks])
	quit(1 if failed else 0)


# Two aisles run across the swing rather than through the door. At each
# reported point, first cross the threshold, then walk along the aisle in
# both directions. Use real input for all interactions and all movement.
func _passages(start: Vector3) -> void:
	for at: Vector3 in [Vector3(54.476, .393, -68.133), Vector3(-28.952, .11932, -138.214)]:
		var door: Door
		for candidate in manager.doors:
			if candidate.swept(at, candidate.open_pose(), candidate.open_pose(), .005):
				door = candidate
				break
		_check(door != null, "expected an open leaf at " + str(at))
		if not door:
			continue
		var normal := _pull_normal(door)
		var center := Vector3.ZERO
		for leaf in door.leaves:
			center += door.to_global(leaf.pose(1. - door.open_pose()).origin)
		center /= door.leaves.size()
		center.y = at.y
		await _through(door, start, at, center, -normal)
		await _through(door, start, center - normal * .65, center, normal)
		for sign_: float in [-1., 1.]:
			await _across(door, start, at, normal.cross(Vector3.UP) * sign_)


func _place(at: Vector3, heading: Vector3) -> void:
	player.global_position = at + Vector3.UP * .023
	player.velocity = Vector3.ZERO
	player.facing.rotation.y = atan2(heading.x, heading.z)
	player.orbit.rotation.y = player.facing.rotation.y + PI
	await _ticks(7)
	_check(player.is_on_floor() and player.global_position.distance_to(at) < .04, "supported start " + str(at))


func _through(door: Door, start: Vector3, at: Vector3, center: Vector3, heading: Vector3) -> void:
	player.reset_position()
	player.global_position = start
	manager.request_close(door, null)
	await _ticks(48)
	await _place(at, heading)
	_check(player.activity.target.get("node") == door and player.activity.prompt() == I18n.t("campus.action.open"),
			"opening target " + str(at))
	_tap(KEY_E)
	_key(KEY_W, true)
	var previous := player.global_position
	var first := -1
	var clearance := INF
	var uninterrupted := true
	var ticks := 0
	while ticks < 145 and (player.global_position - center).dot(heading) < .6:
		await physics_frame
		ticks += 1
		if ticks == 4:
			var pulling := heading.dot(_pull_normal(door)) < 0
			_check(player.gait.gesture._pull == pulling, "correct push or pull " + door.kind)
		var advance := (player.global_position - previous).dot(heading)
		if first < 0 and advance > .01:
			first = ticks
		if first >= 0 and advance < .003:
			uninterrupted = false
		previous = player.global_position
		for leaf in door.leaves:
			var t := smoothstep(0., 1., door.progress)
			clearance = minf(clearance, leaf.clearance(t, door.to_local(previous)))
	_key(KEY_W, false)
	# On the push side the player can be through before the hinge stops.
	await _ticks(8)
	print(door.kind, " from ", at, ": W resumed at ", first, ", crossed +0.6 m at ", ticks,
			", minimum clearance %.3f m" % clearance)
	_check(ticks < 145 and door.progress == door.open_pose() and clearance >= -.004,
			"held W through " + door.kind + " at " + str(player.global_position))
	_check(first > 0 and first <= ceili(door.duration * 60.) and uninterrupted,
			"no second stop in " + door.kind)


func _across(door: Door, start: Vector3, at: Vector3, heading: Vector3) -> void:
	player.reset_position()
	player.global_position = start
	manager.request_open(door, null)
	await _ticks(48)
	await _place(at - heading * 1.2, heading)
	_key(KEY_W, true)
	await _ticks(43)
	_key(KEY_W, false)
	_check(player.activity.target.get("node") == door and player.activity.prompt() == I18n.t("campus.action.close"),
			"aisle closing target " + str(at))
	var inside := door.swept(player.global_position, door.open_pose(), 1. - door.open_pose())
	_tap(KEY_E)
	await _ticks(52)
	_check(door.blocked == inside and not door.want_open, "aisle anti-pinch " + door.kind)
	if inside:
		# Step outside the swing, wait for the same close request to
		# finish, then return to the original straight walking line.
		var right := heading.cross(Vector3.UP).dot(_pull_normal(door)) > 0
		var steps := 21 if door.kind == "wing" else 11
		_key(KEY_D if right else KEY_A, true)
		await _ticks(steps)
		_key(KEY_D if right else KEY_A, false)
		await _ticks(52)
		_key(KEY_A if right else KEY_D, true)
		await _ticks(steps)
		_key(KEY_A if right else KEY_D, false)
	_check(not door.blocked and door.progress == 1. - door.open_pose(), "aisle clears " + door.kind)
	_key(KEY_W, true)
	await _ticks(55)
	_key(KEY_W, false)
	_check((player.global_position - at).dot(heading) > 1., "crossed aisle " + str(at))


func _verify(door: Door, opened: bool) -> void:
	var label := "%s %s at %s" % [door.kind, "open" if opened else "closed", door.leaves[0].global_position]
	_check(door.progress == (0.0 if opened == door.starts_open else 1.0), "motion " + label)
	var space := manager.get_world_3d().direct_space_state
	var reachable := false
	var capsule := PhysicsShapeQueryParameters3D.new()
	capsule.shape = player.get_node("Capsule").shape
	capsule.collision_mask = 1
	var passage := Vector3.ZERO
	for leaf in door.leaves:
		var closed := door.global_transform * leaf.pose(1.0 if door.starts_open else 0.0)
		var center := closed.origin
		passage += closed.origin - Vector3.UP * (leaf.height / 2 - 0.93)
		var normal := closed.basis.z.normalized()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(center + normal * 0.32, center - normal * 0.32, 1))
		if opened:
			_check(hit.is_empty(), "clear " + label + " hit " + str(hit.get("position")))
		else:
			_check(hit.get("collider") == leaf, "collision " + label)
		if not reachable:
			reachable = _can_reach(door, leaf, closed, capsule)
	if opened:
		# The exposed end of a pocket panel can still cover part of the frame.
		var center := passage / door.leaves.size()
		var clear := false
		var along := (door.global_transform * door.leaves[0].pose(1.0 if door.starts_open else 0.0)).basis.x
		for offset: float in [0.0, 0.21, -0.21]:
			capsule.transform.origin = center + along * offset
			if space.intersect_shape(capsule, 1).is_empty():
				clear = true
				break
		_check(clear, "capsule " + label)
	_check(reachable, "reach " + label)


func _can_reach(door: Door, leaf: Door.Leaf, closed: Transform3D, capsule: PhysicsShapeQueryParameters3D) -> bool:
	var space := manager.get_world_3d().direct_space_state
	for pose: Transform3D in [closed, leaf.global_transform]:
		for side: float in [1.0, -1.0]:
			for distance: float in [0.65, 1.2, 1.65]:
				var at := pose.origin + pose.basis.z * side * distance
				at.y -= leaf.height / 2
				var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at - Vector3.UP * 0.6, 1)
				var floor := space.intersect_ray(ray)
				if not floor or floor.normal.y < 0.7:
					continue
				at = floor.position
				capsule.transform.origin = at + Vector3.UP * 0.81
				if not space.intersect_shape(capsule, 1).is_empty():
					continue
				var facing := (leaf.global_position - at).slide(Vector3.UP).normalized()
				player.position = at
				player.facing.rotation.y = atan2(facing.x, facing.z)
				if player.activity.nearby().get("node") == door:
					return true
	return false


func _classroom() -> void:
	player.position = Vector3(8.527, 0.12, -120.4)
	player.facing.rotation.y = PI
	await _ticks(10)
	_check(player.activity.prompt() == I18n.t("campus.action.close"), "classroom prompt " + player.activity.prompt())
	_tap(KEY_E)
	await _ticks(48)
	_check(player.activity.prompt() == I18n.t("campus.action.open"), "closed classroom prompt")
	_key(KEY_W, true)
	await _ticks(48)
	_key(KEY_W, false)
	_check(player.position.z > -121.1 and player.position.z < -120.95, "closed classroom stops player at " + str(player.position))
	_tap(KEY_E)
	await _ticks(48)
	_key(KEY_W, true)
	await _ticks(10)
	_key(KEY_W, false)
	await _ticks(3)
	_check(absf(player.position.z + 121.339) < 0.1, "player in opening at " + str(player.position))
	_tap(KEY_E)
	await _ticks(48)
	_check(player.activity.prompt() == I18n.t("campus.action.aside"), "occupied doorway pauses movement " + player.activity.prompt())
	_key(KEY_W, true)
	await _ticks(28)
	_key(KEY_W, false)
	player.facing.rotation.y = 0
	await _ticks(48)
	_check(player.position.z < -122.1, "player walked into classroom")
	_check(player.activity.prompt() == I18n.t("campus.action.open"), "door finished closing from other side " + player.activity.prompt())
	_tap(KEY_E)
	await _ticks(14)
	_check(player.activity.prompt() == I18n.t("campus.action.close"), "reopen from classroom side")
	_tap(KEY_E)
	await _ticks(18)
	_check(player.activity.prompt() == I18n.t("campus.action.open"), "reverse moving panels")


func _pull_normal(door: Door) -> Vector3:
	var leaf := door.leaves[0]
	var closed := door.global_transform * leaf.pose(1. - door.open_pose())
	var swing := door.to_global(leaf.pose(door.open_pose()).origin) - closed.origin
	return closed.basis.z.normalized() * signf(swing.dot(closed.basis.z))


func _approach(door: Door, distance: float) -> Vector3:
	var leaf := door.leaves[0]
	var closed := door.global_transform * leaf.pose(1. - door.open_pose())
	var at := closed.origin + _pull_normal(door) * distance - Vector3.UP * leaf.height * .5
	var space := manager.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * .32, at - Vector3.UP * .5, 1)
	var floor := space.intersect_ray(ray)
	if not floor or floor.normal.y < .86:
		return Vector3.INF
	return floor.position


# Replay the original 60 Hz obstruction test before any movement assistance.
func _legacy_stall(door: Door, feet: Vector3) -> bool:
	var at := door.to_local(feet)
	for frame in range(1, ceili(door.duration * 60.) + 1):
		var t := smoothstep(0., door.duration, frame / 60.)
		for leaf in door.leaves:
			if leaf.obstructed(1. - t if door.starts_open else t, at):
				return true
	return false


# One real capsule per doorway, on the same layer as walkers. Keep passing
# traffic out of this self-obstruction test. NPC conflicts are tested above.
func _survey() -> void:
	var life := manager.get_node("../CampusLife")
	life.set_physics_process(false)
	for walker in life.walkers.values():
		walker.collision_layer = 0
	var hinges: Array[Door] = []
	for door in manager.doors:
		if not is_zero_approx(door.leaves[0].turn) and door.kind != "coach":
			hinges.append(door)
			manager.request_close(door, null)
	await _ticks(70)
	_check(hinges.size() == 639, "pure hinged groups")
	var probes: Dictionary[Door, CharacterBody3D] = {}
	var origins: Dictionary[Door, Vector3] = {}
	var player_trials: Array[Door] = []
	var failures := {}
	var space := manager.get_world_3d().direct_space_state
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = player.get_node("Capsule").shape
	body.collision_mask = 1
	for door in hinges:
		var at := _approach(door, .65)
		var reason := ""
		body.transform.origin = at + Vector3.UP * .802
		if not at.is_finite():
			reason = "no floor"
		elif not space.intersect_shape(body, 1).is_empty():
			# A centre ray can go through a seam in the roof. Drop the real
			# capsule at exactly the same XZ and verify where it settles.
			player_trials.append(door)
			continue
		elif not _legacy_stall(door, at):
			reason = "originally clear"
		if reason:
			reason += " " + door.kind
			failures[reason] = failures.get(reason, 0) + 1
			continue
		# The two independently operated front doors share the same
		# retreat space. Exercise them one at a time with the real player.
		if door.kind == "main":
			player_trials.append(door)
			continue
		var actor := CharacterBody3D.new()
		actor.collision_layer = 1 << 3
		actor.floor_snap_length = .24
		var capsule := CollisionShape3D.new()
		capsule.shape = body.shape
		capsule.position.y = .79
		actor.add_child(capsule)
		manager.get_parent().add_child(actor)
		actor.global_position = at + Vector3.UP * .012
		probes[door] = actor
	await _ticks(1)
	for door in probes:
		var actor := probes[door]
		actor.velocity = Vector3.DOWN
		actor.move_and_slide()
		origins[door] = actor.global_position
		manager.request_open(door, actor)
	for i in 90:
		for door in probes:
			var actor := probes[door]
			if not door.assisting():
				continue
			var step := manager.assist(actor, Vector3.ZERO, 1. / 60.)
			if step.is_zero_approx():
				continue
			actor.velocity = step + Vector3.DOWN
			actor.move_and_slide()
		await physics_frame
	var clear := 0
	var room_steps: Array[float] = []
	var maximum := 0.
	for door in probes:
		var actor := probes[door]
		var length := (actor.global_position - origins[door]).slide(Vector3.UP).length()
		if door.kind == "room":
			room_steps.append(length)
		maximum = maxf(maximum, length)
		if door.progress == door.open_pose() and not door.blocked:
			clear += 1
		else:
			var reason := "stalled " + door.kind
			failures[reason] = failures.get(reason, 0) + 1
			print("Stall ", door.kind, " ", actor.global_position, " progress ", door.progress)
		actor.free()
	var start := player.global_position
	for door in player_trials:
		await _position(door, .65, start, .13)
		var before := player.global_position
		var ray_floor := _approach(door, .65)
		body.transform.origin = before + Vector3.UP * .802
		_check(player.is_on_floor() and space.intersect_shape(body, 1).is_empty()
				and (before - ray_floor).slide(Vector3.UP).length() < .005 and _legacy_stall(door, before),
				"supported pull-side stall at the same XZ " + str(before))
		print("Player trial ", door.kind, " at ", before, ", height above ray floor ", before.y - ray_floor.y)
		_tap(KEY_E)
		await _ticks(90)
		maximum = maxf(maximum, (player.global_position - before).slide(Vector3.UP).length())
		if door.progress == door.open_pose() and not door.blocked:
			clear += 1
		else:
			var reason := "stalled " + door.kind
			failures[reason] = failures.get(reason, 0) + 1
		player.global_position = start
		manager.request_close(door, null)
		await _ticks(45)
	var valid := probes.size() + player_trials.size()
	print("Pull side .65 m, %d hinges, %d legacy stalls with room to stand, %d opened. Others " % [
			hinges.size(), valid, clear], failures)
	room_steps.sort()
	print("Retreat in %d dorm rooms: median %.3f m, maximum %.3f m. Campus maximum %.3f m" % [
			room_steps.size(), room_steps[room_steps.size() >> 1], room_steps.back(), maximum])
	_check(valid == hinges.size() and clear == valid, "all pull-side starts open")
	_check(maximum <= Doors.Passage.MAX_STEP + .01, "bounded retreat across the campus")


func _position(door: Door, distance: float, start: Vector3, drop := .015) -> void:
	player.global_position = start
	player.velocity = Vector3.ZERO
	manager.request_close(door, null)
	await _ticks(43)
	var forward := -_pull_normal(door) * signf(distance)
	player.global_position = _approach(door, distance) + Vector3.UP * drop
	player.facing.rotation.y = atan2(forward.x, forward.z)
	player.orbit.rotation.y = player.facing.rotation.y + PI
	await _ticks(17 if drop > .015 else 7)
	_check(player.activity.target.get("node") == door and not door.want_open,
			"hinge reachable at %s: %s" % [distance, player.activity.prompt()])


func _hinge(door: Door, start: Vector3) -> void:
	var normal := _pull_normal(door)
	for distance: float in [.31, .65, 1.2, -.31, -.65, -1.2]:
		await _position(door, distance, start)
		var before := player.global_position
		if absf(distance) < .7:
			_check(not player.activity.wall.available(), "cannot climb shut panel")
		if distance == .65:
			_tap(KEY_C)
			await _ticks(2)
			_check(not player.activity.wall.active, "C cannot grab the door")
		_tap(KEY_E)
		await _ticks(4)
		if distance > 0:
			_check(player.gait.gesture.kind == player.gait.Gesture.Kind.DOOR and player.gait.gesture._pull,
					"pull gesture")
		await _ticks(80)
		var step := (player.global_position - before).slide(Vector3.UP)
		print("Dormitory signed distance %.2f m: retreat %.3f m" % [distance, step.length()])
		_check(door.progress == door.open_pose() and not door.blocked,
				"hinge opens %s at %s, step %s" % [distance, before, step])
		_check(step.dot(normal) > .01 and step.length() <= Doors.Passage.MAX_STEP + .01 if distance > 0
				else step.length() < .01, "step only on pull side %s, step %s" % [distance, step])

	await _position(door, .65, start)
	_tap(KEY_E)
	await _ticks(5)
	_tap(KEY_E)
	await _ticks(48)
	_check(not door.want_open and not door.assisting() and door.progress == 1., "E reverses and cancels step")
	await _position(door, .31, start)
	var before := player.global_position
	_tap(KEY_E)
	_key(KEY_W, true)
	var through := false
	var safe := true
	var moving_early := false
	var previous := 0.
	for frame in 130:
		await physics_frame
		var moved := (player.global_position - before).dot(-normal)
		if moved > previous + .01 and door.progress != door.open_pose():
			moving_early = true
		previous = moved
		if moved > 1.:
			through = true
			break
		for leaf in door.leaves:
			if leaf.clearance(smoothstep(0, 1, door.progress), door.to_local(player.global_position)) < -.004:
				safe = false
	_key(KEY_W, false)
	_check(through and safe, "held W clears swing and crosses threshold %s, safe %s" % [player.global_position, safe])
	_check(moving_early, "forward motion resumes before the hinge reaches its stop")
	player.global_position = start
	player.velocity = Vector3.ZERO
	await _ticks(2)


func _furniture(door: Door, start: Vector3) -> void:
	await _position(door, .65, start)
	var normal := _pull_normal(door)
	var before := player.global_position
	var furniture := StaticBody3D.new()
	# A U-shaped cabinet leaves room to stand but no safe side or back step.
	for i in [-1, 0, 1]:
		var collider := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(.80, 1.2, .08) if not i else Vector3(.08, 1.2, .80)
		collider.shape = box
		collider.position = Vector3(i * .36, .60, .36 if not i else 0.)
		furniture.add_child(collider)
	manager.get_parent().add_child(furniture)
	furniture.global_position = before
	furniture.rotation.y = atan2(normal.x, normal.z)
	await _ticks(2)
	_tap(KEY_E)
	await _ticks(45)
	_check(door.blocked and door.want_open and not door.assisting(), "unsafe retreat waits")
	_near(before, "furniture prevents forced displacement", .01)
	furniture.free()
	player.global_position = start
	await _ticks(48)
	_check(not door.blocked and door.progress == door.open_pose(), "pending door resumes when clear")


func _walker(door: Door, start: Vector3) -> void:
	player.global_position = start
	manager.request_close(door, null)
	await _ticks(48)
	var walker := Walker.new()
	manager.get_parent().add_child(walker)
	var at := _approach(door, .65)
	var normal := _pull_normal(door)
	walker.place(101, "Walk", Walker.Profile.new("", "Student"), [at, at - normal * 1.8], manager, 0.)
	var repeated := false
	for frame in 170:
		walker.walk(1. / 60.)
		if door.want_open and not repeated:
			repeated = not manager.request_open(door, walker) and not manager.request_open(door, player)
		await physics_frame
		if (at - walker.position).dot(normal) > 1.2:
			break
	_check(repeated and door.want_open and walker.stalls == 0 and (at - walker.position).dot(normal) > 1.2,
			"walker requests once and passes without reversing %s" % walker.position)
	walker.position = at - normal * .65
	await _ticks(2)
	_check(manager.request_close(door, player) and not manager.request_close(door, player),
			"close request is idempotent")
	await _ticks(48)
	_check(door.blocked and not door.want_open, "closing waits for NPC")
	walker.free()
	await _ticks(48)
	_check(not door.blocked and door.progress == 1., "closing resumes after NPC leaves")
