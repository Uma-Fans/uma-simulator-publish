## The only animation layer that writes into Skeleton3D. Cache the model
## rest frame on bind and restore any channels absent from the next sample.
extends RefCounted

var rig: Skeleton3D
var rest: Dictionary[StringName, Vector3] = {}
var size := 1.0
var facial_bones: Array[StringName] = []
# Dense arrays share the skeleton's indices. The dictionaries only
# translate the sparse channels supplied by the sampler, once per key.
var _index: Dictionary[StringName, int] = {}
var _offset_index: Dictionary[StringName, int] = {}
var _offset_axes: Array[Basis] = []
var _origin := PackedVector3Array()
var _scale := PackedVector3Array()
var _axes: Array[Quaternion] = []
var _local: Array[Quaternion] = []
var _to_local: Array[Quaternion] = []
var _gathered: Array[StringName] = []
var _moved: Array[StringName] = []
var _face_ids := PackedInt32Array()
var _face_names: Array[StringName] = []
var _face_values := PackedVector3Array()
var _applied: Array[StringName] = []
var _rotation_ids := PackedInt32Array()
var _hip: int
var _hip_to_local: Basis


func bind(model: Node3D) -> void:
	var rigs := model.find_children("*", "Skeleton3D", true, false)
	rig = null if rigs.is_empty() else rigs[0] as Skeleton3D
	facial_bones.clear()
	_applied.clear()
	_gathered.clear()
	_rotation_ids.clear()
	_index.clear()
	_offset_index.clear()
	_moved.clear()
	_face_ids.clear()
	_face_names.clear()
	_face_values.clear()
	rest.clear()
	if not rig:
		return
	var frame := model.global_transform.affine_inverse() * rig.global_transform
	var count := rig.get_bone_count()
	_origin.resize(count)
	_scale.resize(count)
	_axes.resize(count)
	_local.resize(count)
	_to_local.resize(count)
	_offset_axes.resize(count)
	for i in count:
		var bone := rig.get_bone_name(i)
		var joint := frame * rig.get_bone_global_rest(i)
		rest[bone] = joint.origin
		var local := rig.get_bone_rest(i)
		_index[bone] = i
		_origin[i] = local.origin
		_scale[i] = local.basis.get_scale()
		_axes[i] = joint.basis.orthonormalized().get_rotation_quaternion()
		_local[i] = local.basis.get_rotation_quaternion()
		_to_local[i] = _local[i] * _axes[i].inverse()
		var facial := bone.begins_with("Eye") or bone.begins_with("Mouth") or bone.begins_with("Cheek") or bone in [&"Chin", &"Tongue", &"Tooth_up", &"Tooth_bottom"]
		facial = facial and not bone.ends_with("_end") and not "locator" in bone and not "tear_attach" in bone
		if facial:
			facial_bones.append(bone)
		if (bone.begins_with("Sp_") and bone.ends_with("_00")) or facial:
			var origin := rig.get_bone_global_rest(rig.get_bone_parent(i))
			_offset_index[bone] = i
			_offset_axes[i] = (frame * origin).basis.inverse()
	_hip = _index[&"Hip"]
	var parent := rig.get_bone_parent(_hip)
	_hip_to_local = (frame * rig.get_bone_global_rest(parent)).basis.inverse()
	size = (rest.Thigh_L.y - rest.Ankle_L.y) / 0.74


func apply(shift: Vector3, turns: Dictionary[StringName, Quaternion],
		offsets: Dictionary[StringName, Vector3], features: Dictionary[StringName, Vector3],
		gathers: Dictionary[StringName, float]) -> void:
	for name in _moved:
		if not offsets.has(name) and not features.has(name):
			var index := _index[name]
			rig.set_bone_pose_position(index, _origin[index])
	_moved.clear()
	for name in offsets:
		var i := _offset_index.get(name, -1) as int
		if i < 0 or features.has(name):
			continue
		rig.set_bone_pose_position(i, _origin[i] + _offset_axes[i] * offsets[name])
		_moved.append(name)
	_translate_face(features, offsets)
	for name in _gathered:
		if not gathers.has(name):
			var index := _index[name]
			rig.set_bone_pose_scale(index, _scale[index])
	_gathered.clear()
	for name in gathers:
		var index := _index[name]
		rig.set_bone_pose_scale(index, _scale[index] * gathers[name])
		_gathered.append(name)
	# While running the sequence is stable. Reuse only the matching
	# prefix. Clear any missing channels in the old suffix before
	# replacing it, including when the new sequence is shorter.
	rig.set_bone_pose_position(_hip, _origin[_hip] + _hip_to_local * shift)
	var slot := 0
	var old := _applied.size()
	for bone in turns:
		if slot < old and _applied[slot] != bone:
			_restore_tail(turns, slot)
			old = slot
		if slot >= old:
			_applied.append(bone)
			_rotation_ids.append(_index.get(bone, -1))
		var i := _rotation_ids[slot]
		slot += 1
		if i < 0:
			continue
		var local := _to_local[i] * turns[bone] * _axes[i]
		rig.set_bone_pose_rotation(i, local.normalized())
	if slot < old:
		_restore_tail(turns, slot)


func _restore_tail(turns: Dictionary[StringName, Quaternion], start: int) -> void:
	for j in range(start, _applied.size()):
		var i := _rotation_ids[j]
		if i >= 0 and not turns.has(_applied[j]):
			rig.set_bone_pose_rotation(i, _local[i])
	_rotation_ids.resize(start)
	_applied.resize(start)


# Eyelids and brows can hold exactly still for hundreds of frames. Keep
# their slots separate from garment offsets, which change order often.
func _translate_face(features: Dictionary[StringName, Vector3],
		offsets: Dictionary[StringName, Vector3]) -> void:
	var slot := 0
	var matched := _face_names.size()
	for bone in features:
		if slot < matched and _face_names[slot] != bone:
			_restore_face(features, offsets, slot)
			matched = slot
		var value := features[bone]
		if slot >= matched:
			_face_names.append(bone)
			_face_ids.append(_offset_index.get(bone, -1))
			_face_values.append(value)
		elif value == _face_values[slot]:
			slot += 1
			continue
		else:
			_face_values[slot] = value
		var i := _face_ids[slot]
		if i >= 0:
			rig.set_bone_pose_position(i, _origin[i] + _offset_axes[i] * value)
		slot += 1
	if slot < matched:
		_restore_face(features, offsets, slot)


func _restore_face(features: Dictionary[StringName, Vector3],
		offsets: Dictionary[StringName, Vector3], start: int) -> void:
	for slot in range(start, _face_names.size()):
		var i := _face_ids[slot]
		var bone := _face_names[slot]
		if i >= 0 and not features.has(bone) and not offsets.has(bone):
			rig.set_bone_pose_position(i, _origin[i])
	_face_names.resize(start)
	_face_ids.resize(start)
	_face_values.resize(start)
