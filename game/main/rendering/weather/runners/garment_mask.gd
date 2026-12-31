## The body atlas also contains skin. Derive a small, pose-independent
## lookup table from the garment and torso bindings once per skinned mesh.
extends RefCounted

const CLOTH := ["Skirt", "Jacket", "Shirt", "Mantle", "Sleeve", "Collar", "Ribbon",
		"Pants", "Tie", "Hood", "Belt", "Glove", "frill"]


static func _coverage(bone: String) -> float:
	if bone.begins_with("Sp_"):
		for name in CLOTH:
			if name in bone:
				return 1.
	# Fixed waist and jacket panels generally follow the base rig.
	# Be conservative at the shoulders and leave bare limbs untouched.
	if bone in ["Hip", "Waist", "Spine", "Chest"]:
		return .80
	return .38 if bone.begins_with("Shoulder_") else 0.


static func for_mesh(part: MeshInstance3D, eight_weight_surface: int) -> Texture2D:
	if eight_weight_surface < 0 and part.has_meta(&"_fabric_mask"):
		return part.get_meta(&"_fabric_mask")
	var rig := part.get_node_or_null(part.skeleton) as Skeleton3D
	if not part.skin or not rig or not part.skin.get_bind_count():
		return null
	var bytes := PackedByteArray()
	bytes.resize(part.skin.get_bind_count())
	for i in part.skin.get_bind_count():
		var id := part.skin.get_bind_bone(i)
		var bone := String(part.skin.get_bind_name(i))
		if id >= 0 and id < rig.get_bone_count():
			bone = rig.get_bone_name(id)
		bytes[i] = roundi(255. * _coverage(bone))
	if eight_weight_surface >= 0:
		return _per_vertex(part.mesh.surface_get_arrays(eight_weight_surface), bytes)
	var lookup := Image.create_from_data(bytes.size(), 1, false, Image.FORMAT_R8, bytes)
	var mask := ImageTexture.create_from_image(lookup)
	part.set_meta(&"_fabric_mask", mask)
	return mask


# The spatial shader exposes four influences. On rigs with eight, reduce
# all eight once for that surface and index the result with VERTEX_ID.
static func _per_vertex(data: Array, coverage: PackedByteArray) -> Texture2D:
	var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
	var count: int = data[Mesh.ARRAY_VERTEX].size()
	var height := ceili(count / 256.)
	var pixels := PackedByteArray()
	pixels.resize(256 * height)
	for i in count:
		var value := 0.
		for j in 8:
			var at := i * 8 + j
			if weights[at] > .0 and bones[at] >= 0 and bones[at] < coverage.size():
				value += weights[at] * coverage[bones[at]]
		pixels[i] = roundi(clampf(value, 0., 255.))
	return ImageTexture.create_from_image(Image.create_from_data(256, height, false, Image.FORMAT_R8, pixels))
