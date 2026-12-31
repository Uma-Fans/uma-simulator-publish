## Capture selected equipment triangles and live transforms alongside the pose.
## These files contain local game assets and belong only in a private preview.
extends RefCounted

var _stream: FileAccess
var _meshes := {}
var _instances := {}
var _detail := false
var _root: Transform3D
var _row: Dictionary
var geometry := []


func begin(path: String, detail: bool) -> void:
	_stream = FileAccess.open(path, FileAccess.WRITE)
	_detail = detail
	_meshes.clear()
	_instances.clear()
	geometry.clear()


func frame(row: Dictionary, facing: Node3D) -> void:
	_row = row
	_row.parts = {}
	_root = facing.global_transform.affine_inverse()


func finish() -> void:
	_stream.close()
	_stream = null
	_meshes.clear()
	_instances.clear()


func ball(skin: MeshInstance3D, shot: Transform3D) -> void:
	if _detail:
		# Place the unmodified campus skin in the review's local shot frame.
		_root = shot * skin.get_parent_node_3d().global_transform.affine_inverse()
		_add("Football", skin)


func door(panels: Array) -> void:
	if _detail:
		for leaf in panels:
			_add("Door", leaf.panel)


func bicycle(bike: Node3D) -> void:
	for part in bike.get_children():
		if part is MeshInstance3D and (_detail or part.name == "FRAME"):
			_add("Cycle_" + String(part.name), part, part.get_blend_shape_value(0))


func furniture(place: Dictionary, activity: RefCounted) -> void:
	match String(place.kind):
		"sit", "eat":
			_add("Chair", place.host)
			if _detail and place.kind == "eat":
				_add("Tray", place.tray)
				for part in activity.props._food:
					if part.visible:
						_add("Dish", part)
				if activity.props.sticks.visible:
					_add("Sticks", activity.props.sticks)
					if activity.props.bite.visible:
						_add("Bite", activity.props.bite)
		"rest":
			_add("Bed", place.host)
		"read":
			if not _detail:
				return
			_add("Stack", place.book.host)
			if activity.reading.book.visible:
				for part in activity.reading.book.find_children("*", "MeshInstance3D", true, false):
					if part.is_visible_in_tree():
						_add("Page" if part.mesh is BoxMesh else "Cover", part)


func _add(label: String, node: MeshInstance3D, fit := 0.0) -> void:
	if not node.mesh:
		return
	var mesh := node.mesh
	if not _meshes.has(mesh):
		var data := mesh.surface_get_arrays(0)
		var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var triangles: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		if triangles.is_empty():
			triangles.resize(points.size())
			for i in points.size():
				triangles[i] = i
		var offset := _stream.get_position()
		_stream.store_buffer(points.to_byte_array())
		_stream.store_buffer(triangles.to_byte_array())
		var shapes := node.get_blend_shape_count()
		if shapes > 0:
			var target: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
			_stream.store_buffer(target.to_byte_array())
		var palette := []
		var tint := ""
		var paint := node.get_active_material(0)
		if paint is BaseMaterial3D:
			tint = paint.albedo_color.to_html(false)
		if _detail and paint is ShaderMaterial:
			var finishes: Texture2D = paint.get_shader_parameter("finishes")
			if finishes and data[Mesh.ARRAY_TEX_UV] != null:
				var table := finishes.get_image()
				if table:
					var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
					var ids := {}
					var colours := PackedByteArray()
					for i in range(0, triangles.size(), 3):
						var index := clampi(roundi(uv[triangles[i]].x), 0, table.get_height() - 1)
						if not ids.has(index):
							ids[index] = palette.size()
							palette.append(table.get_pixel(0, index).linear_to_srgb().to_html(false))
						colours.append(ids[index])
					_stream.store_buffer(colours)
		_meshes[mesh] = geometry.size()
		geometry.append({"label":label, "offset":offset, "count":points.size(),
				"indices":triangles.size(), "shape":shapes > 0, "tint":tint, "palette":palette})
	var id: int = _meshes[mesh]
	if not _instances.has(node):
		_instances[node] = _instances.size()
	var t := _root * node.global_transform
	var b := t.basis
	_row.parts[str(_instances[node])] = [id, fit,
			b.x.x, b.y.x, b.z.x, t.origin.x, b.x.y, b.y.y, b.z.y, t.origin.y, b.x.z, b.y.z, b.z.z, t.origin.z]
