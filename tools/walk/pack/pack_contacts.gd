# A shallow projection parented to the real seat follows slides and reversals.
# The ray-traced mask and local bounds are shared by all copies of that mesh.
extends RefCounted


static func attach(campus: Node3D, build: String) -> bool:
	var masks := FileAccess.open(build.path_join("contacts.bin"), FileAccess.READ)
	if not masks or masks.get_buffer(4).get_string_from_ascii() != "AO01":
		printerr("Rebuild the furniture contacts with bake_light.py.")
		return false
	var count := masks.get_32()
	var side := masks.get_32()
	if side != 192 or count == 0:
		return false
	var textures: Dictionary[String, Texture2D] = {}
	var bounds: Dictionary[String, Vector4] = {}
	for index in count:
		var key := masks.get_buffer(masks.get_32()).get_string_from_utf8()
		var box := Vector4(masks.get_float(), masks.get_float(), masks.get_float(), masks.get_float())
		var alpha := masks.get_buffer(side * side)
		if (key.is_empty() or bounds.has(key) or not box.is_finite()
				or box.z <= 0. or box.w <= 0. or alpha.size() != side * side):
			printerr("Invalid contact mask at ", index)
			return false
		var pixels := PackedByteArray()
		pixels.resize(side * side * 4)
		for i in alpha.size():
			pixels[4*i+3] = alpha[i]
		var image := Image.create_from_data(side, side, false, Image.FORMAT_RGBA8, pixels)
		image.generate_mipmaps()
		textures[key] = ImageTexture.create_from_image(image)
		bounds[key] = box
	var used := {}
	var total := 0
	for part in campus.get_children():
		if not part is MeshInstance3D or not bounds.has(part.mesh.resource_name):
			continue
		var key: String = part.mesh.resource_name
		var box := bounds[key]
		var shadow := Decal.new()
		shadow.name = "Footprint"
		shadow.texture_albedo = textures[key]
		shadow.position = Vector3(box.x, 0., box.y)
		shadow.size = Vector3(box.z, .125, box.w)
		shadow.normal_fade = .66
		shadow.distance_fade_enabled = true
		shadow.distance_fade_begin = 11.
		shadow.distance_fade_length = 6.
		shadow.cull_mask = 1
		part.add_child(shadow)
		shadow.owner = campus
		used[key] = used.get(key, 0) + 1
		total += 1
	campus.set_meta("furniture_contacts", used)
	print("Furniture shadows: ", used.size(), " meshes, ", total, " instances")
	return used.size() == count and masks.get_position() == masks.get_length()
