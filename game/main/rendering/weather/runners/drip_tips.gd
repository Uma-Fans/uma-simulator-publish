## Select actual skinned vertices from the private importer arrays before
## uploading a model. A bone pivot alone may be well inside a lock or tail.
extends RefCounted

enum Part { HEM, HAIR, TAIL }
const META := &"_rain_tips"

class Tip:
	var part: Part
	var bones: Array[StringName] = []
	var points := PackedVector3Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()

	func bind(rig: Skeleton3D) -> bool:
		indices.clear()
		for bone in bones:
			var index := rig.find_bone(bone)
			if index < 0:
				return false
			indices.append(index)
		return not indices.is_empty()

	func position(rig: Skeleton3D) -> Vector3:
		var point := Vector3.ZERO
		for i in indices.size():
			point += (rig.get_bone_global_pose(indices[i]) * points[i]) * weights[i]
		return rig.to_global(point)


var tips: Array[Tip] = []
var rig: Skeleton3D
var frame := -1
var delay := 0.
var next := 0
var previous := Vector3.INF


static func material_part(slot: String) -> int:
	slot = slot.trim_prefix("CB_")
	if slot.begins_with("mtl_tail"):
		return Part.TAIL
	if slot.begins_with("mtl_chr") and "_hair" in slot:
		return Part.HAIR
	if slot.begins_with("mtl_bdy"):
		return Part.HEM
	return -1


func collect(state: GLTFState) -> void:
	var skins := state.get_skins()
	if skins.size() != 1:
		return
	var nodes := state.get_nodes()
	var joints := skins[0].joints_original
	var binds := skins[0].inverse_binds
	if joints.size() != binds.size():
		return
	var names := PackedStringArray()
	var groups := PackedInt32Array()
	var head := Vector3.INF
	for i in joints.size():
		var bone := nodes[joints[i]].original_name
		names.append(bone)
		var group := -1
		if bone == "Head" and not is_zero_approx(binds[i].basis.determinant()):
			head = binds[i].affine_inverse().origin
		if bone.begins_with("Sp_") and bone.right(2).is_valid_int():
			if bone.begins_with("Sp_He_Hair"):
				group = Part.HAIR
			elif bone.begins_with("Sp_Hi_Tail"):
				group = Part.TAIL
			elif "Skirt" in bone or "Jacket" in bone or "Mantle" in bone:
				group = Part.HEM
		groups.append(group)
	if not head.is_finite():
		return
	var lowest := [INF, INF, INF]
	var candidates: Array[Tip] = [null, null, null]
	for entry in state.get_meshes():
		var mesh := entry.mesh
		# Wardrobe heads share the hair mesh with facial morphs. The
		# world poses use skeletal animation, leaving those morphs at rest.
		if not mesh:
			continue
		for i in mesh.get_surface_count():
			var source := mesh.get_surface_material(i) as StandardMaterial3D
			# Transparent fringe cards can extend beyond the painted edge.
			if not source or not source.albedo_texture or source.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var part := material_part(source.resource_name)
			if part < 0 or "_Alpha" in source.resource_name:
				continue
			var data := mesh.get_surface_arrays(i)
			if data[Mesh.ARRAY_WEIGHTS] == null or data[Mesh.ARRAY_BONES] == null:
				continue
			var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = data[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = data[Mesh.ARRAY_WEIGHTS]
			var count := 8 if weights.size() == vertices.size() * 8 else 4
			if bones.size() != weights.size() or weights.size() != vertices.size() * count:
				continue
			var at := _lowest(vertices, bones, weights, count, groups, part, head, lowest[part])
			if at < 0:
				continue
			var tip := Tip.new()
			tip.part = part as Part
			for j in range(at * count, (at + 1) * count):
				if weights[j] > 0.:
					tip.bones.append(names[bones[j]])
					tip.points.append(binds[bones[j]] * vertices[at])
					tip.weights.append(weights[j])
			candidates[part] = tip
			lowest[part] = vertices[at].y
	for tip in candidates:
		if tip:
			tips.append(tip)


static func _lowest(vertices: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array,
		count: int, groups: PackedInt32Array, part: int, head: Vector3, height: float) -> int:
	var best := -1
	for i in vertices.size():
		var p := vertices[i]
		if p.y >= height:
			continue
		# Reject bangs over the eyes, even on very short cuts.
		if part == Part.HAIR and (p.y > head.y or (p.z > head.z and absf(p.x - head.x) < .08)):
			continue
		var coverage := 0.
		for j in range(i * count, (i + 1) * count):
			if weights[j] <= 0.:
				continue
			if bones[j] < 0 or bones[j] >= groups.size():
				coverage = 0.
				break
			if groups[bones[j]] == part:
				coverage += weights[j]
		if coverage >= .55:
			best = i
			height = p.y
	return best


func attach(model: Node3D) -> void:
	if tips.is_empty():
		return
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	if rigs.size() != 1:
		return
	rig = rigs[0]
	for i in range(tips.size() - 1, -1, -1):
		if not tips[i].bind(rig):
			tips.remove_at(i)
	if not tips.is_empty():
		model.set_meta(META, self)
