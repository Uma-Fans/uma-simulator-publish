## The imported iris is a separate curved plate. Recessed returns along
## the eyelids pierce it even in the bind pose. Separate the three layers
## once in head space. Keep all screen coordinates, weights and materials.
extends RefCounted

const Profiles := preload("res://game/main/animation/baked/face_profiles.tres")


# Work on the private importer arrays before Godot uploads an external GLB.
# The source roster has one skin. For other layouts keep fit() as the fallback.
static func fit_import(state: GLTFState, slug: String) -> bool:
	if not Profiles.FIT.has(slug) or state.get_skins().size() != 1:
		return false
	var nodes := state.get_nodes()
	var joints := state.get_skins()[0].joints_original
	var groups := {}
	var head := Vector3.INF
	for i in joints.size():
		var node := nodes[joints[i]]
		if node.original_name.begins_with("Sp_He_Hair"):
			groups[i] = true
		elif node.original_name == "Head":
			var frame := node.xform
			while node.parent >= 0:
				node = nodes[node.parent]
				frame = node.xform * frame
			head = frame.origin
	if not head.is_finite():
		return false
	var fitted := false
	var hair: Array[Array] = []
	for part in state.get_meshes():
		var mesh := part.mesh
		if not mesh or mesh.get_blend_shape_count():
			continue
		for i in mesh.get_surface_count():
			var material := mesh.get_surface_material(i)
			if not material:
				continue
			if not fitted and "_face" in material.resource_name:
				fitted = _fit_face(mesh.get_surface_arrays(i), head, slug)
			elif "_hair" in material.resource_name:
				hair.append(mesh.get_surface_arrays(i))
	if fitted:
		for data in hair:
			_fit_hair(data, head, Profiles.FRINGE[slug], groups)
	return fitted


static func fit(model: Node3D, head: Vector3, slug: String) -> bool:
	if not Profiles.FIT.has(slug):
		return false
	if model.get_meta(&"fitted_eyes", "") == slug:
		return true
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := part.mesh as ArrayMesh
		if not mesh or mesh.get_blend_shape_count() > 0:
			continue
		for i in mesh.get_surface_count():
			var material := mesh.surface_get_material(i)
			if not material or not "_face" in material.resource_name:
				continue
			var data := mesh.surface_get_arrays(i)
			if not _fit_face(data, head, slug):
				continue
			part.mesh = _with_points(mesh, i, data[Mesh.ARRAY_VERTEX])
			_fringe(model, head, Profiles.FRINGE[slug])
			model.set_meta(&"fitted_eyes", slug)
			return true
	return false


static func _fit_face(data: Array, head: Vector3, slug: String) -> bool:
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	if points.size() < 400 or not data[Mesh.ARRAY_INDEX]:
		return false
	# Commit only after both eyes match the calibrated sclera islands.
	var fit_data: Array = Profiles.FIT[slug]
	points = points.duplicate()
	if not _fit_side(points, data[Mesh.ARRAY_INDEX], head, fit_data[0], 1.0, slug):
		return false
	if not _fit_side(points, data[Mesh.ARRAY_INDEX], head, fit_data[1], -1.0, slug):
		return false
	data[Mesh.ARRAY_VERTEX] = points
	return true


static func _fit_side(points: PackedVector3Array, triangles: PackedInt32Array, head: Vector3,
		fit_data: Array, side: float, slug: String) -> bool:
	var plane: Vector3 = fit_data[0]
	var gap: Vector2 = fit_data[1]
	var bounds: Vector4 = fit_data[2]
	var centre: Vector3 = head + fit_data[3] * .001
	var white := {}
	for i in points.size():
		if points[i].distance_squared_to(centre) < 2.5e-9:
			white[i] = true
	if white.is_empty():
		return false
	# Only follow edges of the small, disconnected sclera island.
	var count := 0
	while count < white.size():
		count = white.size()
		for i in range(0, triangles.size(), 3):
			var a := triangles[i]
			var b := triangles[i+1]
			var c := triangles[i+2]
			if white.has(a) or white.has(b) or white.has(c):
				white[a] = true
				white[b] = true
				white[c] = true
	if white.size() != fit_data[4]:
		return false
	var tip := -1
	if slug == "tamamo-cross":
		tip = white.keys()[0]
		for i: int in white:
			if points[i].x * side > points[tip].x * side:
				tip = i
	for i in points.size():
		var v := (points[i] - head) * 1000.0
		var depth := v.z - (plane.x * v.x + plane.y * v.y + plane.z)
		if white.has(i):
			points[i].z += .001 * minf(0, gap.y - depth)
		elif v.x * side > bounds.x and v.x * side < bounds.y and v.y > bounds.z and v.y < bounds.w and depth >= -10.5:
			points[i].z += .001 * maxf(0, gap.x - depth)
	if tip >= 0:
		points[tip].y += .0036
	return true


static func _with_points(mesh: ArrayMesh, index: int, points: PackedVector3Array) -> ArrayMesh:
	# Keep the original index buffers and LODs on the live renderer.
	# The headless driver ignores partial uploads. Build the CPU copy
	# through the typed arrays there, and for quantized editor imports.
	var format := mesh.surface_get_format(index)
	if DisplayServer.get_name() != "headless" and not (format & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES):
		var instance := mesh.duplicate() as ArrayMesh
		instance.surface_update_vertex_region(index, 0, points.to_byte_array())
		return instance
	var copy := ArrayMesh.new()
	for i in mesh.get_surface_count():
		var data := mesh.surface_get_arrays(i)
		if i == index:
			data[Mesh.ARRAY_VERTEX] = points
		var flags := mesh.surface_get_format(i) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
		copy.add_surface_from_arrays(mesh.surface_get_primitive_type(i), data, [], {}, flags)
		copy.surface_set_name(i, mesh.surface_get_name(i))
		copy.surface_set_material(i, mesh.surface_get_material(i))
	return copy


# Blender fits a polar support surface around the moving lids, forehead
# and cheeks. Only the weighted locks need clearance. Leave the skull
# cap, ornaments, chin straps and other rigid islands alone.
static func _fringe(model: Node3D, head: Vector3, shell: Array) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var mesh := part.mesh as ArrayMesh
		var skeleton := part.get_node_or_null(part.skeleton) as Skeleton3D
		if not mesh or mesh.get_blend_shape_count() or not part.skin or not skeleton:
			continue
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			if not mat or not "_hair" in mat.resource_name:
				continue
			var groups := {}
			for j in part.skin.get_bind_count():
				var id := part.skin.get_bind_bone(j)
				var name := StringName(skeleton.get_bone_name(id)) if id >= 0 else StringName(part.skin.get_bind_name(j))
				if name.begins_with("Sp_He_Hair"):
					groups[j] = true
			var data := mesh.surface_get_arrays(i)
			if _fit_hair(data, head, shell, groups):
				mesh = _with_points(mesh, i, data[Mesh.ARRAY_VERTEX])
				part.mesh = mesh


static func _fit_hair(data: Array, head: Vector3, shell: Array, groups: Dictionary) -> bool:
	if not data[Mesh.ARRAY_BONES] or not data[Mesh.ARRAY_INDEX]:
		return false
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var moving := {}
	for j in bones.size():
		if weights[j] > .0001 and groups.has(bones[j]):
			moving[floori(float(j) * points.size() / bones.size())] = true
	var attached := {}
	for j in range(0, indices.size(), 3):
		if moving.has(indices[j]) or moving.has(indices[j + 1]) or moving.has(indices[j + 2]):
			for k in 3:
				attached[points[indices[j + k]]] = true
	for j in points.size():
		if attached.has(points[j]):
			points[j] += _clearance((points[j] - head) * 1000, shell) * .001
	data[Mesh.ARRAY_VERTEX] = points
	return true


static func _clearance(v: Vector3, shell: Array) -> Vector3:
	if v.y <= -80 or v.y >= 196 or v.z < -51:
		return Vector3.ZERO
	var angle := clampf(atan2(absf(v.x), v.z) * 9 / PI, 0, 5.99999)
	var row := clampf((v.y + 60) / 20, 0, 11.99999)
	var j := floori(row) * 7 + floori(angle)
	var t := angle - floorf(angle)
	var r := Vector2(v.x, v.z).length()
	var a := lerpf(shell[j], shell[j+1], t)
	var b := lerpf(shell[j+7], shell[j+8], t)
	var lift := maxf(0, (lerpf(a, b, row - floorf(row)) + 6.3 - r) * .94)
	lift *= smoothstep(-51, 12, v.z) * (1.0 - smoothstep(158, 196, v.y)) * smoothstep(-80, -39, v.y)
	return Vector3(v.x, 0, v.z) * (lift / maxf(8, r))
