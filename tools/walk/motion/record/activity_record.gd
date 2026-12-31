## Consecutive physics ticks of the bound skeleton. The optional binary stream
## stores the model-space joint rotations in Blender axes, independent of rig units.
extends RefCounted

const Face := preload("res://game/main/animation/face.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const Stage := preload("res://tools/walk/motion/record/activity_stage.gd")
var stage := Stage.new()
var expression: Face
var peaks := {}
var count := 0
var motions := {}
var invalid := false
var _clip: String
var _slug: String
var _pose: Pose
var _frame: Transform3D
var _indices := PackedInt32Array()
var _names := PackedStringArray()
var _previous := PackedVector4Array()
var _directory: String
var _file: FileAccess
var _xyz: FileAccess
var _face: FileAccess
var _features := PackedStringArray()
var _expression := PackedVector3Array()
var _tracks := {}
var _metadata := []
var _sample := PackedFloat32Array()
var _seen := {}


func bind(model: Node3D, pose: Pose, slug: String, folder: String, verify: bool) -> void:
	_slug = slug
	_pose = pose
	_directory = folder
	_frame = model.global_transform.affine_inverse() * pose.rig.global_transform
	_indices.clear()
	_names.clear()
	_seen.clear()
	_tracks = {}
	_metadata = []
	count = 0
	var portrait := verify and not folder.is_empty() and not "--cloth-only" in OS.get_cmdline_user_args()
	for name in pose.turns:
		if pose.rest.has(name) and not (portrait and pose.facial_bones.has(name)):
			_names.append(name)
			_seen[name] = true
	_names.sort()
	_features.clear()
	if portrait:
		for bone in pose.facial_bones:
			if not _seen.has(bone):
				_features.append(bone)
				_seen[bone] = true
		_expression.resize(_features.size())
		_names.append_array(_features)
	for name in _names:
		_indices.append(pose.rig.find_bone(name))
	_previous.resize(_indices.size())
	_sample.resize(3 + _indices.size() * 4)
	if folder.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(folder)
	_file = FileAccess.open(folder.path_join(slug + ".f32"), FileAccess.WRITE)
	if verify:
		if not _features.is_empty():
			_face = FileAccess.open(folder.path_join(slug + ".face"), FileAccess.WRITE)
		_xyz = FileAccess.open(folder.path_join(slug + ".xyz"), FileAccess.WRITE)
		stage.begin(folder.path_join(slug + ".props"), "--props" in OS.get_cmdline_user_args())


func begin(name: String) -> void:
	_clip = name
	_tracks[name] = {"start":count, "length":0}
	if not peaks.has(name):
		peaks[name] = [0.0, "", "", 0]
		motions[name] = 0


func capture(at: Transform3D, extra := {}) -> void:
	var tick: int = _tracks[_clip].length
	for bone in _pose.turns:
		if not _seen.has(bone) and _pose.rest.has(bone):
			_seen[bone] = true
			invalid = true
			push_error("Unrecorded animated bone %s in %s/%s" % [bone, _slug, _clip])
	var rig := _pose.rig
	var xyz := PackedVector3Array()
	var worst := 1.0
	var index := 0
	for i in _indices.size():
		var q := rig.get_bone_pose_rotation(_indices[i])
		var point := Vector4(q.x, q.y, q.z, q.w)
		var dot := absf(_previous[i].dot(point))
		if tick > 0 and dot < worst:
			worst = dot
			index = i
		if not q.is_finite():
			invalid = true
		_previous[i] = point
		if _file:
			var turn: Quaternion = _pose.turns.get(_names[i], Quaternion.IDENTITY)
			var j := 3 + i * 4
			_sample[j] = turn.w
			_sample[j+1] = turn.x
			_sample[j+2] = -turn.z
			_sample[j+3] = turn.y
		if _xyz:
			var p := (_frame * rig.get_bone_global_pose(_indices[i])).origin
			xyz.append(Vector3(p.x, -p.z, p.y))
	var angle := rad_to_deg(2.0 * acos(clampf(worst, 0, 1)))
	if angle > peaks[_clip][0]:
		peaks[_clip] = [angle, _slug, _names[index], tick]
	if _file:
		_sample[0] = _pose.shift.x
		_sample[1] = -_pose.shift.z
		_sample[2] = _pose.shift.y
		_file.store_buffer(_sample.to_byte_array())
		if _face:
			for i in _features.size():
				var v: Vector3 = _pose.features.get(_features[i], Vector3.ZERO)
				_expression[i] = Vector3(v.x, -v.z, v.y)
			_face.store_buffer(_expression.to_byte_array())
		if _xyz:
			_xyz.store_buffer(xyz.to_byte_array())
			extra.root = transform_row(at)
			if _face and expression and expression.active:
				extra.lids = [expression.lids.x, expression.lids.y]
				extra.gaze = [expression.eyes.x, expression.eyes.y]
				extra.focus = expression.focus
				extra.smile = expression.smile
				extra.jaw = expression.opening
			extra.motion = Pose.Motion.keys()[_pose.motion]
			extra.mix = _pose.mix
			if _pose.offsets:
				extra.offsets = {}
				for name in _pose.offsets:
					var v := _pose.offsets[name]
					extra.offsets[name] = [v.x, -v.z, v.y]
			if _pose.gathers:
				extra.gathers = _pose.gathers.duplicate()
			extra.phase = _pose.progress
			extra.effort = _pose.effort
			extra.impact = _pose.impact
			extra.lateral = _pose.lateral
			if not _pose.use_sculpts:
				extra.keys = _pose.reference_events.duplicate()
			_metadata.append(extra)
	_tracks[_clip].length += 1
	motions[_clip] += 1
	count += 1


static func transform_row(at: Transform3D) -> Array:
	var q := at.basis.orthonormalized().get_rotation_quaternion()
	return [at.origin.x, at.origin.y, at.origin.z, q.w, q.x, q.y, q.z]


func finish() -> void:
	if _file:
		_file.close()
		_file = null
		if _face:
			_face.close()
			_face = null
		if _xyz:
			stage.finish()
			_xyz.close()
			_xyz = null
		var data := {"slug":_slug, "size":_pose.size, "bones":_names, "facial":_features.size(), "clips":_tracks,
				"frames":count, "fitted":_pose.use_sculpts, "geometry":stage.geometry, "metadata":_metadata, "fps":60}
		var meta := FileAccess.open(_directory.path_join(_slug + ".json"), FileAccess.WRITE)
		meta.store_string(JSON.stringify(data))
		meta.close()


func report() -> void:
	for name in peaks:
		print(name, " ", motions[name], " ticks, peak ", peaks[name])
