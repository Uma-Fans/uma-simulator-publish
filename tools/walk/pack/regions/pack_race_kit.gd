## Extract a self-contained set of course meshes before splitting the campus.
extends RefCounted

const Kit := preload("res://game/main/racing/course/academy_kit.gd")
# The tree line starts 24 m from the centre, the pavilion at 53 m and
# the street at 96 m. Keep the grandstand, rails and trackside props intact.
const DISTANT := Kit.TREES + Kit.HOMES + Kit.GROVES + [
	Kit.HOTEL, Kit.BAY, Kit.PIER, Kit.ENTRY, Kit.CROWN, Kit.BELFRY, Kit.CREST,
]


static func bake(campus: Node3D, directory: String, compact: Callable) -> Error:
	var materials: Dictionary[ShaderMaterial, ShaderMaterial] = {}
	var meshes: Dictionary[String, Mesh] = {}
	for child in campus.get_children():
		if not child is MeshInstance3D or not child.mesh:
			continue
		var key: String = child.mesh.resource_name
		if key not in Kit.ASSETS or meshes.has(key):
			continue
		# Preserve the original LODs, and replace *all* surface materials on
		# a private copy. An override alone would still load the originals.
		var mesh := child.mesh.duplicate() as ArrayMesh
		mesh.resource_name = key
		for i in mesh.get_surface_count():
			var source := mesh.surface_get_material(i) as ShaderMaterial
			if not source:
				push_error("Missing academy material on " + key)
				return ERR_INVALID_DATA
			if not materials.has(source):
				materials[source] = Kit.outdoor_material(source)
				materials[source].set_meta(Kit.SURFACES, Kit.surface_keys(source))
			mesh.surface_set_material(i, materials[source])
		meshes[key] = mesh
	for key in Kit.ASSETS:
		if not meshes.has(key):
			push_error("Missing academy race mesh " + key)
			return ERR_INVALID_DATA
	var names: PackedStringArray = campus.get_meta("material_names", PackedStringArray())
	if names.is_empty():
		return ERR_INVALID_DATA
	var error := _save(directory.path_join(Kit.VENUE.get_file()), names, meshes)
	if error != OK:
		return error
	for key: String in DISTANT:
		var reduced := _reduce(meshes[key], compact)
		if not reduced:
			return ERR_INVALID_DATA
		meshes[key] = reduced
	return _save(directory.path_join(Kit.TINY_VENUE.get_file()), names, meshes)


# Omit the original full-resolution indices. Remap all remaining LODs in
# one pass, including vertices used only by the furthest silhouette.
static func _reduce(source: ArrayMesh, compact: Callable) -> ArrayMesh:
	var result := ArrayMesh.new()
	result.resource_name = source.resource_name
	result.custom_aabb = source.get_aabb()
	var surfaces: Array = source.get("_surfaces")
	for i in surfaces.size():
		var arrays := source.surface_get_arrays(i)
		var levels: Array = surfaces[i].get("lods", [])
		var lods := {}
		if not levels.is_empty():
			var bytes := PackedByteArray()
			var stride := 2 if arrays[Mesh.ARRAY_VERTEX].size() <= 65536 else 4
			for j in range(1, levels.size(), 2):
				bytes.append_array(levels[j])
			arrays = compact.call(arrays, bytes)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var start := 0
			for j in range(1, levels.size(), 2):
				@warning_ignore("integer_division")
				var end := start + int(levels[j].size()) / stride
				if j == 1:
					arrays[Mesh.ARRAY_INDEX] = indices.slice(start, end)
				else:
					lods[levels[j - 1]] = indices.slice(start, end)
				start = end
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
		if result.get_surface_count() != i + 1:
			push_error("Could not reduce race mesh " + source.resource_name)
			return null
		result.surface_set_material(i, source.surface_get_material(i))
	return result


static func _save(destination: String, names: PackedStringArray, meshes: Dictionary[String, Mesh]) -> Error:
	var resource := Resource.new()
	resource.set_meta("material_names", names)
	resource.set_meta("meshes", meshes)
	var error := ResourceSaver.save(resource, destination, ResourceSaver.FLAG_COMPRESS)
	if error == OK:
		print("%s: %d meshes, %.1f MiB" % [destination.get_file(), meshes.size(),
				FileAccess.open(destination, FileAccess.READ).get_length() / 1048576.0])
	return error
