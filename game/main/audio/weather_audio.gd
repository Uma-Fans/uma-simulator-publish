## One weather mix per world. The dedicated bus leaves music and the master
## level alone. Per-player gains allow the campus and race to fade separately.
extends Node

const Settings := preload("res://game/main/settings/game_settings.gd")
const Sounds := preload("res://game/main/audio/weather_sounds.gd")
const BUS := &"Weather"
const LIMITS := [10, 7, 4]
const DISTANCES := [20., 15., 10.]

var volume := Settings.DEFAULT_WEATHER_VOLUME:
	set(value):
		volume = clampf(value, 0., 1.)
		if volume <= .0:
			stop_thunder()
		_apply_gain()
var _sounds := Sounds.new()
var _bed: AudioStreamPlayer
var _buffer: AudioStreamGeneratorPlayback
var _voices: Array[AudioStreamPlayer3D] = []
var _levels: Array[float] = []
var _priorities: Array[bool] = []
var _pitch := RandomNumberGenerator.new()
var _listener := Vector3.ZERO
var _tier := 0
var _gain := .0
var _outside := 1.
var _indoor := .0
var _can_step := false
var _mix_enabled: bool
var _bearing := Vector2.ZERO
var _pan := .0


func thunder(direction: Vector2, distance: float) -> void:
	if not _mix_enabled or volume <= .0:
		return
	_bearing = direction
	_sounds.roll(distance)


func stop_thunder() -> void:
	if _sounds and _sounds.rolling():
		_sounds.stop_roll()
		# Drop any tail already queued in the generator on a seek.
		if _buffer:
			_buffer = null
			_bed.stop()


func reset_history() -> void:
	stop_thunder()
	for voice in _voices:
		voice.stop()


# Headless simulations may create and free a whole race between two mixer
# callbacks. Only audio checks opt into real-time streams in that mode.
func _init(mix_enabled := DisplayServer.get_name() != "headless") -> void:
	_mix_enabled = mix_enabled


func _ready() -> void:
	add_to_group(Settings.WEATHER_AUDIO_GROUP)


func _exit_tree() -> void:
	_buffer = null
	if _bed:
		_bed.stop()
	for voice in _voices:
		voice.stop()


static func _ensure_bus() -> void:
	if AudioServer.get_bus_index(BUS) == -1:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)


func _start() -> void:
	if not _bed:
		_ensure_bus()
		_bed = AudioStreamPlayer.new()
		var source := AudioStreamGenerator.new()
		source.mix_rate = Sounds.RATE
		source.buffer_length = .11
		_bed.stream = source
		_bed.bus = BUS
		add_child(_bed)
	_bed.volume_linear = volume * _gain
	_bed.play()
	_buffer = _bed.get_stream_playback()


func _apply_gain() -> void:
	if _bed:
		_bed.volume_linear = volume * _gain
	for i in _voices.size():
		_voices[i].volume_linear = volume * _gain * _levels[i]


func update_weather(controller, delta: float) -> void:
	if not _mix_enabled:
		return
	var listening: bool = controller.active and is_instance_valid(controller.camera)
	_can_step = listening and controller.playing
	var gain := move_toward(_gain, 1. if controller.active else .0, delta * 6.)
	if gain != _gain:
		_gain = gain
		_apply_gain()
	_tier = controller.quality
	if listening:
		_listener = controller.camera.global_position
	# Ground contacts can continue on a wet track after the sky clears.
	if _gain == .0 or volume == .0 or controller.cloud + controller.rain + controller.snow < .001:
		_sounds.stop_roll()
		if _buffer:
			_buffer = null
			_bed.stop()
		return
	var indoor: float = controller.indoor_at(_listener)
	var outside: float = minf(1. - indoor, controller.exposure_at(_listener))
	var fraction := 1. - exp(-delta * 8.)
	_indoor = lerpf(_indoor, indoor, fraction)
	_outside = lerpf(_outside, outside, fraction)
	# Pan in camera space, also on frames between mixer callbacks.
	var right: Vector3 = controller.camera.global_basis.x if listening else Vector3.RIGHT
	var lateral := Vector2(right.x, right.z)
	var wind: Vector2 = controller.wind
	_pan = lerpf(_pan, lateral.dot(wind.normalized()), 1. - exp(-delta * 18.))
	if not _buffer:
		_start()
	var count := _buffer.get_frames_available()
	if count > 0:
		_buffer.push_buffer(_sounds.ambient(count, controller.rain, clampf(wind.length() / 5., .0, 1.),
				_outside, _indoor, _pan, lateral.dot(_bearing), controller.playing))


func contact(point: Vector3, wetness: float, snow: float, speed: float, dirt: bool, priority := false) -> void:
	if not _can_step or volume <= .0 or speed <= .0 or maxf(wetness, snow) < .045:
		return
	var distance := point.distance_to(_listener)
	var radius: float = DISTANCES[_tier]
	if distance >= radius:
		return
	var slot := _slot(distance, priority)
	if slot < 0:
		return
	var voice := _voices[slot]
	var surface := Sounds.Surface.WATER
	if snow > .1:
		surface = Sounds.Surface.SNOW
	elif dirt:
		surface = Sounds.Surface.MUD
	elif wetness < .25:
		surface = Sounds.Surface.DAMP
	elif wetness < .63:
		surface = Sounds.Surface.FILM
	_priorities[slot] = priority
	_levels[slot] = (.26 + .39 * smoothstep(.0, 18., speed)) * lerpf(.18, 1., smoothstep(.05, .85, maxf(wetness, snow)))
	voice.stream = _sounds.footstep(surface)
	voice.max_distance = radius
	voice.global_position = point
	voice.pitch_scale = _pitch.randf_range(.89, 1.13)
	voice.volume_linear = volume * _gain * _levels[slot]
	voice.play()


# Follow cameras can be closer to a rival than to the controlled runner.
# Protect the runner's impact through its short decay.
func _slot(distance: float, priority: bool) -> int:
	var farthest := -1.0 if priority else distance + 1.0
	var slot := -1
	for i in mini(_voices.size(), LIMITS[_tier]):
		var voice := _voices[i]
		if not voice.playing:
			return i
		if _priorities[i]:
			continue
		var other := _listener.distance_to(voice.global_position)
		if other > farthest:
			farthest = other
			slot = i
	if _voices.size() < LIMITS[_tier]:
		_ensure_bus()
		var voice := AudioStreamPlayer3D.new()
		voice.unit_size = 3.0
		voice.max_db = .0
		voice.bus = BUS
		add_child(voice)
		_voices.append(voice)
		_levels.append(.0)
		_priorities.append(false)
		return _voices.size() - 1
	return slot
