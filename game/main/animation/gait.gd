## Blend ground and activity poses, then apply the final presentation layers.
extends RefCounted

const StepTurn := preload("res://game/main/animation/stride/step_turn.gd")
const Reaction := preload("res://game/main/animation/actions/reaction.gd")
const Face := preload("res://game/main/animation/face.gd")
const Gesture := preload("res://game/main/animation/actions/gesture.gd")
const Footing := preload("res://game/main/animation/stride/footing.gd")
const Follow := preload("res://game/main/animation/actions/activity_follow.gd")
const Curves := preload("res://game/main/animation/baked/motion_curves.tres")
const Outfit := preload("res://game/main/animation/outfits/outfit_motion.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const StrideState := preload("res://game/main/animation/stride/stride_state.gd")
const LegMotion := preload("res://game/main/animation/stride/leg_motion.gd")
const StridePose := preload("res://game/main/animation/stride/stride_pose.gd")
const BREATH_PERIOD := StridePose.BREATH_PERIOD

var apply_edits := true
var pose := Pose.new()
var reaction := Reaction.new()
var gesture := Gesture.new()
var face := Face.new()
var turn := StepTurn.new()

# Race playback and motion authoring can start midway through a stride.
var phase: float:
	get: return _state.phase
	set(value): _state.phase = value
var speed: float:
	get: return _state.speed
	set(value): _state.speed = value
var recovery: float:
	get: return _state.recovery

var _push_off := {}
var _push_offsets := {}
var _push_gathers := {}
var _push_height := Vector3.ZERO
const WardrobeMotion := preload("res://game/main/animation/outfits/wardrobe_motion.gd")
var wardrobe_motion: WardrobeMotion
var _outfit := Outfit.new()
var _time := 0.0
var _state := StrideState.new()
var _legs := LegMotion.new(_state, pose, _outfit)
var _body := StridePose.new(_state, pose, _outfit, _legs)
var _last_action := Callable()
var _last_weight := 0.0


static func support(stride: float) -> float:
	return LegMotion.support(stride)


# Phase 0 and 1/2 are the centres of support. A visual or sound observer
# needs the leading edge of the same support window used by LegMotion.
func touchdown() -> Vector2:
	if _state.stride <= 0. or _state.moving <= 0. or pose.size <= 0.:
		return Vector2.ZERO
	var reach := _state.stride / pose.size
	var lead := lerpf(LegMotion.WALK_REACH / reach, support(reach), _state.run)
	return Vector2(lead, lead * _state.stride * _state.moving)


func bind(model: Node3D, slug := "") -> void:
	_push_off.clear()
	_push_offsets.clear()
	_push_gathers.clear()
	pose.bind(model)
	if slug.is_empty():
		slug = model.scene_file_path.get_file().get_basename() if model.scene_file_path.ends_with(".glb") else String(model.name)
	pose.style.bind(slug)
	face.bind(model, pose, slug)
	_outfit.bind(model, pose, slug)
	wardrobe_motion = WardrobeMotion.new(model, pose) if model.has_meta("wardrobe_style") else null
	update(0.0, speed, _last_action, _last_weight)


# Capture the final footfall or the pose just before water entry. Neither
# transition should keep sampling the free leg of a running cycle.
func capture_departure(brace := Vector3.ZERO) -> void:
	_legs.reset()
	_push_off = pose.turns.duplicate()
	_push_offsets = pose.offsets.duplicate()
	_push_gathers = pose.gathers.duplicate()
	# Jumping samples its own obstacle clearance. Water entry, on the
	# other hand, starts from the complete, visibly braced position.
	_push_height = pose.shift - brace


func reset() -> void:
	turn.reset()
	reaction.reset()
	gesture.reset()
	face.reset()
	_outfit.secondary.reset()
	_state.reset()
	_legs.reset()
	_push_off.clear()
	_push_offsets.clear()
	_push_gathers.clear()
	_time = 0.0
	update(0.0, 0.0)


func on_foot(delta: float, measured: float, yaw_rate: float, climb_rate: float,
		surface: Footing, brace: Vector3, action := Callable(), weight := .0) -> void:
	if not pose.rig:
		return
	_state.surface = surface
	_sample(delta, measured, action, weight, yaw_rate, climb_rate, 0, false)
	_state.surface = null
	pose.shift += brace
	_outfit.secondary.finish_head(pose, delta)
	pose.apply()


# Ground travel, including race playback, shares one continuous stride clock.
# Object transfers normally sample both poses. Leaving the ground and
# entering water use the last supported frame as their outgoing pose.
func update(delta: float, measured: float, action := Callable(), weight := 0.0,
		yaw_rate := 0.0, climb_rate := 0.0, start_drive := 0.0, easing := false,
		accent := Callable()) -> void:
	if not pose.rig:
		return
	_sample(delta, measured, action, weight, yaw_rate, climb_rate, start_drive, easing, accent)
	_outfit.secondary.finish_head(pose, delta)
	pose.apply()


# During an approach the player may still be fully walking. The garment
# starts gathering before the hand or the hip reaches the object.
func transfer(delta: float, measured: float, action: Callable, weight: float,
		surface: Pose.Support, pressure: Vector2, room := Vector3.ZERO) -> void:
	if not pose.rig:
		return
	_sample(delta, measured, action, weight, 0.0, 0.0, 0.0, false)
	_outfit.passage(surface, pressure, delta)
	pose.shift += room
	_outfit.secondary.finish_head(pose, delta)
	pose.apply()


func _sample(delta: float, measured: float, action: Callable, weight: float, yaw_rate: float,
		climb_rate: float, start_drive: float, easing: bool, accent := Callable()) -> void:
	_last_action = action
	_last_weight = weight
	# A replay can start in full stride after an idle preview. Only prime
	# the fabric on placement, never when the input wind itself changes.
	var placed := _time == 0.0 or speed - _state.sampled_speed > 4.0
	_time += delta
	var engaged := accent.is_valid() or reaction.kind != Reaction.Kind.NONE or turn.amount > 0.0
	_state.advance(delta, measured, weight, yaw_rate, climb_rate, easing, engaged, pose.size)
	pose.clock = _time
	pose.begin()
	if weight >= 1.0 or weight <= 0.0:
		_push_off.clear()
		_push_offsets.clear()
		_push_gathers.clear()
	if weight < 1.0 and _push_off.is_empty():
		_body.sample(start_drive, weight, turn, apply_edits)
		if wardrobe_motion:
			# Only the ground FK assumes a T-pose. Arm IK, gestures and the
			# captured takeoff already use the actual model's rest axes.
			wardrobe_motion.align_stride(pose)
		if easing:
			pose.sculpt(&"coast", phase, _state.moving * (1.0 - _state.power))
	if weight > 0.0:
		# A full action already has a clean pose. Save ground channels
		# only during a blend without a captured departure.
		var ground := _push_off
		var offsets := _push_offsets
		var shift := _push_height
		if weight < 1.0 and ground.is_empty():
			ground = pose.turns.duplicate()
			offsets = pose.offsets.duplicate()
			shift = pose.shift
			pose.begin()
		pose.mix = weight
		action.call(pose)
		if pose.motion in [Pose.Motion.JUMP, Pose.Motion.LEAP]:
			_legs.land(delta)
		Follow.sample(pose, _outfit)
		if weight < 1.0:
			pose.blend(ground, shift, weight)
			# Support pressure already includes mix. Fade out the outgoing
			# waistband offset independently of that incoming displacement.
			for panel in offsets:
				pose.offsets[panel] = pose.offsets.get(panel, Vector3.ZERO) + offsets[panel] * (1.0 - weight)
			if pose.motion == Pose.Motion.SWIM and not _push_off.is_empty():
				for panel in _push_gathers:
					pose.gathers[panel] = lerpf(_push_gathers[panel], 1.0, weight)
		if not pose.toe_pins.is_empty():
			pose.hold_feet(1.0 - smoothstep(.06, 1.45, speed) if pose.motion == Pose.Motion.JUMP else 1.0)
	_outfit.finish_frame(_state, start_drive, easing, accent.is_valid())
	gesture.sample(pose, delta, speed)
	reaction.sample(pose, delta, speed, gesture.kind != Gesture.Kind.NONE)
	if accent.is_valid():
		accent.call(pose)
	_outfit.secondary.sample(pose, delta, _state.drive, yaw_rate, recovery,
			turn.amount * smoothstep(.24, 1.75, absf(turn.angle)), placed)
	if wardrobe_motion:
		wardrobe_motion.sample(pose, _state, delta, 1.0 - weight)
	face.sample(pose, delta, speed, yaw_rate, start_drive, recovery)
