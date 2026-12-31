# The original wall and all its instances share one split. The source ArrayMesh,
# materials and collision resource stay untouched for other users of academy.scn.
extends RefCounted

const MeshLods := preload("res://game/main/campus/mesh_lods.gd")

var frame := ArrayMesh.new()
var solid: ConcavePolygonShape3D
var leaves: Array[ArrayMesh] = []


func build(host: MeshInstance3D, collider: CollisionShape3D, record: Dictionary) -> bool:
	var mesh := host.mesh
	frame.resource_name = mesh.resource_name
	if mesh.get_surface_count() != record.sizes.size() or not collider.shape is ConcavePolygonShape3D:
		return false
	var original := collider.shape as ConcavePolygonShape3D
	var physics := original.get_faces()
	if physics.size() != int(record.physics) * 3:
		return false
	var parts: Array = []
	var cuts: Array = []
	for group in record.groups:
		for part in group[1]:
			parts.append(part)
			leaves.append(ArrayMesh.new())
			_ranges(cuts, part.physics)
	for insert in record.inserts:
		_ranges(cuts, insert.physics)
	var kept := PackedVector3Array()
	cuts.sort()
	var start := 0
	for cut in cuts:
		kept.append_array(physics.slice(start, cut[0]))
		start = cut[1]
	kept.append_array(physics.slice(start))
	var surfaces: Array = mesh.get("_surfaces")
	for surface in mesh.get_surface_count():
		var data := mesh.surface_get_arrays(surface)
		var material := mesh.surface_get_material(surface)
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		if indices.size() != int(record.sizes[surface]) * 3:
			return false
		# Keep source vertex numbers until the reduced triangles have been
		# assigned to the wall (slot 0) or to their moving leaf (slots 1..N).
		var batches: Array[PackedInt32Array] = [PackedInt32Array()]
		cuts.clear()
		for part in parts:
			batches.append(_extract(cuts, indices, part.faces[surface]))
		for insert in record.inserts:
			var runs: Array = insert.faces[surface]
			if not runs.is_empty():
				# Classify the removed solid too, but never draw its LODs.
				batches.append(_extract(cuts, indices, runs))
				var uv: Vector2 = data[Mesh.ARRAY_TEX_UV][indices[int(runs[0]) * 3]]
				_landing(insert.boxes, material, uv, kept)
		start = 0
		cuts.sort()
		for cut in cuts:
			batches[0].append_array(indices.slice(start, cut[0]))
			start = cut[1]
		batches[0].append_array(indices.slice(start))
		var lods := MeshLods.split(surfaces[surface].get("lods", []), mesh.surface_get_array_len(surface), batches)
		for i in parts.size():
			if not batches[i + 1].is_empty():
				_panel(leaves[i], data, material, batches[i + 1], lods[i + 1])
		if not batches[0].is_empty():
			data[Mesh.ARRAY_INDEX] = batches[0]
			frame.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], lods[0])
			frame.surface_set_material(frame.get_surface_count() - 1, material)
	if not kept.is_empty():
		solid = ConcavePolygonShape3D.new()
		solid.backface_collision = original.backface_collision
		solid.set_faces(kept)

	return true


# The two roof enclosures were solid blocks. Give them hollow walls, using
# the original surface's material lookup for the new interior faces as well.
func _landing(boxes: Array, material: Material, uv: Vector2, physics: PackedVector3Array) -> void:
	for b in boxes:
		var box := BoxMesh.new()
		box.size = Vector3(b[3], b[5], b[4])
		var arrays := box.get_mesh_arrays()
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var coords: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		coords.fill(uv)
		for i in points.size():
			points[i] += Vector3(b[0], b[2], -b[1])
		for index in arrays[Mesh.ARRAY_INDEX]:
			physics.append(points[index])
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_TEX_UV] = coords
		frame.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		frame.surface_set_material(frame.get_surface_count() - 1, material)


static func _ranges(cuts: Array, runs: Array) -> void:
	for j in range(0, runs.size(), 2):
		cuts.append([int(runs[j]) * 3, int(runs[j] + runs[j + 1]) * 3])


static func _extract(cuts: Array, indices: PackedInt32Array, runs: Array) -> PackedInt32Array:
	var result := PackedInt32Array()
	var first := cuts.size()
	_ranges(cuts, runs)
	for i in range(first, cuts.size()):
		result.append_array(indices.slice(cuts[i][0], cuts[i][1]))
	return result


static func _panel(mesh: ArrayMesh, data: Array, material: Material,
		indices: PackedInt32Array, lods: Dictionary) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var triangles := PackedInt32Array()
	var vertex_map := {}
	for index in indices:
		if not vertex_map.has(index):
			vertex_map[index] = points.size()
			points.append(data[Mesh.ARRAY_VERTEX][index])
			normals.append(data[Mesh.ARRAY_NORMAL][index])
			uv.append(data[Mesh.ARRAY_TEX_UV][index])
		triangles.append(vertex_map[index])
	for edge in lods:
		var reduced: PackedInt32Array = lods[edge]
		for i in reduced.size():
			reduced[i] = vertex_map[reduced[i]]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = triangles
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


static func clear_occlusion(node: OccluderInstance3D, manifest: Dictionary) -> bool:
	var original := node.occluder as ArrayOccluder3D
	var indices := original.indices
	if indices.size() != int(manifest.occluders) * 3:
		return false
	var kept := PackedInt32Array()
	var cuts: Array = []
	_ranges(cuts, manifest.remove)
	var start := 0
	for cut in cuts:
		kept.append_array(indices.slice(start, cut[0]))
		start = cut[1]
	kept.append_array(indices.slice(start))
	var updated := ArrayOccluder3D.new()
	updated.set_arrays(original.vertices, kept)
	node.occluder = updated
	return true
