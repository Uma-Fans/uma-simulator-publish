## Verify accumulation independently of the renderer, then check the actual
## packed campus, clock and settings wiring at 60 Hz.
extends "res://tools/walk/walk_driver.gd"

const Weather := preload("res://game/main/rendering/weather/weather_state.gd")
const Campus := preload("res://game/main/campus/weather.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const Mode := Settings.CampusWeather
const Event := Weather.Event


func _run() -> void:
	_forecast()
	_residue()
	_race()
	var game := _start_game()
	await _ticks(5)
	var system: Campus = game.get_node("Weather")
	var clock: Campus.Clock = game.get_node("Clock")
	var book := clock.book
	_check(system.roof_height != null, "Uses packed daylight map")
	_check(system.exposure_at(Vector3(-2.1, 1.2, -65)) > .95, "Open courtyard")
	_check(system.exposure_at(Vector3(19, 1, -80.5)) < .05, "Covered arcade")
	_check(system.exposure_at(Vector3(152.65, 1.74, -54)) < .05, "Pool glass roof")
	var greenhouse := Vector3(-44.19, 1.5, -25.522)
	_check(system.exposure_at(greenhouse) < .05 and system.indoor_at(greenhouse) > .95, "Glasshouse shelter")
	_check(system._light.cycle.rooms.at(greenhouse) == 0., "Unlit glasshouse stays unlit")
	_check(system.exposure_at(Vector3(19, 45, -80.5)) > .95, "Open above roof")
	system.state.shade_cover = .7
	var avenue := Vector3(0., .1, -25.)
	var field := Vector3(78., .1, -220.)
	_check(system.exposure_at(avenue) > .95 and system.exposure_at(field) > .95
			and system.snow_at(avenue) > system.snow_at(field), "Tracks follow shade during thaw")
	system.state.shade_cover = 0.
	var options := Settings.new()
	options.campus_weather = Mode.RAIN
	options.apply_campus(root)
	await _ticks(12)
	_check(system.rain > 0. and system.rain < .75, "Saved override ramps up")
	var elapsed := clock.elapsed_minutes
	clock.set_time(1439.96)
	_check(clock.elapsed_minutes == elapsed, "Changing time does not age weather")
	await _ticks(8)
	_check(clock.minutes < 1. and clock.elapsed_minutes > elapsed and system.rain < .8, "Midnight wraps once")
	_key(KEY_T, true)
	await _ticks(22)
	_key(KEY_T, false)
	await _ticks(2)
	_check(system.wetness > .75 and system.pools > .02, "Fast clock fills puddles")
	var water := system.wetness
	player.reset_position()
	_check(system.wetness == water, "Runner reset preserves water")
	for page in [book.State.SETTINGS, book.State.RACING, book.State.TITLE]:
		book.state = page
		await _ticks(2)
		var paused := clock.elapsed_minutes
		var stored := Vector2(system.wetness, system.rain)
		await _ticks(6)
		_check(clock.elapsed_minutes == paused and stored == Vector2(system.wetness, system.rain),
				"Off-campus clock is frozen %d" % page)
		_check(system.active == (page != book.State.RACING), "Only one race atmosphere")
	book.state = book.State.CAMPUS
	await _ticks(3)
	_check(system.active and system.playing and system.wetness >= water, "Return to previous campus")
	var resumed := clock.elapsed_minutes
	# Probe only the clock. No server-backed workout or partners are mounted.
	_key(KEY_T, true)
	book.state = book.State.WORKOUT
	clock._physics_process(1. / 60.)
	book.state = book.State.CAMPUS
	_key(KEY_T, false)
	_check(is_equal_approx(clock.elapsed_minutes - resumed, 1. / 60.), "Workout uses normal time")
	print("Weather: %d/%d passed" % [checks - failed, checks])
	quit(int(failed > 0))


func _forecast() -> void:
	var state := Weather.new()
	state.start_campus(Mode.AUTO)
	_check(state.cloud == 0. and state.wetness == 0., "Clear afternoon")
	state.advance_campus(108., 1.)
	_check(state.cloud > .5 and state.rain == 0., "Clouds lead rain")
	state.mode = Mode.CLEAR
	state.advance_campus(49., 1.)
	_check(state.cloud == 0. and state.wetness == 0., "Override blocks rain")
	state.mode = Mode.AUTO
	state.advance_campus(28., 1.)
	_check(state.rain > .5 and state.mud > 0., "Auto resumes current front")
	state.advance_campus(390., 0.)
	_check(state.snow > .5 and state.cover > .5, "Automatic cold front")


func _residue() -> void:
	var state := Weather.new()
	state.start_campus(Mode.CLEAR)
	state.mode = Mode.RAIN
	state.advance_campus(3., 1.)
	_check(state.wetness > 0. and state.pools == 0., "Damp before puddles")
	state.advance_campus(58., 1.)
	var pool := state.pools
	state.mode = Mode.CLEAR
	state.advance_campus(12., 1.)
	_check(state.rain == 0. and state.wetness > .65 and state.pools > 0. and state.pools < pool, "Drain after rain")
	state.advance_campus(180., 1.)
	_check(state.wetness == 0. and state.pools == 0. and state.mud == 0., "Fully dry")
	state.mode = Mode.SNOW
	state.advance_campus(70., 1.)
	var depth := state.cover
	_check(depth > .8 and state.shade_cover >= depth, "Snow settles")
	state.mode = Mode.CLEAR
	state.advance_campus(35., 1.)
	_check(state.snow == 0. and state.cover < depth and state.cover > 0. and state.shade_cover > state.cover,
			"Snow recedes faster in sunlight")
	_check(state.wetness > .05, "Thaw leaves water")
	state.advance_campus(245., 1.)
	_check(state.cover == 0. and state.shade_cover == 0. and state.wetness == 0., "Snow and meltwater clear")


func _race() -> void:
	var dry := Weather.new()
	dry.start_race(Event.SUNNY, "Heavy")
	_check(dry.rain == 0. and dry.mud > .9, "Surface condition independent of sky")
	var race := Weather.new()
	race.start_race(Event.SNOWY, "Good")
	var start := race.cover
	race.sample_race(58.5)
	var first := Vector4(race.snow, race.cover, race.wind.x, race.wind.y)
	race.sample_race(250.)
	race.sample_race(58.5)
	_check(race.cover > start and first == Vector4(race.snow, race.cover, race.wind.x, race.wind.y),
			"Rewind restores storm at fractional time")
	_check(dry.cover == 0. and dry.mud > race.mud, "Two worlds stay independent")
