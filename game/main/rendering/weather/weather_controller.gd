## One instance in each world. The renderer and mixer can read the weather,
## but cannot change the game clock, move a runner or submit a race input.
extends Node3D

const Settings := preload("res://game/main/settings/game_settings.gd")
const WeatherState := preload("res://game/main/rendering/weather/weather_state.gd")
const Shelter := preload("res://game/main/rendering/weather/shelter.gd")
const Precipitation := preload("res://game/main/rendering/weather/precipitation.gd")
const Materials := preload("res://game/main/rendering/weather/weather_materials.gd")
const WeatherAudio := preload("res://game/main/audio/weather_audio.gd")
const RunnerWeather := preload("res://game/main/rendering/weather/runners/runner_weather.gd")
const RaceConstants := preload("res://game/main/apis/race/RaceConstants.gd")
const Event := preload("res://game/main/apis/race/models/Weather.gd").Value

var state := WeatherState.new()
var camera: Camera3D
var is_race := false
var active := true
var playing := true
var quality := 0
var surface_delta := 0.
var lightning := true
var rain: float:
	get: return state.rain
var snow: float:
	get: return state.snow
var cloud: float:
	get: return state.cloud
var wetness: float:
	get: return state.wetness
var mud: float:
	get: return state.mud
var pools: float:
	get: return state.pools
var cover: float:
	get: return state.cover
var shade_cover: float:
	get: return state.shade_cover
var wind: Vector2:
	get: return state.wind
var roof_height: Texture2D:
	get: return _shelter.height
var map_frame: Vector3:
	get: return _shelter.frame

var _shelter := Shelter.new()
var _materials := Materials.new()
var _runners := RunnerWeather.new()
var _audio := WeatherAudio.new()
var _rain: Precipitation
var _snow: Precipitation
var _race_tick := -1.
var _storm_sky: ShaderMaterial
var _last_glow := Vector3.ZERO
var _was_active := true


func _ready() -> void:
	add_child(_audio)
	add_child(_runners)


func apply_weather(settings: Settings) -> void:
	quality = settings.quality
	_audio.volume = settings.weather_volume
	lightning = settings.lightning
	if not is_race:
		state.mode = settings.campus_weather


func bind_campus(cycle, player) -> void:
	add_to_group(Settings.WEATHER_GROUP)
	apply_weather(player.orbit.settings)
	state.start_campus(state.mode)
	_shelter.campus(cycle.weather_surfaces(), cycle.rooms)
	_materials.bind_campus(cycle, self)
	_storm_sky = cycle.weather_environment().sky.sky_material
	_runners.bind_campus(player)


func bind_race(world, event: Event, condition: String) -> void:
	is_race = true
	camera = world.camera
	apply_weather(world.settings)
	state.start_race(event, condition)
	if rain + snow + wetness > 0.:
		_shelter.race(world.line, world.arena)
	_materials.bind_race(world, self)
	_storm_sky = world.weather_environment.sky.sky_material
	_runners.bind_race(world.marks, world.controlled, world.actors.get(world.controlled))
	_runners.update_weather(self, 0.)


func start_attempt(attempt: String) -> void:
	reset_history()
	_race_tick = -1.
	state.start_attempt(attempt)


func reset_history() -> void:
	_runners.reset_contacts()
	_materials.reset_history()
	if _rain:
		_rain.reset_history()
	state.storm.clear_cues()
	_audio.reset_history()
	surface_delta = 0.
	_light_clouds()


func display_race(tick: float) -> void:
	if not playing or not active:
		surface_delta = 0.
		return
	tick = clampf(tick, 0., RaceConstants.MAX_TICKS)
	var jumped := tick < _race_tick or tick > _race_tick + RaceConstants.TICK_RATE
	if jumped:
		reset_history()
	var continuous := _race_tick >= 0. and not jumped
	surface_delta = (tick - _race_tick) / RaceConstants.TICK_RATE if continuous else 0.
	_race_tick = tick
	state.sample_race(tick / RaceConstants.TICK_RATE, continuous)


func _light_clouds() -> void:
	var level := state.storm.flash if lightning and active and playing else 0.
	var bearing := state.storm.direction
	var glow := Vector3(bearing.x, bearing.y, snappedf(level, .04)) if level > .02 else Vector3.ZERO
	if glow != _last_glow and _storm_sky:
		_storm_sky.set_shader_parameter(&"storm_glow", glow)
		_last_glow = glow


func exposure_at(point: Vector3) -> float:
	return _shelter.exposure(point)


func indoor_at(point: Vector3) -> float:
	return _shelter.rooms.at(point, true) if _shelter.rooms else 0.


func runoff_sites() -> PackedVector3Array:
	return _shelter.runoff_sites()


func contact(point: Vector3, water: float, powder: float, speed: float, dirt: bool, priority := false) -> void:
	_audio.contact(point, water, powder, speed, dirt, priority)


func present(delta: float, daylight: float) -> void:
	if _was_active and not active:
		state.storm.clear_cues()
		_audio.stop_thunder()
	_was_active = active
	_light_clouds()
	if state.storm.thunder and playing:
		_audio.thunder(state.storm.direction, state.storm.distance)
		state.storm.thunder = false
	_audio.update_weather(self, delta)
	_runners.update_weather(self, delta)
	_materials.update_weather(self, delta if active else 0.)
	if not camera or not roof_height or DisplayServer.get_name() == "headless":
		return
	_rain = _layer(_rain, false, rain, daylight, delta)
	_snow = _layer(_snow, true, snow, daylight, delta)


func _layer(node: Precipitation, flakes: bool, strength: float, daylight: float, delta: float) -> Precipitation:
	if strength <= .001 or not active:
		if node:
			node.queue_free()
		return null
	if not node:
		node = Precipitation.new(flakes, _shelter)
		add_child(node)
	node.speed_scale = 1. if playing else 0.
	node.follow(camera.global_position, wind, strength, daylight, quality, delta,
			_materials.rain_seconds, wetness, pools)
	return node
