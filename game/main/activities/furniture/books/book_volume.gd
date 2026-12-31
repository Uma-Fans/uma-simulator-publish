extends RefCounted

# A particular copy of a book, not a shared bookcase mesh. X runs from the
# spine to the fore edge, Y through the pages, Z along the height of the cover.
var host: MeshInstance3D
var transform: Transform3D
var size: Vector3
var upright: bool
var open: bool
var _case: MeshInstance3D
var _case_frame: Transform3D
var _original: Mesh
var _local: Transform3D
var _triangles: PackedInt32Array
var _remainder: ArrayMesh
var _held: MeshInstance3D
var _lent := false


func _init(node: MeshInstance3D, part: Dictionary, support: MeshInstance3D) -> void:
	host = node
	_case = support
	_case_frame = support.global_transform
	_original = node.mesh
	_local = part.frame
	transform = host.global_transform * _local
	size = part.size
	upright = part.upright
	open = part.open
	_triangles = part.triangles


func available() -> bool:
	return not _lent and is_instance_valid(_case) and _case.is_visible_in_tree() \
			and _case.global_transform.is_equal_approx(_case_frame) \
			and is_instance_valid(host) and host.is_visible_in_tree() and host.mesh == _original \
			and (host.global_transform * _local).is_equal_approx(transform)


func take(parent: Node3D) -> MeshInstance3D:
	if not available():
		return null
	# Split just this occurrence. A duplicate may be on another floor.
	var data := _original.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var remaining := PackedInt32Array()
	var held_points := PackedVector3Array()
	var held_normals := PackedVector3Array()
	var held_uv := PackedVector2Array()
	var inv := _local.affine_inverse()
	var start := 0
	for offset in _triangles:
		if start < offset:
			remaining.append_array(indices.slice(start, offset))
		for j in range(offset, offset + 3):
			var i := indices[j]
			held_points.append(inv * points[i])
			held_normals.append(inv.basis * normals[i])
			held_uv.append(uv[i])
		start = offset + 3
	remaining.append_array(indices.slice(start))

	var material := _original.surface_get_material(0)
	var selected := []
	selected.resize(Mesh.ARRAY_MAX)
	selected[Mesh.ARRAY_VERTEX] = held_points
	selected[Mesh.ARRAY_NORMAL] = held_normals
	selected[Mesh.ARRAY_TEX_UV] = held_uv
	_held = MeshInstance3D.new()
	_held.name = "BorrowedVolume"
	_held.mesh = _surface(selected, material)
	parent.add_child(_held)
	_held.global_transform = transform
	if remaining.is_empty():
		host.hide()
	else:
		data[Mesh.ARRAY_INDEX] = remaining
		_remainder = _surface(data, material)
		host.mesh = _remainder
	_lent = true
	return _held


func restore() -> void:
	if not _lent:
		return
	if is_instance_valid(host):
		if _remainder and host.mesh == _remainder:
			host.mesh = _original
		elif not _remainder:
			host.show()
	if is_instance_valid(_held):
		_held.hide()
		_held.queue_free()
	_held = null
	_remainder = null
	_lent = false


func _surface(data: Array, material: Material) -> ArrayMesh:
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	result.surface_set_material(0, material)
	return result
