## Keep the school sky, direct light, probe field and captured reflections
## in the same time of day. The separate race world owns its own weather.
extends RefCounted

const CampusLamps := preload("res://game/main/rendering/campus_lamps.gd")
const InteriorLight := preload("res://game/main/rendering/interior_light.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const NIGHT := Color(.128, .16, .215)
const TWILIGHT := Color(.48, .315, .315)

var lamps := CampusLamps.new()
var rooms := InteriorLight.new()
var sun: DirectionalLight3D
var tint := Color.WHITE
var twilight := 0.
var _env: Environment
var _sky: ShaderMaterial
var _materials: Array[ShaderMaterial] = []
var _baked_direction: Vector3
var _day_color: Color
var _day_energy: float
var _day_contrast: float
var _last_minute := -1.0
var _ssao: bool
var _range := 32.
var _baked := 1.
var _weather := Vector3.ZERO
var _indoors := 0.
var _haze := Vector4.INF
var _sun_width: float


func install(campus: Node3D, environment: Environment) -> void:
	CampusLamps.configure_shadows(campus.get_viewport())
	_env = environment
	var limited := Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL
	# Keep the authored surface and contact shading. Avoid allocating the
	# screen-space pass and its auxiliary buffers on the smallest profile.
	_ssao = _env.ssao_enabled and not limited
	_day_contrast = _env.tonemap_agx_contrast
	_env.sky = _env.sky.duplicate()
	_env.sky.radiance_size = Sky.RADIANCE_SIZE_64 if limited else Sky.RADIANCE_SIZE_128
	_env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	_sky = _env.sky.sky_material.duplicate()
	_env.sky.sky_material = _sky
	var names: PackedStringArray = campus.get_meta("material_names")
	var rows := Vector4i(names.find("Lantern • milk glass"), names.find("Avenue • Lantern • warm glass"),
			names.find("Athletics • Stadium reflectors"), names.find("Tower • reflectors"))
	var meshes := {}
	for part in campus.get_children():
		if part is DirectionalLight3D:
			sun = part
			_day_color = sun.light_color
			_day_energy = sun.light_energy
			_sun_width = sun.light_angular_distance
			_baked_direction = sun.basis.z.normalized()
			sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		elif part is SpotLight3D or part is OmniLight3D:
			lamps.register_light(part)
		elif part is MeshInstance3D and part.mesh:
			lamps.register(part, rows.x)
			meshes[part.mesh] = true
		elif part is MultiMeshInstance3D and part.multimesh:
			meshes[part.multimesh.mesh] = true
	# The same few materials cover thousands of meshes, including doors,
	# animated water, tree crowns and the instanced ground cover.
	for mesh: Mesh in meshes:
		for index in mesh.get_surface_count():
			var material := mesh.surface_get_material(index) as ShaderMaterial
			if material and material not in _materials and material.get_shader_parameter("sun_slope") != null:
				_materials.append(material)
				material.set_shader_parameter("lamp_rows", rows)
				material.set_shader_parameter("lit_rooms", rooms.texture)
	apply_quality(0, 0, 0)


func weather_environment() -> Environment:
	return _env


func weather_surfaces() -> Array[ShaderMaterial]:
	return _materials


static func storm_density(air: Vector3) -> float:
	# Keep nearby white rails clear against a snow-covered track.
	return .00065 * air.z + .0027 * air.x + .00375 * air.y


func set_weather(air: Vector3, offset: Vector2, indoors: float) -> void:
	_sky.set_shader_parameter(&"weather_sky", air)
	_sky.set_shader_parameter(&"cloud_offset", offset)
	if _weather != air or _indoors != indoors:
		_weather = air
		_indoors = indoors
		# Changes from Settings also apply when the academy clock is paused.
		_last_minute = -1.


func apply_quality(detail: int, lighting: int, shadows: int) -> void:
	_env.ssao_enabled = _ssao and detail != 2
	lamps.set_quality(lighting)
	_range = [32., 28., 24.][shadows]
	sun.directional_shadow_max_distance = lerpf(_range, 16., _baked)
	for material in _materials:
		if material.shader == CampusLamps.FOLIAGE or material.shader == CampusLamps.WATER:
			material.set_shader_parameter("detail_tier", detail)
		material.set_shader_parameter("shadow_range", sun.directional_shadow_max_distance)


func update(minutes: float) -> void:
	# At normal speed, eight sky updates per second are enough to follow
	# the sun without continuously invalidating the sky's reflection map.
	if absf(minutes - _last_minute) < .125:
		return
	_last_minute = minutes
	# Register the arc to the original southwest light at 14:00. East is
	# +X, south is +Z. The moon takes the other half of the same orbit.
	var angle := (minutes - 14.0 * 60.0) * TAU / 1440.0 - asin(_baked_direction.x)
	var meridian := Vector3(0, _baked_direction.y, _baked_direction.z).normalized()
	var solar := meridian * cos(angle) + Vector3.LEFT * sin(angle)
	var altitude := solar.y
	var daylight := smoothstep(-.26, .46, altitude)
	var warmth := smoothstep(-.26, .02, altitude) * (1.0 - smoothstep(.02, .52, altitude))
	var night := 1.0 - smoothstep(-.18, .16, altitude)
	twilight = 1. - smoothstep(-.14, .52, altitude)
	tint = NIGHT.lerp(Color.WHITE, daylight).lerp(TWILIGHT, warmth * .6)
	var clouds := _weather.z
	tint = tint.lerp(Color(.80, .89, 1.) * tint.v, .62 * clouds)
	_sky.set_shader_parameter("solar_direction", solar)
	_sky.set_shader_parameter("sky_weights", Vector3(smoothstep(.01, .48, altitude),
			smoothstep(-.33, .12, altitude), 1.0 - smoothstep(-.29, -.03, altitude)))
	_env.ambient_light_color = Color("b6c9e8").lerp(Color(.89, .93, 1.0), daylight).lerp(Color("ffd3bd"), warmth)
	_env.ambient_light_energy = lerpf(.082, .21, daylight)
	_env.fog_light_color = Color("657ea5").lerp(Color(.76, .82, .91), daylight).lerp(Color("ffb492"), warmth)
	_env.fog_light_energy = lerpf(.38, 1.12, daylight)
	_env.fog_density = lerpf(.00053, .00084, twilight)
	_env.fog_aerial_perspective = lerpf(.41, .54, twilight)
	_env.tonemap_agx_contrast = lerpf(_day_contrast, 1.42, night)
	_env.glow_enabled = night > 0.0
	_env.glow_intensity = night * .26
	_env.glow_hdr_threshold = 1.5
	_env.glow_hdr_scale = 1.2
	_env.glow_bloom = 0.
	lamps.illuminate(night, twilight)
	var key := solar if altitude >= 0 else -solar
	sun.basis = Basis.looking_at(-key)
	if altitude >= 0:
		sun.light_color = _day_color.lerp(Color("ff965c"), warmth)
		sun.light_energy = _day_energy * smoothstep(0, .14, altitude) * lerpf(.46, 1.0, smoothstep(.12, .68, altitude))
	else:
		sun.light_color = Color("bad1f5")
		sun.light_energy = .096 * smoothstep(0, .36, -altitude)
	# Attenuate the direct beam, then replace some of it with diffuse light.
	# Start from this minute's solar solution to avoid compounding the haze.
	sun.light_angular_distance = lerpf(_sun_width, 2.8, clouds)
	if clouds > 0.:
		sun.light_energy *= 1. - .77 * clouds
		sun.light_color = sun.light_color.lerp(Color(.88, .93, 1.), .65 * clouds)
		_env.ambient_light_energy += .06 * clouds * daylight
		# Fade the storm haze at entrances. Distant opaque scenery restores
		# the outdoor part along the sightline beyond the glass.
		_env.fog_density += storm_density(_weather) * (1. - .87 * _indoors)
		_env.fog_light_color = _env.fog_light_color.lerp(Color(.69, .76, .84), daylight * _weather.x)
		_env.fog_aerial_perspective += .28 * clouds
	# The directional height maps only match the original afternoon sun.
	# Expand the live shadow range as it leaves the baked direction.
	_baked = smoothstep(.984, .9999, solar.dot(_baked_direction))
	sun.directional_shadow_max_distance = lerpf(_range, 16.0, _baked)
	var haze := Vector4.ZERO
	if _indoors > 0. and clouds > 0.:
		var mist := _env.fog_light_color.srgb_to_linear() * _env.fog_light_energy
		haze = Vector4(mist.r, mist.g, mist.b, storm_density(_weather)*.87*_indoors)
	var lighting := Vector4(tint.r, tint.g, tint.b, night)
	for material in _materials:
		if _haze != haze:
			material.set_shader_parameter(&"outdoor_haze", haze)
		material.set_shader_parameter("campus_light", lighting)
		material.set_shader_parameter("baked_sun", _baked)
		material.set_shader_parameter("shadow_range", sun.directional_shadow_max_distance)
	_haze = haze
