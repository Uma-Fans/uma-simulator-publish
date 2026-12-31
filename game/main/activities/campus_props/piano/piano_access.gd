## The packed campus has two styles of integral bench and a separate
## Keyboard bench for each grand. In all three, the white keys face local +Z.
extends RefCounted

const Focus := preload("res://game/main/activities/activity_focus.gd")
const SeatPath := preload("res://game/main/activities/furniture/seat_path.gd")
const GRAND := "Grand piano   /   88 keys and score"
const LABELS := [GRAND, "Upright piano", "Rehearsal • upright piano with bench"]


static func spots(campus: Node3D) -> Array[Dictionary]:
	var pianos: Array[MeshInstance3D] = []
	var benches: Array[MeshInstance3D] = []
	for child in campus.get_children():
		if child is MeshInstance3D and child.mesh:
			var label: String = child.mesh.resource_name.get_basename()
			if label in LABELS:
				pianos.append(child)
			elif label == "Keyboard bench":
				benches.append(child)
	var places: Array[Dictionary] = []
	var shapes := {}
	for piano in pianos:
		if not shapes.has(piano.mesh):
			shapes[piano.mesh] = _measure(piano.mesh)
		var shape: Dictionary = shapes[piano.mesh]
		if not shape:
			continue
		var bench := piano
		var seat: AABB = shape.seat
		var edge := piano.to_global(shape.edge)
		var forward := -piano.global_basis.z.normalized()
		if piano.mesh.resource_name.get_basename() == GRAND:
			for candidate in benches:
				var offset := edge - candidate.global_position
				if absf(offset.dot(piano.global_basis.x)) < .15 and absf(offset.dot(forward) - .48) < .15 \
						and absf(offset.y - candidate.get_aabb().end.y) < .35:
					bench = candidate
					seat = candidate.get_aabb()
					break
		if not seat.has_volume():
			continue
		var base := bench.to_global(seat.get_center() - Vector3.UP * seat.size.y * .5)
		var cushion := bench.to_global(seat.get_center() + Vector3.UP * seat.size.y * .5)
		var scale := bench.global_basis.get_scale()
		places.append({"kind": "piano", "node": piano,
				"host": bench, "support": bench, "point": cushion,
				"marker": edge, "stance": base, "floor": base.y, "forward": forward,
				"width": seat.size.x * scale.x, "depth": seat.size.z * scale.z})
	return places


# A box for each of the 52 white keys contributes identical corner rows.
# Take the highest, foremost row. The score and the shorter black keys
# have fewer coincident corners. Beyond the gap only the bench remains.
static func _measure(mesh: Mesh) -> Dictionary:
	var rows := {}
	var vertices: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in vertices:
		var row := Vector2(vertex.z, vertex.y)
		rows[row] = rows.get(row, 0) + 1
	var lip := Vector2(-INF, -INF)
	for row: Vector2 in rows:
		if rows[row] >= 52 * 6 and row > lip:
			lip = row
	if not lip.is_finite():
		return {}
	var seat := AABB()
	var left := INF
	var right := -INF
	for vertex in vertices:
		if vertex.z == lip.x and vertex.y == lip.y:
			left = minf(left, vertex.x)
			right = maxf(right, vertex.x)
		if vertex.z > lip.x + .12:
			if seat == AABB():
				seat.position = vertex
			seat = seat.expand(vertex)
	return {"edge": Vector3((left + right) * .5, lip.y, lip.x), "seat": seat}


static func approach(player: CharacterBody3D, forward: Vector3, spot: Dictionary) -> Dictionary:
	var at := player.global_position
	var keys: Vector3 = (spot.marker - at).slide(Vector3.UP)
	var seat: Vector3 = (spot.point - at).slide(Vector3.UP)
	if absf(at.y - spot.floor) > .16 or seat.length() > 1.19 or keys.dot(spot.forward) < .25:
		return {}
	# An oblique aim at the nearer cushion still offers ordinary seating.
	if keys.normalized().dot(forward) < .78 or keys.normalized().dot(forward) + .012 < seat.normalized().dot(forward):
		return {}
	var eye := at + Vector3.UP * 1.27
	var sight := PhysicsRayQueryParameters3D.create(eye, spot.marker.move_toward(eye, .04), player.collision_mask)
	if player.get_world_3d().direct_space_state.intersect_ray(sight):
		return {}
	var lateral := -seat.dot(Vector3.UP.cross(spot.forward))
	var side := 1.0 if lateral >= 0.0 else -1.0
	var route := _route(player, spot, side)
	if not route and absf(lateral) < .24:
		route = _route(player, spot, -side)
	if not route:
		return {}
	var result := spot.duplicate()
	result.route = route
	result.score = Focus.rank(keys, forward) - (keys.length() - seat.length()) - .23
	return result


# The gap between keyboard and cushion is too narrow for standing.
# Sweep around one end, sit sideways and scoot along the padded top.
static func _route(player: CharacterBody3D, spot: Dictionary, side: float) -> Dictionary:
	var start := player.global_position
	var facing: Vector3 = spot.forward
	var lateral := Vector3.UP.cross(facing) * side
	var width: float = spot.width * .5
	var radius: float = player.get_node("Capsule").shape.radius + .025
	var end: Vector3 = spot.stance + lateral * (width + radius)
	var path := PackedVector3Array([start])
	if (start - spot.stance).dot(lateral) < width + radius:
		path.append(end - facing * (spot.depth * .5 + radius))
	path.append(end)
	var space := player.get_world_3d().direct_space_state
	var length := .0
	for i in range(1, path.size()):
		var ray := PhysicsRayQueryParameters3D.create(path[i] + Vector3.UP * .14,
				path[i] - Vector3.UP * .14, player.collision_mask)
		var hit := space.intersect_ray(ray)
		if not hit or hit.normal.y < .8 or absf(hit.position.y - start.y) > .055:
			return {}
		path[i] = hit.position
		length += path[i-1].distance_to(path[i])
	var route := {"seat": spot.stance, "forward": facing, "path": path, "length": length,
			"side": side, "pull": Vector3.ZERO, "pull_at": Vector2(0, 1), "pause": false, "scoot": true}
	if not walk_clear(player, route, 1.0) or not slide_clear(player, spot, end):
		return {}
	return route


# Reuse the actual standing capsule on the way back. For early cancellation
# only the part of the path already covered needs to be retraced.
static func walk_clear(player: CharacterBody3D, route: Dictionary, walked: float) -> bool:
	var space := player.get_world_3d().direct_space_state
	var capsule := player.get_node("Capsule") as CollisionShape3D
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = capsule.shape
	probe.collision_mask = player.collision_mask | SeatPath.WALKERS
	probe.exclude = [player.get_rid()]
	var path: PackedVector3Array = route.path
	var left: float = route.length * walked
	for i in path.size():
		probe.transform = capsule.transform.translated(path[i] + Vector3.UP * .03)
		probe.motion = Vector3.ZERO
		if not space.intersect_shape(probe, 1).is_empty():
			return false
		if i == path.size() - 1 or left <= .0001:
			break
		probe.motion = (path[i + 1] - path[i]).limit_length(left)
		if space.cast_motion(probe)[0] < .999:
			return false
		left -= probe.motion.length()
	return true


static func slide_clear(player: CharacterBody3D, spot: Dictionary, end: Vector3) -> bool:
	var space := player.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.collision_mask = player.collision_mask | SeatPath.WALKERS
	probe.exclude = [player.get_rid()]
	var torso := CapsuleShape3D.new()
	torso.radius = .207
	torso.height = 1.12
	probe.shape = torso
	probe.transform = Transform3D(Basis.IDENTITY, spot.point + Vector3.UP * (torso.height * .5 + .025))
	probe.motion = (end - spot.stance).slide(Vector3.UP)
	return space.intersect_shape(probe, 1).is_empty() and space.cast_motion(probe)[0] >= .999
