# Run with --headless --fixed-fps 60. Use the real packed map, player and input.
extends "res://tools/walk/checks/interactions/check_seat_path.gd"

const Pose := preload("res://game/main/animation/pose.gd")
const MealProps := preload("res://game/main/activities/furniture/meals/meal_props.gd")
const ActivityController := preload("res://game/main/activities/activity_controller.gd")
var action: ActivityController


func _run() -> void:
	_start_game()
	await _ticks(6)
	action = player.activity
	space = player.get_world_3d().direct_space_state
	clearance.shape = player.get_node("Capsule").shape
	clearance.collision_mask = player.collision_mask
	if "--meals" in OS.get_cmdline_user_args():
		await _meals()
		print("Meal performance %d/%d passed" % [checks - failed, checks])
		quit(1 if failed else 0)
		return
	_inventory()
	await _use("sit", Vector3(6.36, .105, -68.3), Vector3.LEFT)
	await _use("sit", Vector3(-16.914, .099, -123.44), Vector3.RIGHT)
	await _use("read", Vector3(-32.014, .099, -127.056), Vector3.RIGHT)
	await _use("read", Vector3(-15.803, .099, -127.647), Vector3.FORWARD, true)
	await _use("eat", Vector3(-53.687, .10, -51.645), Vector3.FORWARD)
	await _use("rest", Vector3(-56.89, .45, 55.454), Vector3.RIGHT)
	await _use("rest", Vector3(-47.978, 3.95, 55.01), Vector3.BACK)
	print("Furniture %d/%d checks passed" % [checks - failed, checks])
	quit(1 if failed else 0)


func _inventory() -> void:
	var counts := {"sit": 0, "read": 0, "rest": 0, "eat": 0}
	var trays := {}
	var supports := {}
	var beds := 0
	var bays := 0
	for spot in action.furniture_index.spots:
		counts[spot.kind] += 1
		if spot.kind != "read":
			var host: MeshInstance3D = spot.host
			var local := host.to_local(spot.point)
			var key := [host.mesh, local.snapped(Vector3.ONE * .001)]
			if not supports.has(key):
				supports[key] = true
				_check(_supported(host.mesh, local), "missing surface on %s at %s" % [host.mesh.resource_name, local])
		if spot.kind == "eat":
			trays[spot.tray] = true
			var offset: Vector3 = spot.tray.global_position - spot.point
			_check(offset.dot(spot.forward) > .24 and offset.length() < .70,
					"meal within reach of the chair at %s" % spot.point)
			_check(_reachable(spot), "reachable meal at %s" % spot.point)
		elif spot.kind == "rest":
			if not spot.host.mesh.resource_name.begins_with("Ward"):
				beds += 1
			_check(_resolves(spot, spot.approach), "reachable bed at %s" % spot.point)
		elif spot.host.mesh.resource_name.begins_with("Stacks"):
			bays += 1
			_check(_reachable(spot), "reachable library shelf at %s" % spot.point)
	print("Packed furniture ", counts)
	_check(trays.size() == 97 and counts.eat == 97, "every canteen meal paired once")
	_check(beds == 512 and counts.rest == 515, "all dorm and clinic beds")
	_check(bays == 222, "both bays of all 111 bookcases")
	_check(counts.sit >= 3600 and counts.read >= 1100, "seat and book coverage")
	player.position = Vector3(6.36, 1.2, -68.3)
	_check(action.furniture_index.nearest(player, Vector3.LEFT).is_empty(), "no interaction a metre above floor")
	player.position = Vector3(0, .04, -68.3)
	_check(action.furniture_index.nearest(player, Vector3.RIGHT).is_empty(), "no distant interaction")


# Sample nearby as well as at the center, which can land in a gap between
# two bench slats. Use render triangles because collision simplifies upholstery.
func _supported(mesh: Mesh, local: Vector3) -> bool:
	var faces := mesh.get_faces()
	for offset in [Vector3(.004, .037, .0055), Vector3(.04, .037, .04), Vector3(-.045, .037, .04)]:
		var start: Vector3 = local + offset
		var end := start + Vector3.DOWN * .074
		for i in range(0, faces.size(), 3):
			if Geometry3D.segment_intersects_triangle(start, end, faces[i], faces[i + 1], faces[i + 2]) != null:
				return true
	return false


# Search for one clear approach around the exact place. A table, raised booth
# or adjacent chair may prevent a straight approach from the nominal point.
func _reachable(spot: Dictionary) -> bool:
	for distance in [.72, .50, .94, 1.14, 1.23]:
		for index in 12:
			var aim: Vector3 = spot.forward.rotated(Vector3.UP, index * TAU / 12)
			var p: Vector3 = spot.marker - aim * distance
			p.y = spot.floor
			if _resolves(spot, p):
				return true
	return false


func _resolves(spot: Dictionary, p: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * .32, p + Vector3.DOWN * .22, 1)
	var hit := space.intersect_ray(ray)
	if not hit or absf(hit.position.y - spot.floor) > .16:
		return false
	player.global_position = hit.position
	clearance.transform = player.get_node("Capsule").global_transform.translated(.03 * Vector3.UP)
	if not space.intersect_shape(clearance, 1).is_empty():
		return false
	var aim: Vector3 = (spot.marker - player.global_position).slide(Vector3.UP).normalized()
	var nearest := action.furniture_index.nearest(player, aim)
	return nearest.get("point") == spot.point


func _use(kind: String, position: Vector3, forward: Vector3, loose := false) -> void:
	player.reset_position()
	player.position = position
	player.facing.rotation.y = atan2(forward.x, forward.z)
	await _ticks(10)
	var start := player.position
	var spot := action.nearby()
	_check(spot.get("kind") == kind, "approach %s at %s" % [kind, start])
	if spot.get("kind") != kind:
		return
	var original: Mesh = spot.book.host.mesh if kind == "read" else spot.host.mesh
	_check(not action.prompt().is_empty() and action.target.get("slot") == spot.slot, "prompt for " + kind)
	_tap(KEY_E)
	await _ticks(1)
	var ticks := ceili(action.furniture.duration * Engine.physics_ticks_per_second) + 5
	await _ticks(ticks + (ceili(MealProps.DURATION * Engine.physics_ticks_per_second) + 6 if kind == "eat" else 0))
	_check(action.mode == ActivityController.Mode.FURNITURE and action.furniture.weight == 1.0, "enter " + kind)
	if kind == "read":
		_check(action.furniture.reading.book.visible and not spot.book.available() and spot.get("loose", false) == loose,
				"pick up the selected book")
		_check(not spot.book.host.visible or spot.book.host.mesh != original, "source has a gap")
	else:
		var target: Vector3 = spot.point
		target.y = spot.floor
		if spot.has("route"):
			target = spot.route.seat + spot.route.rest_pull
		_near(target, "anchor " + kind)
	if kind == "eat":
		_check(action.furniture.finished and spot.tray.visible and spot.tray.get_meta("eaten", false) and spot.tray.mesh != spot.serving, "finished meal")
	_tap(KEY_E)
	await _ticks(ticks)
	_check(action.mode == ActivityController.Mode.GROUND and spot.host.visible, "exit " + kind)
	_near(start, "return from " + kind)
	_check(spot.host.global_transform.is_equal_approx(spot.frame), "restore placement " + kind)
	if kind == "read":
		_check(spot.book.available() and spot.book.host.mesh == original, "return to the same source")
	if kind == "eat":
		_check(action.nearby().get("kind") == "sit", "empty place switches to sit")


# --meals [--rig name] uses the real dining chair, booth and high stool.
# Read back the applied skeleton, including the facial and outfit passes.
const CHAIRS := {"Grilled": "Counter", "Rolled": "Seat", "Vegetable": "Salon"}
const DT := 1.0 / 60
var _rig: Skeleton3D
var _frame: Transform3D
var _peak := 0.
var _wrist := 0.
var _lip := 0.
var _grip := 0.
var _jaw := 0.
var _table := INF
var _elbow := INF
var _tray := INF
var _left := INF
var _outer := INF
var _finger := Vector2(INF, 0.)
var _left_wrist := .0
var _left_bowl := INF
var _crossing := INF
var _knee := INF
var _dish := INF
var _tip_step := 0.
var _open := Vector2(INF, 0)
var _chew := Vector2(INF, 0)
var _deliveries := 0
var _runs := 0


# Private Blender takes retain the moving support and all visible parts
# of the meal. The booth contains its own tabletop in the host mesh.
const Record := preload("res://tools/walk/motion/record/activity_record.gd")
const WIDE_SLEEVES := ["air-groove", "el-condor-pasa", "seiun-sky", "twin-turbo",
		"satono-diamond", "oguri-cap", "matikane-tanhauser"]


func _record_places(args: PackedStringArray) -> void:
	var dest := args.find("--record-places") + 1
	if dest >= args.size() or args[dest].begins_with("--") or not args.has("--props"):
		_check(false, "expected --record-places DIR --props")
		return
	var settings := {}
	for raw in furniture.spots:
		if raw.kind != "eat":
			continue
		var key: String = raw.host.mesh.resource_name.get_slice("/", 0).strip_edges()
		if settings.has(key):
			continue
		var route := _find_route(raw)
		if route.is_empty():
			continue
		var place := raw.duplicate()
		place.route = route
		place.forward = route.forward
		place.table = _tabletop(place)
		_check(place.table != null or key == "Salon", "table support for " + key)
		settings[key] = place
	_check(settings.size() == 4, "counter, round table, refectory and booth")
	for slug in WIDE_SLEEVES:
		var index: int = player.roster.find(slug)
		_check(index >= 0, "installed rig " + slug)
		if index < 0:
			continue
		player.gait.reset()
		player.select_character(index)
		var rec := Record.new()
		rec.bind(player.model, player.gait.pose, slug, args[dest], true)
		for key in settings:
			rec.begin(key)
			_record_place(settings[key], rec)
			_check(rec.peaks[key][0] <= 20, "%s %s joint budget" % [slug, key])
		rec.finish()
		rec.report()
		_check(not rec.invalid, "complete capture " + slug)
		await physics_frame


func _tabletop(place: Dictionary) -> MeshInstance3D:
	for node in place.host.get_parent().get_children():
		var part := node as MeshInstance3D
		if not part or not part.mesh or part == place.host:
			continue
		var label := part.mesh.resource_name.get_slice("/", 0).strip_edges()
		if label in ["Table", "Serving island", "Garden refectory"]:
			var bounds := part.global_transform * part.get_aabb()
			if bounds.grow(.10).has_point(place.tray.global_position):
				return part
	return null


func _record_place(place: Dictionary, rec: Record) -> void:
	var meal := action.furniture
	player.gait.reset()
	player.global_position = place.route.path[0]
	player.facing.rotation.y = atan2(place.forward.x, place.forward.z)
	meal.start(place)
	var steps := ceili(meal.duration / DT)
	var hold := ceili(MealProps.DURATION / DT) + 34
	for tick in 2 * steps + hold + 2:
		if tick == steps + hold:
			meal.release()
		var live := meal.tick(DT, Vector2.ZERO, Vector3.ZERO)
		var extra := {"weight": meal.weight, "bend": meal.seating.bend, "elapsed": meal.elapsed}
		rec.stage.frame(extra, player.facing)
		rec.stage.furniture(place, meal)
		if place.table:
			rec.stage._add("Table", place.table)
		rec.capture(player.facing.global_transform, extra)
		if not live:
			break
	_check(not meal.active and place.tray.has_meta("eaten"), "full meal and return to aisle")
	meal.reset()
	place.tray.mesh = place.serving
	place.tray.remove_meta("eaten")


func _meals() -> void:
	player.set_physics_process(false)
	furniture = action.furniture_index
	capsule = player.get_node("Capsule")
	var args := OS.get_cmdline_user_args()
	if args.has("--record-places"):
		await _record_places(args)
		return
	var all_places := "--places" in args
	var settings := {}
	for raw in furniture.spots:
		if raw.kind != "eat":
			continue
		var recipe: String = raw.serving.resource_name.get_slice(" ", 0)
		if not all_places and (settings.has(recipe) or not raw.host.mesh.resource_name.begins_with(CHAIRS[recipe])):
			continue
		var route := _find_route(raw)
		if not route.is_empty():
			var spot := raw.duplicate()
			spot.route = route
			spot.forward = route.forward
			var key := "%s at %s" % [recipe, raw.point] if all_places else recipe
			settings[key] = spot
	_check(settings.size() == (97 if all_places else 3), "dining routes and support heights")
	var only := args[args.find("--rig") + 1] if args.has("--rig") else ""
	# The same chair can require a different pull on the opposite aisle.
	# Distribute the whole map over four sizes, or force a particular rig.
	var rigs := PackedStringArray(player.roster)
	if all_places:
		rigs = PackedStringArray(["tamamo-cross", "hishi-akebono", "mejiro-mcqueen", "special-week"])
	if not only.is_empty():
		rigs = PackedStringArray([only])
	var labels := settings.keys()
	for i in rigs.size():
		var slug := rigs[i]
		var index: int = player.roster.find(slug)
		_check(index >= 0, "installed rig " + slug)
		if index < 0:
			continue
		player.gait.reset()
		player.select_character(index)
		_rig = player.gait.pose.rig
		for j in range(i if all_places else 0, labels.size(), rigs.size() if all_places else 1):
			var label: String = labels[j]
			var place: Dictionary = settings[label]
			_replay(place, slug + " " + label)
			if not all_places:
				# Stagger across pickup, loaded travel, swallowing, unloaded
				# return, chewing and docking.
				var cut := fposmod(float(_runs) * .381966, 1.) * (MealProps.DURATION + 1.) - 1.
				_replay(place, slug + " cancel " + label, cut)
			_runs += 1
		await physics_frame
	_check(_runs == (97 if all_places else rigs.size() * 3) and _runs > 0, "roster coverage")
	if all_places and only.is_empty():
		await _cross_check(settings.values())
	print("Left distal height %.2f–%.2f mm, outside rim %.2f mm, side dish %.2f mm, wrist %.2f deg" %
			[1000 * _finger.x, 1000 * _finger.y, 1000 * _outer, 1000 * _left_bowl, _left_wrist])
	print("Left distal clearance during transfer %.2f mm" % [1000 * _crossing])
	print("Meals ", _runs, " complete + ", 0 if all_places else _runs, " cancelled, ", _deliveries, " deliveries")
	print("Max lip error %.4f mm, palm error %.4f mm, jaw %.3f, wrist %.3f deg, peak %.3f deg/tick" %
			[1000 * _lip, 1000 * _grip, _jaw, _wrist, _peak])
	_check(_jaw >= .5 and _jaw < .75 and _open.x > .005 and _open.y < .010, "moderate opening at delivery")
	print("Chew travel %.3f–%.3f mm" % [1000 * _chew.x, 1000 * _chew.y])
	print("Lip separation %.3f–%.3f mm, max tip step %.3f mm, min bowl separation %.3f mm" %
			[1000 * _open.x, 1000 * _open.y, 1000 * _tip_step, 1000 * _dish])
	print("Minimum offsets (mm) table %.3f, elbow %.3f, tray %.3f, left palm %.3f, knee below %.3f" %
			[1000 * _table, 1000 * _elbow, 1000 * _tray, 1000 * _left, 1000 * _knee])


func _at(bone: String) -> Vector3:
	return _frame * _rig.get_bone_global_pose(_rig.find_bone(bone)).origin


# Conservative cylinders around the four side dishes in tray coordinates.
# A positive value separates the sampled joint from the rim or the side.
const RIMS := [Vector2(.054, .098), Vector2(.053, .066), Vector2(.038, .083), Vector2(.045, .060)]


func _bowls(point: Vector3) -> float:
	var gap := INF
	for i in RIMS.size():
		var delta: Vector3 = point - MealProps.MealMesh.DISHES[i + 1]
		var side: float = Vector2(delta.x, delta.z).length() - RIMS[i].x
		gap = minf(gap, maxf(side, point.y - RIMS[i].y))
	return gap


# The 97 real settings have one dish each. In addition to the full replays,
# put all three servings on each support at pickup, delivery and chewing.
func _cross_check(places: Array) -> void:
	var recipes := {}
	for place in places:
		recipes[place.serving.resource_name.get_slice(" ", 0)] = place.serving
	_check(recipes.size() == 3, "three distinct servings")
	var meal := action.furniture
	var frames := 0
	for i in player.roster.size():
		player.gait.reset()
		player.select_character(i)
		_rig = player.gait.pose.rig
		for place in places:
			var safe := true
			for mesh in recipes.values():
				place.tray.mesh = mesh
				player.global_position = place.route.path[0]
				meal.start(place)
				meal.weight = 1.
				for t in [.37, 1.05, 2.06]:
					meal.elapsed = t - DT
					meal.tick(DT, Vector2.ZERO, Vector3.ZERO)
					var local: Transform3D = player.facing.global_transform.affine_inverse()
					_frame = local * _rig.global_transform
					safe = _rest_clear(local * place.tray.global_transform) and safe
					# A correct height alone cannot distinguish a tabletop
					# from the empty space beyond its side edge.
					var pad: Vector3 = player.facing.to_global(_at("Ring_03_L"))
					var query := PhysicsRayQueryParameters3D.create(pad + Vector3.UP * .09,
							pad - Vector3.UP * .17, player.collision_mask, [player.get_rid()])
					var support := space.intersect_ray(query)
					safe = safe and not support.is_empty() and absf(support.position.y - place.tray.global_position.y) < .002
					frames += 1
				meal.reset()
			place.tray.mesh = place.serving
			_check(safe, "%s left hand at %s" % [player.roster[i], place.point])
		await physics_frame
	print("Left hand matrix ", frames, " samples on ", player.roster.size(), " rigs")


func _rest_clear(plate: Transform3D) -> bool:
	var local := plate.affine_inverse()
	var height := INF
	var outside := INF
	var bowls := INF
	for finger in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
		var end := local * _at(finger + "_03_L")
		height = minf(height, end.y * plate.basis.y.length())
		outside = minf(outside, (-end.x - .2175) * plate.basis.x.length())
		bowls = minf(bowls, _bowls(end) * plate.basis.y.length())
	var w := _at("Wrist_L")
	var angle := rad_to_deg((w - _at("Elbow_L")).angle_to(_at("Middle_01_L") - w))
	_left_wrist = maxf(_left_wrist, angle)
	_finger.x = minf(_finger.x, height)
	_finger.y = maxf(_finger.y, height)
	_outer = minf(_outer, outside)
	_left_bowl = minf(_left_bowl, bowls)
	# A covered hand rests on the cuff. Measure the underlying finger bones
	# relative to that extra thickness, not the visible garment surface.
	var thin: float = height - player.gait.pose.table_rest.x
	return angle < 32 and thin > .012 and thin < .024 and outside > .009 and bowls > .012


func _replay(place: Dictionary, label: String, cut := INF) -> void:
	var meal := action.furniture
	var pose := player.gait.pose as Pose
	player.gait.reset()
	player.global_position = place.route.path[0]
	player.facing.rotation.y = atan2(place.forward.x, place.forward.z)
	meal.start(place)
	var props := meal.props
	var previous := pose.turns.duplicate()
	var worst := 0.
	var joint := ""
	var bites := 0
	var chew_low := [INF, INF, INF, INF]
	var chew_high := [0., 0., 0., 0.]
	var smiles := [0., 0., 0., 0.]
	var squints := [0., 0., 0., 0.]
	var carrying := false
	var complete := false
	var contact := 0.
	var air := INF
	var wrist := 0.
	var mouth := 0.
	var left := INF
	var resting := true
	var crossing := INF
	var knee := INF
	var elbow := INF
	var tray := INF
	var bowls := INF
	var lateral := INF
	var last_tip := Vector3.INF
	var jump := 0.
	var elapsed := 0.
	for tick in ceili((2. * meal.duration + MealProps.DURATION + .5) / DT):
		if not meal.returning() and (elapsed >= meal.duration + cut or meal.finished):
			meal.release()
		elapsed += DT
		var live := meal.tick(DT, Vector2.ZERO, Vector3.ZERO)
		for bone in pose.turns:
			if not previous.has(bone):
				continue
			var angle := rad_to_deg(pose.turns[bone].angle_to(previous[bone]))
			if angle > worst:
				worst = angle
				joint = "%s@%d" % [bone, tick]
		previous = pose.turns.duplicate()
		if not live:
			break
		complete = complete or meal.finished
		# The left hand crosses the table edge before the chopsticks
		# leave their rack and again after docking. Include both transfers.
		_frame = player.facing.global_transform.affine_inverse() * _rig.global_transform
		if meal.seating.seated > 0 and not meal.finished:
			var front: float = place.route.front + player.facing.to_local(place.point).z
			var surface: float = player.facing.to_local(place.tray.global_position).y
			for digit in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
				var pad := _at(digit + "_03_L")
				crossing = minf(crossing, maxf(front - pad.z, pad.y - surface))
		if not props.sticks.visible:
			continue
		var tip := props.sticks.position
		if last_tip.is_finite():
			jump = maxf(jump, last_tip.distance_to(tip))
		last_tip = tip
		var turns := MealProps.turns_at(meal.elapsed)
		var portion := floori(turns)
		var phase := turns - portion
		if is_inf(cut) and phase >= .50 and phase <= .80:
			var gap := _at("Mouth_up_01_C").distance_to(_at("Mouth_bottom_01_C"))
			chew_low[portion] = minf(chew_low[portion], gap)
			chew_high[portion] = maxf(chew_high[portion], gap)
			smiles[portion] = maxf(smiles[portion], player.gait.face.smile)
			# Ignore spontaneous blinks when measuring the deliberate squint.
			squints[portion] = maxf(squints[portion], pose.shut)
		if props.on_rest(meal.seating.seated, turns) == 0.:
			contact = maxf(contact, props.grip().distance_to(_at("Hand_Attach_R")))
		if carrying and not props.bite.visible and not meal.returning():
			var top := _at("Mouth_up_01_C")
			var bottom := _at("Mouth_bottom_01_C")
			var lips := top.lerp(bottom, .5)
			_open.x = minf(_open.x, top.distance_to(bottom))
			_open.y = maxf(_open.y, top.distance_to(bottom))
			mouth = maxf(mouth, tip.distance_to(lips))
			bites += 1
		carrying = props.bite.visible
		_jaw = maxf(_jaw, pose.jaw)
		var plate: Transform3D = player.facing.global_transform.affine_inverse() * place.tray.global_transform
		var local := plate.affine_inverse()
		var edge: float = place.route.front + player.facing.to_local(place.point).z
		var palm := _at("Hand_Attach_L")
		if props.hold(meal.seating.seated, turns) == 1.:
			resting = _rest_clear(plate) and resting
		left = minf(left, palm.y - plate.origin.y)
		lateral = minf(lateral, palm.x - plate.origin.x)
		for side in ["L", "R"]:
			knee = minf(knee, plate.origin.y - _at("Knee_" + side).y)
			var e := _at("Elbow_" + side)
			var w := _at("Wrist_" + side)
			var h := _at("Hand_Attach_" + side)
			for digit in ["Thumb", "Index", "Middle", "Ring", "Pinky"]:
				var end := local * _at(digit + "_03_" + side)
				bowls = minf(bowls, _bowls(end) * plate.basis.y.length())
			if side == "R":
				wrist = maxf(wrist, rad_to_deg((w-e).angle_to(_at("Middle_01_R")-w)))
			# The elbow may also stay safely on the aisle side of the edge.
			elbow = minf(elbow, maxf(edge - e.z, e.y - plate.origin.y))
			# Sample both segments and the final palm against the front
			# edge, then the rotated, scaled footprint of this tray.
			for j in 13:
				var point := e.lerp(w, j / 10.) if j <= 10 else w.lerp(h, (j - 10) * .5)
				if point.z >= edge:
					air = minf(air, point.y - plate.origin.y)
				var t := local * point
				if absf(t.x) <= .2175 and absf(t.z) <= .145:
					bowls = minf(bowls, _bowls(t) * plate.basis.y.length())
					tray = minf(tray, t.y * plate.basis.y.length())
	_check(not meal.active and not props.sticks.visible and not props.bite.visible, label + " stand and dock")
	_check(worst <= 20., "%s %s rotation %.3f" % [label, joint, worst])
	_check(complete == is_inf(cut) and complete == place.tray.get_meta("eaten", false), label + " finish state")
	if complete:
		_check(air < INF and elbow < INF and tray < INF and bowls < INF, label + " measured table and serving")
		_check(bites == 4 and mouth < .002, "%s %d deliveries lip gap %.4f" % [label, bites, mouth])
		for i in MealProps.MealMesh.MOUTHFULS:
			var travel: float = chew_high[i] - chew_low[i]
			_check(travel > .0006 and travel < .003 and smiles[i] > .25,
					"%s bite %d chew %.4f smile %.2f" % [label, i + 1, travel, smiles[i]])
			_chew.x = minf(_chew.x, travel)
			_chew.y = maxf(_chew.y, travel)
		_check(squints.min() < .35 and squints.max() > .5 and squints.max() < .95,
				"%s varying soft squints %s" % [label, squints])
		_deliveries += bites
		place.tray.mesh = place.serving
		place.tray.remove_meta("eaten")
	else:
		_check(place.tray.mesh == place.serving, label + " restore interrupted meal")
	_check(jump < .06 and contact < .002, "%s tip step %.4f grip %.4f" % [label, jump, contact])
	_crossing = minf(_crossing, crossing)
	_check(crossing > .009, "%s crossing table edge %.4f" % [label, crossing])
	_check(resting, label + " relaxed left fingers outside tray")
	_check(left > .028 and lateral > .15, "%s left palm %.4f offset %.4f" % [label, left, lateral])
	_check(air > .009 and elbow > .026 and tray > .009 and knee > .04,
			"%s air %.4f elbow %.4f tray %.4f knee %.4f" % [label, air, elbow, tray, knee])
	_check(bowls > .0, "%s bowl gap %.5f" % [label, bowls])
	_check(wrist < 32, "%s hand/forearm %.2f" % [label, wrist])
	_dish = minf(_dish, bowls)
	_tip_step = maxf(_tip_step, jump)
	_grip = maxf(_grip, contact)
	_peak = maxf(_peak, worst)
	_lip = maxf(_lip, mouth)
	_wrist = maxf(_wrist, wrist)
	_table = minf(_table, air)
	_tray = minf(_tray, tray)
	_elbow = minf(_elbow, elbow)
	_left = minf(_left, left)
	_knee = minf(_knee, knee)
