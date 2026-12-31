extends Node3D

const Leaf := preload("res://game/main/campus/doors/leaf.gd")

var kind: String
var leaves: Array[Leaf] = []
var starts_open: bool
var want_open: bool
var progress := 0.0
var blocked := false
var duration := 0.68
var guided_by := 0
var _occupancy: PhysicsShapeQueryParameters3D


func setup(category: String) -> void:
	kind = category
	starts_open = kind not in ["roof", "stores", "french", "kitchen", "stall"]
	want_open = starts_open
	if kind == "gate":
		duration = 3.0
	elif kind in ["equipment", "pitch", "coach"]:
		duration = 1.05


func assisting() -> bool:
	return guided_by != 0


func open_pose() -> float:
	return 0.0 if starts_open else 1.0


func swept(feet: Vector3, from: float, to: float, margin := 0.) -> bool:
	var at := to_local(feet)
	for leaf in leaves:
		if leaf.sweeps(at, from, to, margin):
			return true
	return false


# Walkers collide with the doors but not with the player. Query that layer
# only for moving doors, including walkers without a loaded visual rig.
func _walker_blocked(from: float, to: float) -> bool:
	if not _occupancy:
		_occupancy = PhysicsShapeQueryParameters3D.new()
		_occupancy.collision_mask = 1 << 3
		var bounds := AABB(leaves[0].pivot, Vector3.ZERO)
		for leaf in leaves:
			var reach := leaf.rest.origin.distance_to(leaf.pivot) + leaf.travel.length()
			reach += leaf.width * maxf(1., leaf.extension) * .5 + Leaf.HALF_DEPTH
			var extent := Vector3(reach, leaf.height * .5, reach)
			bounds = bounds.expand(leaf.pivot + extent).expand(leaf.pivot - extent)
		var shape := BoxShape3D.new()
		shape.size = bounds.size
		_occupancy.shape = shape
		_occupancy.transform = global_transform * Transform3D(Basis.IDENTITY, bounds.get_center())
	for hit in get_world_3d().direct_space_state.intersect_shape(_occupancy):
		if swept(hit.collider.global_position, from, to):
			return true
	return false


func advance(feet: Vector3, delta: float) -> bool:
	var goal := 0.0 if starts_open == want_open else 1.0
	var next := move_toward(progress, goal, delta / duration)
	var t := smoothstep(0, 1, next)
	var current := smoothstep(0, 1, progress)
	blocked = progress != goal and (swept(feet, current, t) or _walker_blocked(current, t))
	if blocked:
		return false
	progress = next
	for leaf in leaves:
		leaf.apply_pose(t)
	return progress == goal


func closest(eye: Vector3) -> Vector3:
	var best := Vector3.INF
	for leaf in leaves:
		var local := leaf.to_local(eye)
		var half := leaf.box.size.x * 0.5
		var point := leaf.to_global(Vector3(clampf(local.x, -half, half), 0, 0))
		point.y = leaf.global_position.y - leaf.height / 2 + minf(1.16, leaf.height * 0.75)
		if eye.distance_squared_to(point) < eye.distance_squared_to(best):
			best = point
	return best
