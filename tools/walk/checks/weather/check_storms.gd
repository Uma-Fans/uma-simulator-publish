## Deterministic attempt IDs for capture and replay, with no gameplay override.
extends "res://tools/walk/walk_driver.gd"

const Controller := preload("res://game/main/rendering/weather/weather_controller.gd")
const State := Controller.WeatherState
const Settings := Controller.Settings
const Rate := Controller.RaceConstants.TICK_RATE
const Mode := State.Mode
const Event := State.Event
const STORM := "0a1ea781-3942-4edc-9c8d-ecfaa05bb000"
const CALM := "0a1ea781-3942-4edc-9c8d-ecfaa05bb9a5"


func _run() -> void:
	_race()
	_campus()
	_replay()
	print("Storms: %d/%d checks passed" % [checks - failed, checks])
	quit(1 if failed else 0)


func _race() -> void:
	var wet := State.new()
	var quiet := State.new()
	wet.start_race(Event.RAINY, "Good", STORM)
	quiet.start_race(Event.RAINY, "Good", CALM)
	var times: Array[int] = []
	var ordinary := true
	var first := 0.
	var peak := 0.
	for tick in 65 * Rate:
		var t := float(tick) / Rate
		wet.sample_race(t)
		quiet.sample_race(t)
		if wet.storm.thunder:
			times.append(tick)
			wet.storm.thunder = false
		ordinary = ordinary and quiet.storm.strength == 0. and not quiet.storm.thunder
		if tick == 6 * Rate:
			first = wet.storm.strength
		if tick == 24 * Rate:
			peak = wet.storm.strength
			_check(wet.wind.length() > quiet.wind.length() and wet.rain > quiet.rain, "Coordinated gust and rain")
		if tick == 24 * Rate + 3:
			_check(wet.storm.flash > .99 and is_equal_approx(wet.storm.distance, 686.), "Distant flare at 24.2 s")
	_check(first == 0. and peak == 1. and wet.storm.strength == 0. and wet.rain > .6,
			"Quiet shower builds, peaks and returns to ordinary rain")
	_check(times.size() == 2 and times[0] == 26 * Rate, "Delayed thunder triggers once per strike")
	_check(ordinary and quiet.rain > .6, "Second rainy attempt stays calm")
	for event in [Event.SUNNY, Event.CLOUDY, Event.SNOWY]:
		quiet.start_race(event, "Heavy", STORM)
		quiet.sample_race(23.9)
		quiet.sample_race(24.2)
		_check(quiet.wetness > .8 and quiet.storm.strength == 0. and quiet.storm.flash == 0.,
				"No storm on wet ground without rain " + str(event))


func _campus() -> void:
	var manual := State.new()
	manual.campus_seed = STORM.hash()
	manual.start_campus(Mode.RAIN)
	manual.advance_campus(23.9, 1.)
	manual.advance_campus(.3, 1.)
	_check(manual.storm.flash > .99, "Selected rain can develop a storm")
	var cloud := manual.cloud_offset
	manual.advance_campus(0., 1.)
	_check(manual.storm.flash > .99 and not manual.storm.thunder and cloud == manual.cloud_offset,
			"Pause freezes pending cue, cloud drift and light")
	for i in 18:
		manual.advance_campus(.1, 1.)
	_check(manual.storm.thunder, "Pending thunder resumes on the same clock")
	manual.advance_campus(34., 1., true)
	manual.advance_campus(.05, 1.)
	_check(not manual.storm.thunder and manual.storm.flash == 0., "No burst after fast forward")
	manual.start_campus(Mode.RAIN)
	for i in 26:
		manual.advance_campus(1., 1., true)
	_check(not manual.storm.thunder and manual.storm.flash == 0., "Continuous 60x skips all cues")
	var forecast := State.new()
	forecast.campus_seed = STORM.hash()
	forecast.start_campus(Mode.AUTO)
	forecast.advance_campus(119., 1.)
	var strongest := 0.
	for i in 350:
		forecast.advance_campus(.1, 1.)
		strongest = maxf(strongest, forecast.storm.flash)
	_check(strongest > .9 and forecast.rain > .6, "Automatic forecast can develop the same storm")
	forecast.mode = Mode.SNOW
	forecast.advance_campus(.2, 1.)
	_check(not forecast.storm.thunder and forecast.storm.strength == 0., "Snow ends the rain spell")


func _replay() -> void:
	var world := Controller.new()
	root.add_child(world)
	world.is_race = true
	world.state.start_race(Event.RAINY, "Heavy")
	world.start_attempt(STORM)
	world._storm_sky = ShaderMaterial.new()
	world._storm_sky.shader = preload("res://game/main/rendering/shaders/summer.gdshader")
	world.playing = false
	world.display_race(0.)
	_check(world.state.storm.strength == 0. and world.surface_delta == 0., "Countdown is quiet")
	world.playing = true
	world.display_race(23.9 * Rate)
	world.display_race(24.2 * Rate)
	world._light_clouds()
	var cloud := world.state.cloud_offset
	var wind := world.wind
	_check(world._last_glow.z > .99 and is_equal_approx(world.surface_delta, .3), "Normal replay lights only its own sky")
	var settings := Settings.new()
	settings.lightning = false
	world.apply_weather(settings)
	world._light_clouds()
	_check(world._last_glow == Vector3.ZERO and world.state.storm.strength > .99,
			"Lightning off leaves the storm running")
	world.playing = false
	world.display_race(24.2 * Rate)
	_check(world.surface_delta == 0. and not world.state.storm.thunder, "Race pause holds the cue")
	world.playing = true
	world.display_race(25. * Rate)
	world.display_race(26. * Rate)
	_check(world.state.storm.thunder, "Lightning off keeps thunder")
	world.display_race(4. * Rate)
	world.display_race(24.2 * Rate)
	_check(world.state.storm.flash == 0. and not world.state.storm.thunder and world.surface_delta == 0.,
			"Rewind and seek clear old cues")
	_check(cloud.is_equal_approx(world.state.cloud_offset) and wind.is_equal_approx(world.wind),
			"Same attempt and fractional tick restore wind and cloud location")
	world.display_race(25. * Rate)
	world.display_race(26. * Rate)
	_check(not world.state.storm.thunder, "Skipping the flash also skips its echo")
	world.start_attempt(STORM)
	world.display_race(23.9 * Rate)
	world.display_race(24.2 * Rate)
	world.display_race(25.9 * Rate)
	world.display_race(26. * Rate)
	_check(not world.state.storm.thunder, "Seek between light and sound discards queued thunder")
	world.reset_history()
	world.free()
