## Bind the surfaces of one world. No weather uniforms are global, even when a
## race and the campus below it both have the same imported academy meshes.
extends RefCounted

const SolarCycle := preload("res://game/main/rendering/solar_cycle.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const RoofRunoff := preload("res://game/main/rendering/weather/roof_runoff.gd")
const FLAG := preload("res://game/main/racing/shaders/flag.gdshader")
const SKY_INTERVAL := .125

var rain_seconds := 0.

var _cycle: SolarCycle
var _surfaces: Array[ShaderMaterial] = []
var _flag: ShaderMaterial
var _env: Environment
var _sun: DirectionalLight3D
var _runoff: RoofRunoff
var _checked_eaves := false
var _elapsed := 0.
var _precipitation := Vector4.INF
var _ground := Vector4.INF
var _wind := Vector2.INF
var _roof: Texture2D
var _frame := Vector3.ZERO
var _tier := -1
var _indoors := false
var _room_mix := -1.


func reset_history() -> void:
	rain_seconds = 0.
	_room_mix = -1.
	_elapsed = SKY_INTERVAL
	if _runoff:
		_runoff.reset_history()


func bind_campus(cycle: SolarCycle, controller) -> void:
	_cycle = cycle
	_env = cycle.weather_environment()
	_surfaces = cycle.weather_surfaces()
	update_weather(controller, 0.)


func bind_race(world, controller) -> void:
	_env = world.weather_environment
	_sun = world.weather_sun
	_env.sky.sky_material = _env.sky.sky_material.duplicate()
	if controller.cloud > 0.:
		_env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	# AcademyKit installs material overrides for props. The track and the
	# flag cloth are created by this particular course, directly on the mesh.
	for part in world.arena.get_children():
		if part is MeshInstance3D and part.mesh:
			for i in part.mesh.get_surface_count():
				_register(part.get_active_material(i))
		elif part is MultiMeshInstance3D and part.multimesh:
			if part.material_override:
				_register(part.material_override)
			elif part.multimesh.mesh:
				_register(part.multimesh.mesh.surface_get_material(0))
	update_weather(controller, 0.)


func _register(material: Material) -> void:
	if material is ShaderMaterial:
		if material.shader == FLAG:
			_flag = material
		elif material not in _surfaces and material.get_shader_parameter("finishes") != null:
			_surfaces.append(material)


func update_weather(controller, delta: float) -> void:
	var precipitation := Vector4(controller.rain, controller.snow, controller.cloud, controller.mud)
	var ground := Vector4(controller.wetness, controller.pools, controller.cover, controller.shade_cover)
	var wind: Vector2 = controller.wind
	var tier: int = controller.quality
	var changed := precipitation != _precipitation or ground != _ground or wind != _wind or tier != _tier
	var new_map: bool = not _cycle and (_roof != controller.roof_height or _frame != controller.map_frame)
	var falling := precipitation.x > .001
	if falling or (_runoff and _runoff.flow > 0.):
		_advance_rain(controller, delta)
	# Limit radiance map refreshes even at high frame rates.
	_elapsed += delta
	if _tier < 0 or _elapsed >= SKY_INTERVAL or (precipitation.z == 0.) != (_precipitation.z == 0.):
		# Windows and the indoor pool already have their own reflections.
		# Hysteresis across the doorway keeps the full-screen pass stable.
		var room := 0.
		if _cycle and controller.camera and (precipitation.z > 0. or ground.y > .04):
			room = _cycle.rooms.at(controller.camera.global_position, true)
		var inside := room > (.3 if _indoors else .84)
		if inside != _indoors:
			_indoors = inside
			changed = true
		if precipitation.z > 0. or (_tier >= 0 and _precipitation.z > 0.):
			# Match the doorway transition in the weather mixer. The sky
			# updates less frequently so use the full elapsed interval.
			if _room_mix < 0. or absf(_room_mix-room) < .003:
				_room_mix = room
			else:
				_room_mix = lerpf(_room_mix, room, 1. - exp(-8.*_elapsed))
			var air := Vector3(precipitation.x, precipitation.y, precipitation.z)
			_update_sky(air, _room_mix, controller.state.cloud_offset)
		_elapsed = 0.
	var ticking: bool = falling and controller.active and controller.playing
	if not changed and not new_map and not ticking:
		return
	if new_map:
		_roof = controller.roof_height
		_frame = controller.map_frame
	for material in _surfaces:
		if falling:
			material.set_shader_parameter(&"rain_seconds", rain_seconds)
		if new_map:
			material.set_shader_parameter(&"roof_height", _roof)
			material.set_shader_parameter(&"map_frame", _frame)
		if ground != _ground:
			material.set_shader_parameter(&"weather_ground", ground)
		if precipitation != _precipitation:
			material.set_shader_parameter(&"weather_air", precipitation)
		if wind != _wind:
			material.set_shader_parameter(&"weather_wind", wind)
		if tier != _tier:
			material.set_shader_parameter(&"weather_tier", tier)
	if _flag and wind != _wind:
		_flag.set_shader_parameter(&"weather_wind", wind)
	# Only High spends screen-space reflection rays on standing water.
	# Other presets keep the sky, local captures and specular lights.
	var reflections := Settings.memory_tier != Settings.MemoryTier.EXPERIMENTAL and tier == 0 \
			and not _indoors and ground.y > (.04 if _env.ssr_enabled else .08)
	if _env.ssr_enabled != reflections:
		_env.ssr_max_steps = 22
		_env.ssr_enabled = reflections
	_ground = ground
	_precipitation = precipitation
	_wind = wind
	_tier = tier


# One clock for visible drops, their rings, window trails and runoff.
func _advance_rain(controller, delta: float) -> void:
	if not controller.active:
		if _runoff:
			_runoff.visible = false
		return
	if not controller.playing:
		return
	rain_seconds += delta
	if not _checked_eaves and controller.camera and DisplayServer.get_name() != "headless":
		_checked_eaves = true
		var sites: PackedVector3Array = controller.runoff_sites()
		if not sites.is_empty():
			_runoff = RoofRunoff.new(sites, controller.is_race)
			controller.add_child(_runoff)
	if _runoff:
		var daylight := 1. - _cycle.twilight if _cycle else 1.
		_runoff.advance(controller.rain, rain_seconds, controller.surface_delta,
				controller.wind, daylight, controller.quality)


func _update_sky(air: Vector3, room: float, offset: Vector2) -> void:
	if _cycle:
		_cycle.set_weather(air, offset, room)
		return
	var sky := _env.sky.sky_material as ShaderMaterial
	sky.set_shader_parameter(&"weather_sky", air)
	sky.set_shader_parameter(&"cloud_offset", offset)
	# Races use the 14:00 reference, independent of the campus clock.
	_sun.light_energy = 3.2 * 1.48 / PI * (1. - .77 * air.z)
	_sun.light_color = Color(1., .932, .824).lerp(Color(.88, .93, 1.), air.z).linear_to_srgb()
	_sun.light_angular_distance = lerpf(.66, 2.8, air.z)
	_env.fog_density = .00053 + SolarCycle.storm_density(air)
	_env.fog_light_color = Color(.76, .82, .91).lerp(Color(.69, .76, .84), air.x)
	_env.fog_aerial_perspective = .41 + .28 * air.z
	_env.ambient_light_energy = .21 + .06 * air.z
