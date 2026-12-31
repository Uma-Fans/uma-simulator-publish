extends Node3D

const Gesture := preload("res://game/main/animation/actions/gesture.gd")
const Door := preload("res://game/main/campus/doors/door.gd")
const Passage := preload("res://game/main/campus/doors/passage.gd")
const Split := preload("res://game/main/campus/doors/split.gd")
const INDEX := "res://game/main/campus/doors/panel_index.json"
const REACH := 2.0
const CELL := 4.0

var doors: Array[Door] = []
var _near := {}
var _moving: Array[Door] = []
var _guides: Dictionary[int, Passage] = {}
@onready var player: CharacterBody3D = $"../Player"


func _ready() -> void:
	var campus := $"../Campus".get_child(0)
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	if not manifest is Dictionary or not manifest.has("hosts"):
		push_error("Missing door index. Check the campus installation.")
		return
	var hosts := {}
	var occlusion: OccluderInstance3D
	for child in campus.get_children():
		if child is MeshInstance3D:
			hosts[child.get_meta("source_name")] = child
		elif child is OccluderInstance3D:
			occlusion = child
	for record in manifest.hosts:
		var split: Split = null
		for label in record.names:
			var host := hosts.get(label) as MeshInstance3D
			if not host:
				push_error("Missing door assembly: " + label)
				continue
			# pack_campus places the corresponding collider immediately after its mesh.
			var body := campus.get_child(host.get_index() + 1) as StaticBody3D
			if not body or not body.transform.is_equal_approx(host.transform):
				push_error("Missing door collision: " + label)
				continue
			var collider := body.get_child(0) as CollisionShape3D
			if not split:
				split = Split.new()
				if not split.build(host, collider, record):
					push_error("Rebuild panel_index.json for " + label)
					break
			if split.frame.get_surface_count():
				host.mesh = split.frame
			else:
				host.hide()
			collider.shape = split.solid
			var i := 0
			for group in record.groups:
				var door := Door.new()
				door.setup(group[0])
				door.transform = global_transform.affine_inverse() * host.global_transform
				add_child(door)
				doors.append(door)
				for part in group[1]:
					var leaf := Door.Leaf.new()
					leaf.setup(part, split.leaves[i])
					door.add_child(leaf)
					door.leaves.append(leaf)
					i += 1
					_index(door, leaf)
	if not occlusion or not Split.clear_occlusion(occlusion, manifest):
		push_error("Rebuild the door occluder index")


func _index(door: Door, leaf: Door.Leaf) -> void:
	# Include both ends of a slide and the full sweep of a hinged panel.
	for t in [0.0, 1.0]:
		var point := door.to_global(leaf.pose(t).origin)
		var extent := REACH + leaf.width * leaf.extension * 0.5
		for x in range(floori((point.x - extent) / CELL), floori((point.x + extent) / CELL) + 1):
			for z in range(floori((point.z - extent) / CELL), floori((point.z + extent) / CELL) + 1):
				var key := Vector2i(x, z)
				if not _near.has(key):
					_near[key] = []
				if door not in _near[key]:
					_near[key].append(door)


func nearby(at: Vector3, facing: Vector3, only: Door = null) -> Dictionary:
	var eye := at + Vector3.UP * 1.14
	var key := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	var result := {}
	var best := INF
	for door: Door in _near.get(key, []):
		if only and door != only:
			continue
		var point := door.closest(eye)
		var offset := point - eye
		var distance := offset.length()
		if absf(offset.y) > 0.94 or distance > REACH:
			continue
		var aim := facing.dot(offset.normalized())
		if aim < -0.35 and distance > 0.8:
			continue
		var score := distance - 0.45 * aim
		if score >= best:
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, point, 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if hit and hit.collider.get_parent() != door and hit.position.distance_to(point) > 0.12:
			continue
		result = {"kind": "door", "node": door, "point": point}
		best = score
	return result


func operate(door: Door, facing: Node3D, gesture: Gesture, size: float) -> void:
	var actor := facing.get_parent() as CharacterBody3D
	if door.want_open:
		request_close(door, actor)
	else:
		request_open(door, actor)
	reach(door, facing, gesture, size)


# Sample the inner face at hand height, by the free edge of a swinging
# leaf or the exposed end of a sliding pocket. Keep this in leaf space
# so the player's hand can follow it during a reversal or obstruction.
func reach(door: Door, facing: Node3D, gesture: Gesture, size: float) -> void:
	var best := INF
	var chosen: Door.Leaf
	var latch := Vector3.ZERO
	var pull := false
	var eye := facing.global_position + Vector3.UP * 1.1
	for leaf in door.leaves:
		var eye_local := leaf.to_local(eye)
		var edge := -signf((leaf.rest.affine_inverse() * leaf.pivot).x)
		if is_zero_approx(leaf.turn):
			var inward := leaf.travel if door.starts_open else -leaf.travel
			edge = signf(leaf.rest.basis.x.dot(inward))
			if not edge:
				edge = signf(eye_local.x)
		var x := maxf(0, .5 * leaf.box.size.x - .128) * edge
		var y := minf(1.06, leaf.height * .73) - leaf.height * .5
		# The two iron pulls on the classroom slider are modelled in
		# tools/tracen/teaching/rooms.py (doorwall), in the original leaf axes.
		var classroom := door.kind == "classroom"
		if classroom:
			x = edge * .317
			y = 1.247 - 1.374 + clampf(1.32 * (size - 1.037), -.145, .132)
		var depth := .0775 if classroom else .075
		var point := Vector3(x, y, depth * signf(eye_local.z))
		var distance := eye_local.distance_squared_to(point)
		if distance < best:
			best = distance
			chosen = leaf
			latch = point
			var goal := leaf.pose(0.0 if door.starts_open == door.want_open else 1.0)
			pull = door.to_global(goal * point).distance_squared_to(eye) < best
	if chosen:
		var guide := _guides.get(door.guided_by) as Passage
		if guide:
			pull = guide.pulling
		gesture.reach(facing, chosen, latch, pull, guide != null and pull)


func toggle(door: Door) -> void:
	if door.want_open:
		request_close(door, null)
	else:
		request_open(door, null)


func request_open(door: Door, actor: CharacterBody3D) -> bool:
	if door.want_open:
		return false
	door.want_open = true
	if actor:
		var id := actor.get_instance_id()
		_cancel(id)
		var guide := Passage.new()
		if guide.plan(door, actor):
			_guides[id] = guide
			door.guided_by = id
	if door not in _moving:
		_moving.append(door)
	return true


func request_close(door: Door, _actor: CharacterBody3D) -> bool:
	if not door.want_open:
		return false
	door.want_open = false
	_cancel(door.guided_by)
	if door not in _moving:
		_moving.append(door)
	return true


func _cancel(id: int) -> void:
	if _guides.has(id):
		_guides[id].door.guided_by = 0
		_guides.erase(id)


func guiding(actor: CharacterBody3D) -> bool:
	return _guides.has(actor.get_instance_id())


func assist(actor: CharacterBody3D, desired: Vector3, delta: float) -> Vector3:
	var id := actor.get_instance_id()
	if not _guides.has(id):
		return desired
	var guide := _guides[id]
	var motion := guide.motion(actor, desired, delta)
	if guide.finished:
		_cancel(id)
	return motion


func _physics_process(delta: float) -> void:
	# The operator may leave campus or start another activity mid-pull.
	if not _guides.is_empty():
		for id in _guides.keys():
			_guides[id].remaining -= delta
			if not is_instance_id_valid(id) or _guides[id].remaining <= 0.:
				_cancel(id)
	for i in range(_moving.size() - 1, -1, -1):
		if _moving[i].advance(player.global_position, delta):
			_moving.remove_at(i)
