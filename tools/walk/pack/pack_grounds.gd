# The source meshes stay individually addressable. Each batch below owns one
# detail type per tile (16 m for planting, 64 m for roof fittings).
extends RefCounted

const SHADER := preload("res://game/main/rendering/shaders/grounds.gdshader")


static func _floats(input: FileAccess, size: int) -> PackedByteArray:
	return input.get_buffer(input.get_32() * size * 4)


static func attach(campus: Node3D, build: String, source: ShaderMaterial) -> bool:
	var data := FileAccess.open(build.path_join("details.bin"), FileAccess.READ)
	if not data or data.get_buffer(4).get_string_from_ascii() != "GRD2":
		printerr("Generate details.bin with ground_detail.py before packing.")
		return false
	var counts := {}
	for batch in data.get_32():
		var label := data.get_buffer(data.get_32()).get_string_from_utf8()
		var material := ShaderMaterial.new()
		material.shader = SHADER
		var fade := Vector2(data.get_float(), data.get_float())
		material.set_shader_parameter("fade_metres", fade)
		for key in ["roof_height", "sun_height", "inner_sun", "inner_span", "map_frame", "sun_slope", "shadow_range", "site_indirect"]:
			material.set_shader_parameter(key, source.get_shader_parameter(key))
		var mesh := ArrayMesh.new()
		mesh.resource_name = label
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _floats(data, 3).to_vector3_array()
		arrays[Mesh.ARRAY_NORMAL] = _floats(data, 3).to_vector3_array()
		arrays[Mesh.ARRAY_COLOR] = _floats(data, 4).to_color_array()
		arrays[Mesh.ARRAY_TEX_UV] = _floats(data, 2).to_vector2_array()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, source if label.begins_with("Turf relief ") else material)
		counts[label] = 0
		for tile in data.get_32():
			var buffer := _floats(data, 16).to_float32_array()
			var mm := MultiMesh.new()
			mm.mesh = mesh
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.instance_count = buffer.size() / 16
			mm.buffer = buffer
			counts[label] += mm.instance_count
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end = fade.y + (48.0 if fade.y > 100.0 else 13.0)
			node.extra_cull_margin = .18
			campus.add_child(node)
			node.owner = campus
	campus.set_meta("ground_detail", counts)
	print("Ground detail: ", counts)
	return data.get_position() == data.get_length()
