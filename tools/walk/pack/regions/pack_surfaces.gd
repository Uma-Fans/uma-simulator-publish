## Preserve the full-resolution tiled materials. Only the two campus-wide
## ground surveys lose their finest mip on the experimental tier.
extends RefCounted

const Index := preload("res://game/main/campus/region_index.gd")
const FLAGS := ResourceSaver.FLAG_COMPRESS


static func bake(campus: Node3D, materials: Array[ShaderMaterial], directory: String) -> Error:
	var bindings := {}
	for key: String in Index.SURFACES:
		var users: Array[ShaderMaterial] = []
		var source: Texture = null
		for material in materials:
			var texture := material.get_shader_parameter(key) as Texture
			if not texture:
				continue
			if source and source != texture:
				return ERR_INVALID_DATA
			source = texture
			users.append(material)
		if not source:
			printerr("Missing campus surface ", key)
			return ERR_INVALID_DATA
		if key == "site_verges":
			var error := ResourceSaver.save(source, directory.path_join("verges.res"), FLAGS)
			if error != OK:
				return error
		elif source.resource_path != Index.SURFACES[key]:
			return ERR_INVALID_DATA
		var result := _compress(source, directory.path_join(key + "_bc7.res"), campus, key)
		if result != OK:
			return result
		for material in users:
			material.set_shader_parameter(key, null)
		bindings[key] = users
	campus.set_meta("surface_materials", bindings)
	return OK


static func _survey(image: Image, campus: Node3D, outer: bool) -> Image:
	var reduced := Image.create_from_data(image.get_width() >> 1, image.get_height() >> 1, false,
			image.get_format(), image.get_data().slice(image.get_mipmap_offset(1), image.get_mipmap_offset(2)))
	# Alpha measures distance from the nearest tree. An averaged texel
	# can fill a small opening, so retain the sample at each trunk.
	var span := 768. if outer else 384.
	var offset := Vector2(0, 110 if outer else 80)
	for node in campus.get_children():
		if not node is MeshInstance3D or not String(node.get_meta("source_name", "")).begins_with("Zelkova"):
			continue
		var uv := (Vector2(node.position.x, node.position.z) + offset) / span + Vector2(.5, .5)
		if not Rect2(0, 0, 1, 1).has_point(uv):
			continue
		var texel := Vector2i(uv * Vector2(reduced.get_size()))
		var colour := reduced.get_pixelv(texel)
		colour.a = image.get_pixelv(Vector2i(uv * Vector2(image.get_size()))).a
		reduced.set_pixelv(texel, colour)
	reduced.generate_mipmaps()
	return reduced


static func _compress(texture: Texture, path: String, campus: Node3D, key: String) -> Error:
	var layers := texture as Texture2DArray
	var images: Array[Image] = []
	for i in (layers.get_layers() if layers else 1):
		var image := layers.get_layer_data(i) if layers else (texture as Texture2D).get_image()
		if not image or not image.has_mipmaps():
			return ERR_INVALID_DATA
		if key in ["site_grounds", "site_verges"]:
			image = _survey(image, campus, key == "site_verges")
		# An opaque RGB texture must still use the same BC7 layout in every layer.
		image.convert(Image.FORMAT_RGBA8)
		var error := image.compress(Image.COMPRESS_BPTC)
		if error != OK or image.get_format() != Image.FORMAT_BPTC_RGBA:
			return ERR_CANT_CREATE
		images.append(image)
	var output: Texture
	if layers:
		var array := Texture2DArray.new()
		var error := array.create_from_images(images)
		if error != OK:
			return error
		output = array
	else:
		output = ImageTexture.create_from_image(images[0])
	print("Compressed ", path.get_file(), " to ", images[0].get_data_size() * images.size() / 1048576., " MiB")
	return ResourceSaver.save(output, path, FLAGS)
