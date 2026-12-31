## Real-time Godot mixer, no campus assets needed. Use the normal audio driver
## to listen or --headless for bus, waveform and contact checks.
extends "res://tools/walk/walk_driver.gd"

const WeatherAudio := preload("res://game/main/audio/weather_audio.gd")
const Sounds := WeatherAudio.Sounds
const Settings := WeatherAudio.Settings

class Conditions:
	var active := true
	var playing := true
	var camera := Camera3D.new()
	var quality := 0
	var rain := .0
	var snow := .0
	var cloud := .0
	var wind := Vector2.ZERO
	var indoor := .0
	var outside := 1.

	func exposure_at(_point: Vector3) -> float:
		return outside

	func indoor_at(_point: Vector3) -> float:
		return indoor


var weather := WeatherAudio.new(true)
var state := Conditions.new()


func _run() -> void:
	var master := AudioServer.get_bus_volume_db(0)
	root.add_child(state.camera)
	root.add_child(weather)
	weather.update_weather(state, .3)
	_check(not weather._bed and weather._voices.is_empty(), "Dry weather has no mixer voices")
	_waveforms()
	state.rain = .94
	state.cloud = 1.
	state.wind = Vector2(2., 1.)
	weather.update_weather(state, .02)
	var bus := AudioServer.get_bus_index(WeatherAudio.BUS)
	_check(bus > 0 and weather._bed.bus == WeatherAudio.BUS, "Rain uses a separate effects bus")
	var tap := AudioEffectCapture.new()
	tap.buffer_length = .75
	AudioServer.add_bus_effect(bus, tap)
	await _mix(.42)
	var outside := _rms(tap)
	_check(outside > .005, "Rain comes through the Godot mixer")
	state.outside = .0
	await _mix(.45)
	var arcade := _rms(tap)
	_check(weather._outside < .05 and weather._indoor < .05 and arcade > .005,
			"Arcade shelter keeps overhead patter audible")
	state.indoor = 1.
	await _mix(.5)
	tap.clear_buffer()
	await _mix(.3)
	var room := _rms(tap)
	_check(weather._indoor > .95 and room < outside * .60, "Enclosed room softens the rain")
	weather.volume = .0
	# The dummy driver can process a full 4096-frame block per callback.
	await _mix(.32)
	tap.clear_buffer()
	await _mix(.10)
	_check(not weather._bed.playing and _rms(tap) < .0001, "Weather mute stops the rain stream")
	weather.volume = Settings.DEFAULT_WEATHER_VOLUME
	await _mix(.22)
	_check(weather._bed.playing and _rms(tap) > .001, "Restoring volume restarts current weather")
	state.indoor = .0
	state.outside = 1.
	await _mix(.52)
	tap.clear_buffer()
	weather.thunder(Vector2.RIGHT, 686.)
	await _mix(.54)
	_check(_rms(tap) > outside * 1.10 and weather._sounds.rolling(), "Thunder reaches the weather mixer above rain")
	weather.reset_history()
	_check(not weather._sounds.rolling() and not weather._buffer, "Seek cuts the delayed rumble and queued sound")
	weather.volume = 0.
	weather.thunder(Vector2.RIGHT, 686.)
	_check(not weather._sounds.rolling(), "Muted weather cannot queue thunder")
	weather.volume = Settings.DEFAULT_WEATHER_VOLUME
	await _mix(.12)
	state.active = false
	await _mix(.32)
	_check(not weather._bed.playing and weather._gain == .0, "Inactive world fades out")
	weather.contact(Vector3.FORWARD, 1., .0, 3., false)
	_check(weather._voices.is_empty(), "Inactive world stays silent")
	state.active = true
	state.rain = .0
	state.snow = 1.
	state.indoor = .0
	state.outside = 1.
	state.quality = Settings.Quality.PERFORMANCE
	await _mix(.42)
	tap.clear_buffer()
	await _mix(.24)
	var wind := _rms(tap)
	_check(wind > 0. and wind < outside, "Wind during snow is quieter than rain")
	state.cloud = .0
	state.snow = .0
	state.wind = Vector2.ZERO
	await _mix(.16)
	_check(not weather._bed.playing, "No lingering rain after clearing")
	_contacts()
	tap.clear_buffer()
	await _mix(.19)
	var contacts := _rms(tap)
	_check(contacts > .001, "Shoe contacts reach the weather bus on clear, wet ground")
	var settings := Settings.new()
	settings.music_muted = true
	settings.apply_music(root)
	_check(is_equal_approx(weather.volume, Settings.DEFAULT_WEATHER_VOLUME), "Music mute leaves weather audible")
	settings.weather_volume = .0
	settings.apply_weather_volume(root)
	weather.contact(Vector3.FORWARD, 1., .0, 20., true)
	_check(weather._voices.all(func(item: AudioStreamPlayer3D) -> bool: return is_zero_approx(item.volume_linear)),
			"Weather volume silences existing and new shoe contacts")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(0), master), "Master level unchanged")
	AudioServer.remove_bus_effect(bus, AudioServer.get_bus_effect_count(bus) - 1)
	weather.queue_free()
	await create_timer(.25).timeout
	print("Mixer RMS dBFS — rain %.1f, arcade %.1f, room %.1f, wind %.1f, steps %.1f" % [
			linear_to_db(outside), linear_to_db(arcade), linear_to_db(room), linear_to_db(wind), linear_to_db(contacts)])
	print("Weather audio: %d/%d checks passed" % [checks - failed, checks])
	quit(int(failed > 0))


func _mix(seconds: float) -> void:
	var end := Time.get_ticks_usec() + roundi(seconds * 1e6)
	while Time.get_ticks_usec() < end:
		await process_frame
		weather.update_weather(state, root.get_process_delta_time())


func _contacts() -> void:
	weather.contact(Vector3.FORWARD * 36., 1., .0, 21., false)
	weather.contact(Vector3.FORWARD, .0, .0, 21., false)
	_check(weather._voices.is_empty(), "Distant or dry footsteps add no effect")
	weather.contact(Vector3.RIGHT * 4., 1., .0, 9., false)
	weather.contact(Vector3.LEFT * 5., 1., .0, 12., true)
	weather.contact(Vector3.FORWARD * 6., .0, 1., 14., false)
	weather.contact(Vector3.BACK * 9., .0, 1., 19., false)
	_check(weather._voices.size() == 4 and weather._sounds._step_clips.size() == 3,
			"Independent water, dirt and snow clips at four locations")
	weather.contact(Vector3.FORWARD, .0, 1., 22., false)
	_check(weather._voices.size() == 4 and weather._voices.any(
			func(item: AudioStreamPlayer3D) -> bool: return item.global_position == Vector3.FORWARD),
			"Performance preset retains the closest contacts within its voice cap")
	var player_point := Vector3.FORWARD * 8.
	weather.contact(player_point, 1., .0, 17., false, true)
	weather.contact(Vector3.LEFT, 1., .0, 15., false)
	_check(weather._voices.size() == 4 and weather._voices.any(
			func(item: AudioStreamPlayer3D) -> bool: return item.global_position == player_point),
			"Nearby NPCs cannot interrupt the controlled runner's impact")


func _waveforms() -> void:
	var sounds := Sounds.new()
	sounds._noise.seed = 141
	for kind in Sounds.Surface.values():
		var clip := sounds.footstep(kind)
		var pcm := clip.data
		var peak := 0
		for i in range(0, pcm.size(), 2):
			peak = maxi(peak, absi(pcm.decode_s16(i)))
		_check(peak > 2000 and clip == sounds.footstep(kind), "Nonempty cached footstep %d" % kind)
	var peak := .0
	var difference := .0
	for sample: Vector2 in sounds.ambient(Sounds.RATE, 1., 1., .0, .0):
		peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
		difference += absf(sample.x - sample.y)
	_check(peak < 1. and difference > 10., "Stereo rain with headroom at maximum intensity")
	var gust := _channels(1., .0, false)
	var reversed := _channels(-1., .0, false)
	_check(gust.y > gust.x * 3. and reversed.x > reversed.y * 3., "Wind sweeps with the projected gust")
	var open := _channels(1., .0, true)
	var indoor := _channels(1., 1., true)
	_check(open.y > open.x * 3. and indoor.length() < open.length() * .25, "Thunder follows the cloud and softens indoors")


static func _channels(pan: float, room: float, thunder: bool) -> Vector2:
	var sounds := Sounds.new()
	sounds._noise.seed = 422
	if thunder:
		sounds.roll(686.)
	var channels := Vector2.ZERO
	for sample in sounds.ambient(8000, 0., 0. if thunder else 1., 1. - room, room, pan, pan):
		channels += sample * sample
	return channels


static func _rms(tap: AudioEffectCapture) -> float:
	var frames := tap.get_frames_available()
	if not frames:
		return .0
	var power := .0
	for sample in tap.get_buffer(frames):
		power += sample.length_squared()
	return sqrt(power / (frames * 2.))
