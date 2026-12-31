## A visual-only child of the minimap. All coordinates are already in world space.
extends Node3D

const Journey := preload("res://game/main/ui/navigation/campus_journey.gd")
const HALF_WIDTH := .61
var ribbon := MeshInstance3D.new()
var ring := MeshInstance3D.new()
var beacon := MeshInstance3D.new()
var _revision := -1
var _fade := 0.0


func _ready() -> void:
	name = "GroundGuide"
	top_level = true
	hide()
	_install(ribbon, "Ribbon", preload("res://game/main/ui/navigation/trail.gdshader"))
	var destination := preload("res://game/main/ui/navigation/destination.gdshader")
	_install(ring, "ArrivalRing", destination)
	_install(beacon, "Waypoint", destination)
	var disc := PlaneMesh.new()
	disc.size = Vector2(2.6, 2.6)
	ring.mesh = disc
	var shaft := QuadMesh.new()
	shaft.size = Vector2(1.6, 3.1)
	beacon.mesh = shaft
	beacon.extra_cull_margin = 1.0
	beacon.material_override.set_shader_parameter("upright", true)


func _install(part: MeshInstance3D, label: String, shader: Shader) -> void:
	part.name = label
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var material := ShaderMaterial.new()
	material.shader = shader
	part.material_override = material
	add_child(part)


func display(journey: Journey) -> void:
	if journey.points.is_empty():
		hide()
		return
	if _revision != journey.revision:
		_revision = journey.revision
		_fade = 0
		ring.position = journey.points[-1]
		beacon.position = ring.position + Vector3.UP * 1.55
		ribbon.mesh = _strip(journey) if journey.points.size() > 1 else null
	show()
	ribbon.visible = journey.remaining > Journey.NEARBY
	if ribbon.visible:
		_fade = minf(1, _fade + get_physics_process_delta_time() * 6)
		ribbon.set_instance_shader_parameter("travelled", journey.travelled)
		ribbon.set_instance_shader_parameter("opacity", _fade * smoothstep(Journey.NEARBY, 3.2, journey.remaining))


func _strip(journey: Journey) -> ArrayMesh:
	var points := journey.points
	var vertices := PackedVector3Array()
	var uv := PackedVector2Array()
	var side := Vector3.RIGHT
	for i in points.size():
		var tangent := points[mini(i + 1, points.size() - 1)] - points[maxi(0, i - 1)]
		tangent.y = 0
		if tangent.length_squared() > .000001:
			side = tangent.normalized().cross(Vector3.UP)
		vertices.append(points[i] - side * HALF_WIDTH)
		vertices.append(points[i] + side * HALF_WIDTH)
		uv.append(Vector2(0, journey.metres[i]))
		uv.append(Vector2(1, journey.metres[i]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, arrays)
	return mesh
