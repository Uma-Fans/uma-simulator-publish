# Inspect the final skeleton after blending, including the approach and its
# reverse. Run at 60 Hz, separately from the all-copies geometry check.
extends "res://tools/walk/checks/interactions/check_book_sources.gd"

const Pose := preload("res://game/main/animation/pose.gd")
const FurnitureActivity := preload("res://game/main/activities/furniture/furniture_activity.gd")
const CHAIRS := [
	[Vector3(6.36, .105, -68.3), Vector3.LEFT],
	[Vector3(-16.914, .099, -123.44), Vector3.RIGHT],
	[Vector3(-53.687, .0995, -51.645), Vector3.FORWARD],
]
var activity: FurnitureActivity
var max_error := 0.0
var max_motion := 0.0
var min_hip := INF
var min_knee := INF
var min_back := INF
var min_toe := INF
var rail_error := 0.0
var rail_samples := 0


func _run() -> void:
	_start_game()
	await _ticks(6)
	player.set_physics_process(false)
	furniture = player.activity.furniture_index
	facing = player.get_node("Facing")
	activity = player.activity.furniture
	capsule = player.get_node("Capsule")
	clearance.shape = capsule.shape
	clearance.collision_mask = player.collision_mask
	space = player.get_world_3d().direct_space_state
	var books := _long_reaches()
	var tall := 0
	var short := 0
	var small := INF
	var large := 0.0
	for i in player.roster.size():
		player.gait.reset()
		player.select_character(i)
		var pose: Pose = player.gait.pose
		if pose.size < small:
			small = pose.size
			short = i
		if pose.size > large:
			large = pose.size
			tall = i
		# Include contact, withdrawal, opening and the final two-hand grip.
		for example: Array in books.values():
			_pickup(example[1], example[2], 4)
		await physics_frame
	for i in [short, tall, 0]:
		player.gait.reset()
		player.select_character(i)
		for example: Array in books.values():
			_pickup(example[1], example[2], 1)
		for pair in CHAIRS:
			_chair(pair[0], pair[1])
		_bed()
		await physics_frame
	print("Families %d, max palm error %.3f mm, max root step %.3f m" % [books.size(), 1000 * max_error, max_motion])
	print("Min clearance in m, hip %.4f, knee %.4f, back %.4f, ankle above duvet %.4f" %
			[min_hip, min_knee, min_back, min_toe])
	_check(books.size() >= 17 and max_error < .002, "grasp the mapped book before withdrawing it")
	_check(min_hip >= .107 and min_knee >= .035 and min_back >= .095, "hips, knees and back clear the seat")
	_check(rail_samples > 200 and rail_error < .002, "moving chair rail remains in the hand")
	print("Chair pulls, %d frames with %.3f mm max hand error" % [rail_samples, rail_error * 1000])
	_check(min_toe >= .035, "lift the feet before pivoting onto the mattress")
	_check(max_motion < .048, "no root pop")
	print("Body contacts %d/%d passed" % [checks - failed, checks])
	quit(1 if failed else 0)


# Select the longest typical reach in each asset family from an actual
# approach, using the same collision and targeting as the all-copies test.
func _long_reaches() -> Dictionary:
	var result := {}
	for spot in furniture.spots:
		if spot.kind != "read" or not _reachable(spot):
			continue
		var look: Vector3 = (spot.marker - player.global_position).slide(Vector3.UP).normalized()
		var place := furniture.nearest(player, look)
		if place.get("book") != spot.book:
			continue
		var distance: float = (place.marker - place.stance).distance_to(Vector3.UP * 1.17)
		var label := _label(spot.host).get_file()
		if not result.has(label) or distance > result[label][0]:
			result[label] = [distance, place, player.position]
	return result


func _joint(name: String) -> Vector3:
	var rig: Skeleton3D = player.gait.pose.rig
	return rig.to_global(rig.get_bone_global_pose(rig.find_bone(name)).origin)


func _pickup(spot: Dictionary, origin: Vector3, step: int) -> void:
	player.position = origin
	activity.start(spot)
	for n in range(39, 101, step):
		activity.weight = n * .01
		activity.tick(.00001, Vector2.ZERO, Vector3.ZERO)
		for side in ["R", "L"]:
			if side == "L" and n < 77:
				continue
			var target: Vector3 = player.facing.to_global(activity.reading.grip(side == "L"))
			max_error = maxf(max_error, target.distance_to(_joint("Hand_Attach_" + side)))
	activity.reset()


func _chair(at: Vector3, look: Vector3) -> void:
	player.position = at
	player.facing.rotation.y = atan2(look.x, look.z)
	var place := furniture.nearest(player, look)
	_check(place.has("route"), "seat at %s" % at)
	if not place.has("route"):
		return
	activity.start(place)
	var ticks := ceili(60 * activity.duration)
	var axes := Basis.looking_at(-place.forward).inverse()
	var is_bench: bool = place.host.mesh.resource_name.begins_with("Oak slats")
	for n in 2 * ticks:
		if n == ticks:
			activity.release()
		var before := player.position
		activity.tick(1.0 / 60, Vector2.ZERO, Vector3.ZERO)
		max_motion = maxf(max_motion, player.position.distance_to(before))
		var pulled: Vector3 = place.host.global_position - place.frame.origin
		if place.route.pause and activity.seating.walked < .99 and pulled.length() > .001 and pulled.distance_to(place.route.pull) > .001:
			var side := "R" if place.route.side > 0 else "L"
			var rail := activity.seating._rail + pulled
			rail_error = maxf(rail_error, rail.distance_to(_joint("Hand_Attach_" + side)))
			rail_samples += 1
		var center: Vector3 = place.point + pulled
		var hip: Vector3 = axes * (_joint("Hip") - center)
		if absf(hip.x) < .255 and absf(hip.z) < .25:
			min_hip = minf(min_hip, hip.y)
			if not is_bench:
				min_back = minf(min_back, .17 + hip.z)
		for side in ["L", "R"]:
			var knee: Vector3 = axes * (_joint("Knee_" + side) - center)
			if absf(knee.x) < .23 and knee.z >= -.20:
				min_knee = minf(min_knee, knee.z - .217)
	_check(place.host.global_transform.is_equal_approx(place.frame), "physical chair returned at %s" % at)
	_near(at, "stood in aisle")
	activity.reset()


func _bed() -> void:
	player.position = Vector3(-56.89, .45, 55.454)
	player.facing.rotation.y = PI * .5
	var place := furniture.nearest(player, Vector3.RIGHT)
	_check(place.get("kind") == "rest", "bedside approach")
	if place.get("kind") != "rest":
		return
	activity.start(place)
	var ticks := ceili(60 * activity.duration)
	for n in 2 * ticks:
		if n == ticks:
			activity.release()
		activity.tick(1.0 / 60, Vector2.ZERO, Vector3.ZERO)
		for side in ["L", "R"]:
			var ankle: Vector3 = _joint("Ankle_" + side) - place.point
			if absf(ankle.x) < .575:
				min_toe = minf(min_toe, ankle.y)
	activity.reset()
