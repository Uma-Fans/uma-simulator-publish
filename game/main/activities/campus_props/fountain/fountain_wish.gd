## One coin and a short, deterministic splash. Sample the release position
## from the blended skeleton, then let the coin fly independently of the hand.
extends RefCounted

const StandingPose := preload("res://game/main/activities/campus_props/performance.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const COIN := preload("res://game/main/activities/campus_props/fountain/wish_coin.gdshader")
const WATER := preload("res://game/main/activities/campus_props/fountain/wish_water.gdshader")
const FLIGHT := .76
const IMPACT := StandingPose.THROW + FLIGHT
const DROPS := 34
enum Splash { WAVES, CROWN, JET, SPRAY }

var _coin: MeshInstance3D
var _ring: MeshInstance3D
var _water: Array[ShaderMaterial] = []
var _previous := .0
var _launch := Vector3.ZERO
var _axis := Basis.IDENTITY
var _landing: Vector3
var _released := false


func start(player: CharacterBody3D, landing: Vector3) -> void:
	_landing = landing
	_released = false
	_previous = .0
	var disk := CylinderMesh.new()
	disk.height = .004
	disk.top_radius = .023
	disk.bottom_radius = .023
	disk.radial_segments = 96
	var gold := ShaderMaterial.new()
	gold.shader = COIN
	gold.render_priority = 1
	disk.material = gold
	_coin = _part(player, disk)
	_coin.hide()
	var patch := PlaneMesh.new()
	patch.size = Vector2.ONE
	_ring = _part(player, patch)
	# The character still has to approach the rim. Keep the impact at the
	# sampled water point while the parent body walks into position.
	_ring.top_level = true
	_ring.global_position = landing
	_ring.hide()
	_water_surface(_ring, Splash.WAVES)
	var sheet := CylinderMesh.new()
	sheet.height = 1.
	sheet.cap_top = false
	sheet.cap_bottom = false
	sheet.radial_segments = 96
	sheet.rings = 7
	_water_surface(_part(_ring, sheet), Splash.CROWN)
	_water_surface(_part(_ring, sheet), Splash.JET)
	_spray()


func _water_surface(node: GeometryInstance3D, part: Splash) -> void:
	var water := ShaderMaterial.new()
	water.shader = WATER
	water.set_shader_parameter("part", part)
	# Draw the surface patch after the pool glass, behind the sheet and beads.
	water.render_priority = 2 + part
	node.material_override = water
	_water.append(water)


func _spray() -> void:
	var bead := SphereMesh.new()
	bead.radius = 1.
	bead.height = 2.
	bead.radial_segments = 10
	bead.rings = 5
	var points := MultiMesh.new()
	points.mesh = bead
	points.transform_format = MultiMesh.TRANSFORM_3D
	points.use_custom_data = true
	points.instance_count = DROPS
	# Separate the directions from launch times and speeds. No random
	# state or particle warmup is needed to reproduce a particular impact.
	for i in DROPS:
		var n := i + 1.
		points.set_instance_transform(i, Transform3D.IDENTITY)
		points.set_instance_custom_data(i, Color(fmod(.618*n, 1.), fmod(.274*n, 1.),
				fmod(.447*n, 1.), fmod(.751*n, 1.)))
	var spray := MultiMeshInstance3D.new()
	spray.multimesh = points
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.add_child(spray)
	_water_surface(spray, Splash.SPRAY)


func _part(parent: Node, mesh: Mesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


# The gaze sampler and the coin renderer read the same ballistic path.
func point(t: float) -> Vector3:
	var u := clampf((t - StandingPose.THROW) / FLIGHT, 0, 1)
	return _launch.lerp(_landing, u) + Vector3.UP * (4.905 * FLIGHT * FLIGHT * u * (1. - u))


# Hand_Attach is guaranteed by the roster. Fingertips are optional
# on a replacement rig, so retain a palm launch for those models.
func _pinch(p: Pose) -> void:
	var rig := p.rig
	if not p.rest.has("Thumb_03_R") or not p.rest.has("Index_03_R"):
		var palm := rig.get_bone_global_pose(rig.find_bone("Hand_Attach_R")).origin
		_launch = rig.to_global(palm) + Vector3.UP * .025
		_axis = Basis.IDENTITY
		return
	var thumb := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Thumb_03_R")).origin)
	var index := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Index_03_R")).origin)
	var wrist := rig.to_global(rig.get_bone_global_pose(rig.find_bone("Wrist_R")).origin)
	var normal := thumb.direction_to(index)
	var center := thumb.lerp(index, .5)
	var rim := (center - wrist).slide(normal).normalized()
	_axis = Basis.looking_at(rim, normal)
	_launch = center + .013 * rim


func tick(p: Pose, t: float, weight: float) -> void:
	if not _released:
		var before := _launch
		var orientation := _axis
		_pinch(p)
		_released = t >= StandingPose.THROW
		# A physics frame may straddle release. Sample the instant of
		# separation, so the first airborne frame never adds a second step.
		if _released and _previous > 0.:
			var u := inverse_lerp(_previous, t, StandingPose.THROW)
			_launch = before.lerp(_launch, u)
			_axis = orientation.slerp(_axis, u)
		_previous = t
	_coin.visible = weight > .3 and t < IMPACT
	if _coin.visible:
		var u := maxf(.0, (t - StandingPose.THROW) / FLIGHT)
		var frame := _axis * Basis(Vector3.RIGHT, TAU * 2.25 * u)
		_coin.global_transform = Transform3D(frame.scaled(Vector3.ONE * weight), point(t))
	var age := t - IMPACT
	_ring.visible = age >= 0 and age < .85
	if _ring.visible:
		for material in _water:
			material.set_shader_parameter("age", age)
			material.set_shader_parameter("weight", weight)


func reset() -> void:
	if is_instance_valid(_coin):
		_coin.queue_free()
		_ring.queue_free()
	_water.clear()
	_coin = null
	_ring = null
