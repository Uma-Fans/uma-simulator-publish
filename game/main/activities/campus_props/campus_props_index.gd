## Static spatial index. A fresh query supplies the movement path on E.
extends RefCounted

const Drawing := preload("res://game/main/activities/campus_props/drawing/drawing.gd")
const Focus := preload("res://game/main/activities/activity_focus.gd")
const Landmarks := preload("res://game/main/activities/campus_props/prop_landmarks.gd")
const PianoAccess := preload("res://game/main/activities/campus_props/piano/piano_access.gd")
const SeatPath := preload("res://game/main/activities/furniture/seat_path.gd")
const CELL_SIZE := 2.0

var spots: Array[Dictionary] = []
var _grid: Dictionary[Vector2i, Array] = {}
var _access := SeatPath.new()


func bind(campus: Node3D) -> void:
	spots.clear()
	_grid.clear()
	var counter: MeshInstance3D
	var bell: MeshInstance3D
	var rim: MeshInstance3D
	var water: MeshInstance3D
	for node in campus.get_children():
		var host := node as MeshInstance3D
		if not host or not host.mesh:
			continue
		var label := host.mesh.resource_name.get_basename()
		if label.ends_with("Chalkboard and tray") or label.begins_with("Easel") or label == "North light":
			for surface in Drawing.surfaces(host):
				surface.node = host
				_add(surface)
		elif label.begins_with("Visitor counter"):
			counter = host
		elif label.begins_with("Desk bell"):
			bell = host
		elif label.begins_with("Reflecting pool • thirty-two coping stones"):
			rim = host
		elif label.begins_with("Pool • circular weir"):
			water = host
		elif label == "Lectern   /   microphone":
			_add(Landmarks.microphone(host, true))
		elif label == "Performance • stage edge lamps and centre microphone":
			_add(Landmarks.microphone(host, false))
	if bell and counter:
		_add(Landmarks.bell(bell, counter))
	if rim and water:
		for spot in Landmarks.rim(rim, water):
			_add(spot)
	for spot in PianoAccess.spots(campus):
		_add(spot)


func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))


func _add(spot: Dictionary) -> void:
	if not spot:
		return
	spot.slot = spots.size()
	spot.marker = spot.get("marker", spot.point)
	spot.source_frame = spot.node.global_transform
	spot.source_mesh = spot.node.mesh
	if spot.has("support"):
		spot.support_frame = spot.support.global_transform
		spot.support_mesh = spot.support.mesh
	spots.append(spot)
	var cell := _cell(spot.stance)
	if not _grid.has(cell):
		_grid[cell] = []
	_grid[cell].append(spot)


static func present(spot: Dictionary) -> bool:
	if not is_instance_valid(spot.get("node")):
		return false
	var host: MeshInstance3D = spot.node
	if not host.is_visible_in_tree() or host.mesh != spot.source_mesh \
			or not host.global_transform.is_equal_approx(spot.source_frame):
		return false
	return not spot.has("support") or (is_instance_valid(spot.support) and spot.support.is_visible_in_tree() \
			and spot.support.mesh == spot.support_mesh and spot.support.global_transform.is_equal_approx(spot.support_frame))


func nearest(player: CharacterBody3D, facing: Vector3, only_slot := -1) -> Dictionary:
	var at := player.global_position
	var center := _cell(at)
	var best := {}
	var score := INF
	for x in range(-1, 2):
		for z in range(-1, 2):
			var key := center + Vector2i(x, z)
			if not _grid.has(key):
				continue
			for spot: Dictionary in _grid[key]:
				if only_slot >= 0 and only_slot != spot.slot:
					continue
				var distance := at.distance_squared_to(spot.stance)
				if distance > 1.5 * 1.5 or absf(at.y - spot.floor) > .17:
					continue
				if spot.kind == "piano":
					if present(spot):
						return PianoAccess.approach(player, facing, spot)
					continue
				if distance > .82 * .82 or facing.dot(spot.forward) < .40:
					continue
				var offset: Vector3 = spot.marker - at
				# Stay on the performer side of the stand, outside the
				# fountain, and on the working side of each board.
				if offset.dot(spot.forward) < .18 or offset.length_squared() > 4.8:
					continue
				var rank := Focus.rank(offset, facing) + .45 * sqrt(distance)
				if rank >= score or not present(spot):
					continue
				var candidate := _approach(player, spot)
				if candidate:
					score = rank
					best = candidate
					best.score = rank
	return best


func _approach(player: CharacterBody3D, spot: Dictionary) -> Dictionary:
	var at := player.global_position
	var space := player.get_world_3d().direct_space_state
	var eye := at + Vector3.UP * 1.31
	var end: Vector3 = spot.marker.move_toward(eye, .045)
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, end, player.collision_mask)):
		return {}
	# Sample along the short approach too. Do not cross an unsupported edge
	# or snap to an adjacent platform at the same plan-view coordinates.
	var stance: Vector3 = spot.stance
	var steps := maxi(1, ceili(at.distance_to(stance) / .23))
	for i in range(1, steps + 1):
		var p := at.lerp(stance, float(i) / steps)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				p + Vector3.UP * .16, p - Vector3.UP * .16, player.collision_mask))
		if not hit or hit.normal.y < .94 or absf(hit.position.y - at.y) > .055:
			return {}
		if i == steps:
			stance = hit.position
	if not _access.standing_clear(player, stance) or player.test_move(
			player.global_transform.translated(Vector3.UP * .03), stance - at):
		return {}
	var place := spot.duplicate()
	place.stance = stance
	return place
