extends Node3D

const RunnerSnapshot := preload("res://game/main/apis/race/models/RunnerSnapshot.gd")
const StartingProfile := preload("res://game/main/apis/catalog/models/StartingProfile.gd")
const PracticeRig := preload("res://game/main/player/practice_rig.gd")
const Roster := preload("res://game/main/player/character_roster.gd")
const RaceMotion := preload("res://game/main/racing/runners/race_motion.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Art := preload("res://game/main/ui/skills/skill_icon.gd")
const SkillFX := preload("res://game/main/racing/skills/race_skill_fx.gd")

var gait: Gait
var motion := RaceMotion.new()
var runner_id: int
var title := ""
var _fallback: MeshInstance3D
var _heading := NAN
var _skill_fx: SkillFX
var pose_samples := 0
var pose_slot := 0
var last_footing := Vector2.ZERO
var _pose_elapsed := 0.0
var _rise := 0.0


func build(id: int, profile: StartingProfile, detailed: bool, prepared: Roster.SharedRig = null,
		visual_model: Node3D = null) -> void:
	build_visual(id, profile.name, profile.slug, detailed, prepared, visual_model)


# Free-roam walkers only have a local display name and slug.
func build_visual(id: int, display_name: String, slug: String, detailed: bool, prepared: Roster.SharedRig = null,
		visual_model: Node3D = null) -> void:
	runner_id = id
	title = display_name
	name = "Runner_%02d" % runner_id
	# Adopt only a fresh instance. A campus node must stay with its owner.
	var model := visual_model if visual_model and not visual_model.get_parent() else null
	if detailed and not model:
		model = Roster.instantiate_in_world(slug, prepared)
	if detailed and not model:
		model = PracticeRig.new().build(runner_id)
	if model:
		add_child(model)
		gait = Gait.new()
		gait.bind(model, slug)
	else:
		_fallback = MeshInstance3D.new()
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.26
		capsule.height = 1.56
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color.from_hsv(fposmod(runner_id * 0.618, 1.0), 0.54, 0.88)
		capsule.material = paint
		_fallback.mesh = capsule
		_fallback.position.y = 0.78
		add_child(_fallback)


func skill_feedback(id: int, kind: int, incoming: bool) -> void:
	if not _skill_fx:
		_skill_fx = SkillFX.new()
		add_child(_skill_fx)
	_skill_fx.flash(id, kind, incoming)
	# Use the same announced local burst as the lens. The active list
	# alone cannot distinguish a cast from a received or resumed effect.
	if not incoming and not motion.waiting and motion.acting and motion.acting.place == 0:
		var effect := Art.effect(id) if kind == Art.Kind.SIGNATURE else kind
		if effect == Art.Kind.SPEED or effect == Art.Kind.ACCELERATION:
			motion.acting.burst()


func stage(neighbour: float) -> void:
	motion.set_gate(runner_id, neighbour)


func observe(record: RunnerSnapshot, field: Array[RunnerSnapshot], length: float, outside: float) -> void:
	if motion.acting:
		motion.acting.observe(record, field, length, outside)


# Only the skeleton, fabric and face may skip display frames. Always
# accumulate the full span for stride phase, turns, acting and grade.
func sample_pose(delta: float, speed: float, location: Vector2, climb: float, frame: int, period: int) -> void:
	if delta == 0:
		_pose_elapsed = 0
		_rise = 0
	_pose_elapsed += delta
	_rise += climb * delta
	if period > 1 and (frame + pose_slot) % period != 0 and _pose_elapsed < .085:
		return
	animate(_pose_elapsed, speed, location.x, _rise / _pose_elapsed if _pose_elapsed > 0 else 0.0)
	_pose_elapsed = 0
	_rise = 0
	last_footing = location
	pose_samples += 1


func animate(delta: float, speed: float, from_gate := 0.0, climb_rate := 0.0) -> void:
	if gait:
		# Include bends in the course as well as changes in lane direction.
		var forward := basis.z
		var heading := atan2(forward.x, forward.z)
		var yaw_rate := 0.0
		if delta > 0.0 and is_finite(_heading):
			yaw_rate = angle_difference(_heading, heading) / delta
		_heading = heading
		motion.animate(gait, delta, speed, yaw_rate, from_gate, climb_rate)
	elif _fallback:
		_fallback.position.y = 0.78 + minf(speed*0.003, 0.04) * absf(sin(Time.get_ticks_msec() * 0.016))
