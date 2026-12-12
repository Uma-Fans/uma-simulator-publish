extends RefCounted

# 动作库采样器：从 art/characters/motions/<slug>.res 读取 24 关节旋转轨与 Hip 位移轨，
# 负责循环首尾接缝混合、动作切换淡入淡出及步态净位移剥离（由胶囊统一提供世界移动）。
const StrideBlend := preload("res://game/runner/pose/stride-blend.gd")
const CHARACTERS_DIR := "res://art/characters"
const DEFAULT_CHARACTER := "res://art/characters/special-week.glb"
const MOTIONS_DIR := "res://art/characters/motions"
const FADE := 0.19
const SOURCE_FPS := 30.0
const LOOP_JOIN := 2.0 / SOURCE_FPS
const IDLE_LOOP_JOIN := 6.0 / SOURCE_FPS
const TORSO := [&"Hip", &"Waist", &"Spine", &"Chest", &"Neck", &"Head"]
const ARMS := [
	&"Shoulder_L", &"Shoulder_R", &"Arm_L", &"Arm_R", &"Elbow_L", &"Elbow_R",
	&"Wrist_L", &"Wrist_R", &"Hand_Attach_L", &"Hand_Attach_R",
]
const LEGS := [
	&"Thigh_L", &"Thigh_R", &"Knee_L", &"Knee_R", &"Ankle_L", &"Ankle_R", &"Toe_L", &"Toe_R",
]
const BODY_BONES := TORSO + ARMS + LEGS

class Frame:
	var pose: Dictionary[StringName, Quaternion] = {}
	var pelvis := Vector3.INF

	func blend(other: Frame, amount: float) -> void:
		for bone in pose:
			if other.pose.has(bone):
				pose[bone] = pose[bone].slerp(other.pose[bone], amount)
		if pelvis.is_finite() and other.pelvis.is_finite():
			pelvis = pelvis.lerp(other.pelvis, amount)


var _current := Frame.new()
var _outgoing := Frame.new()
var _secondary := Frame.new()
var pose: Dictionary[StringName, Quaternion]:
	get: return _current.pose
var pelvis: Vector3:
	get: return _current.pelvis
var weight := 0.0
var action := &""

var _library: AnimationLibrary
var _info: Dictionary = {}
var _tracks: Dictionary[StringName, Dictionary] = {}
var _hips: Dictionary[StringName, int] = {}
var _from_gait := &""
var _previous_mix := 0.0
var _sprint_mix := 0.0
var _hip_rest := Vector3.ZERO
var _up := Vector3.UP
var _sprint_lift := 0.0
var _fade := 1.0
var _initial_weight := 0.0
var _metres_per_unit := 1.0


func bind(rig: Skeleton3D, library_path: String, metres_per_unit: float = 1.0) -> bool:
	if not ResourceLoader.exists(library_path):
		return false
	_library = load(library_path) as AnimationLibrary
	if _library == null:
		return false
	_metres_per_unit = metres_per_unit
	var hip := rig.find_bone(&"Hip")
	if hip < 0:
		return false
	_hip_rest = rig.get_bone_rest(hip).origin
	var parent := rig.get_bone_parent(hip)
	var axes := rig.global_basis
	if parent >= 0:
		axes *= rig.get_bone_global_rest(parent).basis
	_up = (axes.inverse() * Vector3.UP).normalized()
	# The reference sprint's low toe is 5% of standing hip height below
	# the run's. Compensate in skeleton units, before mixing the clips.
	_sprint_lift = 0.05 * (rig.global_basis * rig.get_bone_global_rest(hip).origin).y / metres_per_unit
	if uses_roster_motions():
		_info = _library.get_meta(&"roster_motions")
	else:
		var info_path := library_path.get_basename() + ".json"
		if FileAccess.file_exists(info_path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(info_path))
			if parsed is Dictionary:
				_info = parsed
	for name: StringName in _library.get_animation_list():
		var animation := _library.get_animation(name)
		var tracks: Dictionary[StringName, int] = {}
		for track in animation.get_track_count():
			var path := animation.track_get_path(track)
			if path.get_subname_count() != 1:
				continue
			var bone := path.get_subname(0)
			if bone not in BODY_BONES or rig.find_bone(bone) == -1:
				continue
			match animation.track_get_type(track):
				Animation.TYPE_ROTATION_3D:
					tracks[bone] = track
				Animation.TYPE_POSITION_3D:
					if bone == &"Hip":
						_hips[name] = track
		_tracks[name] = tracks
	return true


func has(name: StringName) -> bool:
	return _tracks.has(name) and not _tracks[name].is_empty()


func transitioning() -> bool:
	return _fade < 1.0


func has_generated_run() -> bool:
	var info: Dictionary = _info.get("run", {})
	return _tracks.get(&"run", {}).size() == BODY_BONES.size() and _hips.has(&"run") \
		and float(info.get("speed_per_rig_unit", 0.0)) > 0.0 and float(info.get("cycle", 0.0)) > 0.0


func uses_roster_motions() -> bool:
	return _library != null and _library.has_meta(&"roster_motions")


func speed(name: StringName, fallback: float) -> float:
	var info: Dictionary = _info.get(String(name), {})
	var native := float(info.get("speed_per_rig_unit", 0.0)) * _metres_per_unit
	if has(name) and native > 0.0:
		return native
	var measured := float(info.get("speed", 0.0))
	return measured if has(name) and measured >= 0.25 else fallback


func period(name: StringName, fallback: float) -> float:
	if not has(name):
		return fallback
	var animation := _library.get_animation(name)
	return float(_info.get(String(name), {}).get("cycle", animation.length))


func contact_phase(name: StringName, fallback: float) -> float:
	return float(_info.get(String(name), {}).get("contact_phase", fallback))


func jump_takeoff_phase() -> float:
	return float(_info.get("jump", {}).get("takeoff_phase", 0.19))


func reset() -> void:
	_current.pose.clear()
	_current.pelvis = Vector3.INF
	_outgoing.pose.clear()
	_from_gait = &""
	_sprint_mix = 0.0
	weight = 0.0
	action = &""
	_fade = 1.0


func sample(name: StringName, phase: float, loop: bool, delta: float, sprint_mix: float = 0.0) -> void:
	if not has(name):
		name = &""
	if name != action:
		# Keep both cycles moving on the same support leg. An interruption
		# starts at the actual blended frame, even halfway through a fade.
		_from_gait = &""
		if _fade >= 1.0 and action in StrideBlend.PHASE and name in StrideBlend.PHASE:
			_from_gait = action
			_previous_mix = _sprint_mix
		else:
			_outgoing.pose.assign(pose)
			_outgoing.pelvis = pelvis
		_initial_weight = weight
		action = name
		_fade = 0.0
	_fade = minf(1.0, _fade + delta / FADE)
	var mix := smoothstep(0.0, 1.0, _fade)
	weight = lerpf(_initial_weight, 0.0 if action == &"" else float(_info.get(String(action), {}).get("weight", 1.0)), mix)
	if action == &"":
		if weight <= 0.0:
			_current.pose.clear()
			_current.pelvis = Vector3.INF
		return
	_sprint_mix = sprint_mix if action == &"run" and has(&"sprint") else 0.0
	_read_blend(_current, action, phase, loop, _sprint_mix)
	if mix < 1.0:
		if _from_gait != &"":
			_read_blend(_outgoing, _from_gait, phase, true, _previous_mix)
		_current.blend(_outgoing, 1.0 - mix)


func _read_blend(frame: Frame, name: StringName, phase: float, loop: bool, sprint_mix: float) -> void:
	_read_frame(frame, name, phase, loop)
	if sprint_mix > 0.0:
		_read_frame(_secondary, &"sprint", phase, true)
		frame.blend(_secondary, sprint_mix)


func _read_frame(frame: Frame, name: StringName, phase: float, loop: bool) -> void:
	var animation := _library.get_animation(name)
	var info: Dictionary = _info.get(String(name), {})
	var start := clampf(float(info.get("start", 0.0)), 0.0, animation.length - 0.05)
	var end := clampf(float(info.get("end", animation.length)), start + 0.05, animation.length)
	var length := period(name, end - start) if loop else end - start
	var offset := float(StrideBlend.PHASE.get(name, 0.0)) if uses_roster_motions() else 0.0
	var progress := fposmod(phase + offset, 1.0) if loop else clampf(phase, 0.0, 1.0)
	if info.get("reverse", false):
		progress = 1.0 - progress
	var time := start + progress * length
	var edge := minf(progress, 1.0 - progress) * length
	var margin := minf(start, animation.length - (start + length))
	var join := LOOP_JOIN
	if name == &"idle" and loop:
		join = maxf(join, minf(IDLE_LOOP_JOIN, minf(length * 0.25, margin)))
	var seam := (1.0 - smoothstep(0.0, join, edge)) * 0.5 if loop else 0.0
	var trimmed := margin + 0.0001 < join
	var near_time := start if progress < 0.5 else start + length
	var seam_time := (near_time if trimmed else time) + (length if progress < 0.5 else -length)
	frame.pose.clear()
	var tracks := _tracks[name]
	for bone: StringName in tracks:
		var track: int = tracks[bone]
		var rotation := animation.rotation_track_interpolate(track, time)
		if seam > 0.0:
			var other := animation.rotation_track_interpolate(track, seam_time)
			if trimmed:
				# A cropped take has no neighbouring frames beyond its ends.
				# Fade the endpoint error without slowing to a held endpoint.
				other = other * animation.rotation_track_interpolate(track, near_time).inverse() * rotation
			rotation = rotation.slerp(other, seam)
		frame.pose[bone] = rotation
	frame.pelvis = Vector3.INF
	if not _hips.has(name):
		return
	var hip := _hips[name]
	var travel := Vector3.ZERO
	if loop and name in [&"walk", &"jog", &"sprint"]:
		travel = (animation.position_track_interpolate(hip, start + length)
			- animation.position_track_interpolate(hip, start)).slide(_up)
	# Remove net travel on BOTH sides before either seam or action blending.
	# The packer already stores in-place run data.
	frame.pelvis = animation.position_track_interpolate(hip, time) - travel * progress
	if seam > 0.0:
		var other := animation.position_track_interpolate(hip, seam_time) - travel * ((seam_time - start) / length)
		if trimmed:
			other += frame.pelvis - (animation.position_track_interpolate(hip, near_time)
				- travel * ((near_time - start) / length))
		frame.pelvis = frame.pelvis.lerp(other, seam)
	if name == &"sprint":
		frame.pelvis += _up * _sprint_lift
	elif name not in StrideBlend.PHASE:
		frame.pelvis = _hip_rest + _up * (frame.pelvis - _hip_rest).dot(_up)
