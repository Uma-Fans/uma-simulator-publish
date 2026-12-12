extends RefCounted

# 角色尾巴的三段骨骼随步态摆动：从根部到梢端依次叠加相位滞后，模拟柔和的甩尾惯性。
const SWAY_DEGREES: Array[float] = [4.5, 11.0, 20.0]
const SEGMENT_WEIGHT: Array[float] = [0.60, 0.32, 0.24]
const PHASE_LAG: Array[float] = [0.20, 0.61, 1.02]
const TAIL_JOINTS := [&"Tail_Ctrl", &"Sp_Hi_Tail0_B_02", &"Sp_Hi_Tail0_B_04"]

var _rig: Skeleton3D
var _joints := PackedInt32Array()
var _rest: Array[Quaternion] = []
var _axes: Array[Quaternion] = []
var _sway := 0.0
var _lift := 0.0
var _turn := 0.0


func bind(body: Skeleton3D, facing: Node3D) -> void:
	_rig = body
	_joints.clear()
	_rest.clear()
	_axes.clear()
	var model_to_rig := facing.global_transform.affine_inverse() * body.global_transform
	for name: StringName in TAIL_JOINTS:
		var index := body.find_bone(name)
		if index < 0:
			continue
		_joints.append(index)
		_rest.append(body.get_bone_rest(index).basis.get_rotation_quaternion())
		var axes := model_to_rig.basis * body.get_bone_global_rest(index).basis
		_axes.append(axes.orthonormalized().get_rotation_quaternion())


func reset() -> void:
	_sway = 0.0
	_lift = 0.0
	_turn = 0.0
	for segment in _joints.size():
		_rig.set_bone_pose_rotation(_joints[segment], _rest[segment])


func step(phase: float, gait: int, effort: float, turn: float, lift: float, delta: float) -> void:
	if _joints.is_empty():
		return
	var blend := 1.0 - exp(-8.0 * delta)
	_sway = lerpf(_sway, SWAY_DEGREES[gait] * effort, blend)
	_lift = lerpf(_lift, lift, blend)
	_turn = lerpf(_turn, turn * 5.0, blend)
	for segment in _joints.size():
		var beat := phase * TAU - PHASE_LAG[segment]
		var swing := _sway * sin(beat)
		var angles := Vector3(_lift + _sway * 0.12 * cos(2.0 * beat), swing * 0.12, swing - _turn)
		var offset := Quaternion.from_euler(angles * (SEGMENT_WEIGHT[segment] * PI / 180.0))
		var axes := _axes[segment]
		_rig.set_bone_pose_rotation(_joints[segment], _rest[segment] * axes.inverse() * offset * axes)
