## One static batch per rainy world. A small reservoir delays the first few
## drops of a shower, then feeds progressively fewer drips as a gutter drains.
extends MultiMeshInstance3D

const DRIPS := preload("res://game/main/rendering/weather/roof_runoff.gdshader")
const REACH := [17., 13., 9.]
var flow := 0.
var _shader := ShaderMaterial.new()


func _init(sites: PackedVector3Array, race: bool) -> void:
	name = "RoofRunoff"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	_shader.shader = DRIPS
	_shader.set_shader_parameter(&"reach_down", 2.26 if race else 4.32)
	material_override = _shader
	var batch := MultiMesh.new()
	batch.mesh = QuadMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.instance_count = sites.size()
	for i in sites.size():
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, sites[i]))
	multimesh = batch
	extra_cull_margin = 5.


func reset_history() -> void:
	flow = 0.
	visible = false


func advance(rain: float, seconds: float, delta: float, wind: Vector2, daylight: float, quality: int) -> void:
	if rain == 0. and flow == 0.:
		return
	flow = lerpf(flow, rain, 1. - exp(-delta * (1.08 if rain > flow else .40)))
	if flow < .007 and rain < .007:
		reset_history()
		return
	visible = flow > .007
	_shader.set_shader_parameter(&"runoff", Vector4(seconds, flow, daylight, REACH[quality]))
	_shader.set_shader_parameter(&"wind", wind)
