## Two diffuse lobes approximate sky and ground bounce on runner models.
## The academy samples its probes. Detached courses use the open-air sample.
extends Node3D

const CHARACTER := 1 << 18
const OUTDOORS := Color(0.19, 0.175, 0.15, 0.96)

var sky: DirectionalLight3D
var ground: DirectionalLight3D


func install_fill() -> void:
	sky = _fill(Vector3(-48, 27, 0))
	ground = _fill(Vector3(31, -126, 0))


func bind_runner(model: Node3D) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part.layers |= CHARACTER


func _fill(angles: Vector3) -> DirectionalLight3D:
	var lamp := DirectionalLight3D.new()
	lamp.rotation_degrees = angles
	lamp.light_cull_mask = CHARACTER
	lamp.light_specular = 0.0
	lamp.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(lamp)
	return lamp


func set_fill(light: Color, day_tint: Color, daylight := 1.) -> void:
	var bounced := Color(light.r, light.g, light.b)
	# Forward+ decodes Light3D colours from sRGB. Put brightness in linear
	# energy, encode only the colour and retire the daytime lobes at night.
	var peak := maxf(day_tint.v, .001)
	var hue := Color(day_tint.r / peak, day_tint.g / peak, day_tint.b / peak)
	sky.light_color = ((Color(.54, .71, 1.) * light.a + bounced * .55) * hue).linear_to_srgb()
	sky.light_energy = .34 * peak * daylight
	ground.light_color = (bounced * hue).linear_to_srgb()
	ground.light_energy = .54 * peak * daylight
