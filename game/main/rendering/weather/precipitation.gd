extends GPUParticles3D

const Shelter := preload("res://game/main/rendering/weather/shelter.gd")
const MOTION := preload("res://game/main/rendering/weather/precipitation.gdshader")
const DRAW := preload("res://game/main/rendering/weather/precipitation_draw.gdshader")
const COUNTS := [14500, 9800, 5900]
const CONTACT_SIDE := 22
const SNOW_SPAN := [34., 29., 24.]
# Concentrate smaller drops in the visible volume. Fog carries the distance.
const RAIN_SPAN := [23., 20., 17.]

var _motion := ShaderMaterial.new()
var _draw := ShaderMaterial.new()
var _flakes: bool
var _quality := -1
var _last_eye := Vector3.INF
var _speed := Vector3.ZERO


func _init(flakes: bool, shelter: Shelter) -> void:
	_flakes = flakes
	name = "Flakes" if flakes else "Rain"
	local_coords = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ignore_occlusion_culling = true
	fixed_fps = 0
	lifetime = 3600.
	explosiveness = 1.
	use_fixed_seed = true
	seed = 2143 if flakes else 875
	_motion.shader = MOTION
	_draw.shader = DRAW
	_motion.set_shader_parameter(&"flakes", flakes)
	_draw.set_shader_parameter(&"flakes", flakes)
	_motion.set_shader_parameter(&"heights", shelter.height)
	_motion.set_shader_parameter(&"map_frame", shelter.frame)
	_motion.set_shader_parameter(&"campus", shelter.rooms != null)
	_motion.set_shader_parameter(&"contact_side", CONTACT_SIDE)
	_motion.set_shader_parameter(&"grass_course", shelter.grass_course)
	if shelter.rooms:
		_motion.set_shader_parameter(&"rooms", shelter.rooms.texture)
	process_material = _motion
	var quad := QuadMesh.new()
	quad.material = _draw
	draw_pass_1 = quad


func reset_history() -> void:
	_last_eye = Vector3.INF
	_speed = Vector3.ZERO


func follow(eye: Vector3, wind: Vector2, strength: float, daylight: float, quality: int, delta: float,
		rain_seconds := 0., wetness := 0., pools := 0.) -> void:
	if _quality != quality:
		_quality = quality
		amount = COUNTS[quality]
		var width: float = SNOW_SPAN[quality] if _flakes else RAIN_SPAN[quality]
		# Keep the background rain density after reserving the nearby
		# contacts. Trim the hidden top of the volume on smaller presets.
		var height := 16. if _flakes else 16. * (1. - float(CONTACT_SIDE * CONTACT_SIDE) / amount)
		var span := Vector3(width, height, width)
		visibility_aabb = AABB(-span, 2. * span)
		_motion.set_shader_parameter(&"span", span)
		_last_eye = Vector3.INF
	global_position = eye
	if _last_eye.distance_squared_to(eye) > 36.:
		_speed = Vector3.ZERO
		restart(true)
	elif delta > 0.:
		_speed = _speed.lerp(((eye - _last_eye) / delta).limit_length(32.), 1. - exp(-14. * delta))
	_last_eye = eye
	_motion.set_shader_parameter(&"wind", wind)
	_motion.set_shader_parameter(&"intensity", strength)
	if not _flakes:
		_motion.set_shader_parameter(&"contact_state", Vector3(rain_seconds, wetness, pools))
	var view := get_viewport()
	_draw.set_shader_parameter(&"temporal", view.use_taa or view.scaling_3d_mode == Viewport.SCALING_3D_MODE_FSR2)
	_draw.set_shader_parameter(&"wind", wind)
	_draw.set_shader_parameter(&"observer_speed", _speed)
	_draw.set_shader_parameter(&"daylight", daylight)
