## Optional clips fill channels not already controlled by the campus solver.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const HemDynamics := preload("res://game/main/animation/outfits/hem_dynamics.gd")
const StrideState := preload("res://game/main/animation/stride/stride_state.gd")

var hem: HemDynamics
var _arm_frame: Dictionary[String, Quaternion] = {}
var _walk: Animation
var _run: Animation
var _tracks: Array[Vector3i] = []
var _axes: Array[Quaternion] = []
var _rest: Array[Quaternion] = []


func _init(model: Node3D, pose: Pose) -> void:
	hem = HemDynamics.new(model, pose.rig, str(model.get_meta("wardrobe_style")))
	if not model.get_meta("wardrobe_variant", false):
		return
	# Fitted exports can have a lowered arm in the bind pose. The stride
	# solver expects a horizontal upper arm, even for a relaxed stance.
	for side: String in ["L", "R"]:
		var axis := pose.rest["Elbow_" + side] - pose.rest["Arm_" + side]
		_arm_frame[side] = Quaternion(axis.normalized(), Vector3.RIGHT if side == "L" else Vector3.LEFT)
	var player: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0]
	player.active = false
	_walk = player.get_animation("Walk")
	_run = player.get_animation("Run")
	var frame := model.global_transform.affine_inverse() * pose.rig.global_transform
	# Pair by node path, never by imported track order.
	for i in _walk.get_track_count():
		var path := _walk.track_get_path(i)
		if path.get_subname_count() != 1:
			continue
		var bone := pose.rig.find_bone(path.get_subname(0))
		var kind := _walk.track_get_type(i)
		var j := _run.find_track(path, kind)
		if j < 0 or bone < 0:
			continue
		var name := pose.rig.get_bone_name(bone)
		if kind != Animation.TYPE_ROTATION_3D or not name.begins_with("Sp_") or "Skirt" in name:
			continue
		var joint := frame * pose.rig.get_bone_global_rest(bone)
		_axes.append(joint.basis.orthonormalized().get_rotation_quaternion())
		_rest.append(pose.rig.get_bone_rest(bone).basis.get_rotation_quaternion())
		_tracks.append(Vector3i(bone, i, j))


func align_stride(pose: Pose) -> void:
	for side in _arm_frame:
		var adjust := _arm_frame[side]
		var elbow := "Elbow_" + side
		if pose.turns.has(elbow) and pose.turns.has("Arm_" + side):
			pose.turns["Arm_" + side] *= adjust
			pose.turns[elbow] = adjust.inverse() * pose.turns[elbow] * adjust


func sample(pose: Pose, state: StrideState, delta: float, weight: float) -> void:
	hem.step(delta, state.speed, state.phase, pose.turns, weight * (1.0 - pose.immersion))
	if _tracks.is_empty() or weight * state.moving <= 0.0:
		return
	var t := fposmod(state.phase + lerpf(0.24, 0.22, state.run), 1.0)
	for i in _tracks.size():
		var track := _tracks[i]
		var name := pose.rig.get_bone_name(track.x)
		if pose.turns.has(name):
			continue
		var rotation := _walk.rotation_track_interpolate(track.y, t * _walk.length).slerp(
				_run.rotation_track_interpolate(track.z, t * _run.length), state.run)
		var turn := _axes[i] * _rest[i].inverse() * rotation * _axes[i].inverse()
		pose.turns[name] = Quaternion.IDENTITY.slerp(turn.normalized(), weight * state.moving)
