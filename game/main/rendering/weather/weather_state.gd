## The campus integrates actual precipitation. A race instead samples its saved
## conditions at a playback time, so a seek never has to replay a storm.
extends RefCounted

const Mode := preload("res://game/main/settings/game_settings.gd").CampusWeather
const Event := preload("res://game/main/apis/race/models/Weather.gd").Value
const Storm := preload("res://game/main/rendering/weather/storm.gd")

var mode := Mode.AUTO
var rain := 0.0
var snow := 0.0
var cloud := 0.0
var wetness := 0.0
var mud := 0.0
var pools := 0.0
var cover := 0.0
var shade_cover := 0.0
var wind := Vector2.ZERO
var cloud_offset := Vector2.ZERO
var storm := Storm.new()
# Private to this campus. Race variation is derived only from its saved ID.
var campus_seed := RandomNumberGenerator.new().randi()
var _raining := false
var _shower := 0
var _age := 0.
var _drift := PackedVector2Array([Vector2.ZERO])
var _minutes := 0.0
var _event := Event.SUNNY
var _initial_water := 0.0
var _initial_mud := 0.0


# The first afternoon starts clear. Periods of overcast sky separate showers
# from clear spells. A longer cold front occasionally replaces evening rain.
func _forecast() -> Mode:
	var day := floori(_minutes / 1440.0)
	var local := fposmod(_minutes, 1440.0)
	var shift := 38.0 * sin(day * 3.7)
	var front := local - shift
	if front < 85.0 or front >= 1300.0:
		return Mode.CLEAR
	if front < 122.0 or (front >= 247.0 and front < 282.0):
		return Mode.CLOUDY
	if front < 247.0:
		return Mode.RAIN
	if front < 432.0:
		return Mode.CLEAR
	if front < 482.0 or (front >= 692.0 and front < 764.0):
		return Mode.CLOUDY
	if front < 692.0:
		return Mode.SNOW if day % 3 != 1 else Mode.RAIN
	if front < 1050.0:
		return Mode.CLEAR
	if front < 1110.0 or front >= 1250.0:
		return Mode.CLOUDY
	return Mode.RAIN if day % 3 != 2 else Mode.SNOW


func start_campus(choice: Mode) -> void:
	mode = choice
	_raining = false
	_shower = 0
	cloud_offset = Vector2.ZERO
	storm.begin()
	_target(1.0)
	# A saved override begins in that weather, without restoring old traces.
	wetness = rain * .92
	mud = rain * .80
	pools = rain * .65
	cover = snow * .74
	shade_cover = snow * .85


func _target(weight: float, step := 0., continuous := true) -> void:
	var kind := _forecast() if mode == Mode.AUTO else mode
	if kind == Mode.RAIN:
		if not _raining or _age >= 120.:
			_age = 0.
			storm.begin(campus_seed + _shower * 17)
			_shower += 1
		_age += step
		storm.sample(_age, continuous)
	elif _raining:
		storm.begin()
	_raining = kind == Mode.RAIN
	var strength := .83 + .12 * sin(_minutes * .089) + .05 * cos(_minutes * .19)
	strength = lerpf(strength, 1., storm.strength)
	var clouds := 0.0
	if kind == Mode.CLOUDY:
		clouds = .65
	elif kind in [Mode.RAIN, Mode.SNOW]:
		clouds = .84 + .16 * strength
	cloud = lerpf(cloud, clouds, weight)
	rain = lerpf(rain, strength if kind == Mode.RAIN else 0.0, weight)
	snow = lerpf(snow, strength if kind == Mode.SNOW else 0.0, weight)
	if rain < .001 and kind != Mode.RAIN:
		rain = 0.0
	if snow < .001 and kind != Mode.SNOW:
		snow = 0.0
	if cloud < .001:
		cloud = 0.0
	wind = _wind(_minutes, rain, storm.strength)
	cloud_offset += .004 * wind * step


func _wind(t: float, rainfall: float, front: float) -> Vector2:
	var gust := 1.9 + .49 * sin(t * 1.14) + .71 * sin(t * .45)
	var angle := .35 + .49 * sin(t * .085) + front * sin(t * .47)
	return Vector2.RIGHT.rotated(angle) * (gust + front * 2.) * (cloud + rainfall * .6)


func advance_campus(minutes: float, sunlight: float, fast_forward := false) -> void:
	# The clock advances by up to one minute per physics frame with T held.
	var continuous := minutes <= 1. and not fast_forward
	while minutes > 0.0:
		var step := minf(1.0, minutes)
		_minutes += step
		minutes -= step
		_target(1.0 - exp(-step * (0.15 if mode == Mode.AUTO else 1.12)), step, continuous)
		var heat := (.26 + .74 * sunlight) * (1.0 - cloud * .68)
		var thaw := (1.0 - snow) * (.004 + .012 * heat + .042 * rain)
		var lost := minf(cover, thaw * step)
		cover = minf(1.0, cover - lost + .019 * snow * step)
		shade_cover = clampf(shade_cover + (.019 * snow - thaw * .52) * step, 0.0, 1.0)
		var water := .065 * rain * step + lost * 1.3
		var dry := (.003 + .011 * heat) * step
		wetness = clampf(wetness + water - dry, 0.0, 1.0)
		mud = clampf(mud + water * .51 - dry * .54, 0.0, 1.0)
		pools = clampf(pools + water * .46 * smoothstep(.35, .95, wetness) - dry * .60, 0.0, 1.0)


func start_race(event: Event, condition: String, attempt := "") -> void:
	_event = event
	match condition:
		"Heavy":
			_initial_water = .96
			_initial_mud = 1.0
		"Soft":
			_initial_water = .72
			_initial_mud = .76
		"Good":
			_initial_water = .32
			_initial_mud = .35
		_:
			_initial_water = 0.0
			_initial_mud = 0.0
	start_attempt(attempt)


func start_attempt(attempt: String) -> void:
	storm.begin(attempt.hash() if _event == Event.RAINY and not attempt.is_empty() else -1)
	_drift.resize(1)
	sample_race(0.0, false)


func _race_rain(seconds: float, front: float) -> float:
	return lerpf(.85 + .12 * sin(seconds * .16), 1., front) if _event == Event.RAINY else 0.


func sample_race(seconds: float, continuous := true) -> void:
	storm.sample(seconds, continuous)
	var intensity := .85 + .12 * sin(seconds * .16)
	rain = _race_rain(seconds, storm.strength)
	snow = intensity if _event == Event.SNOWY else 0.0
	cloud = .0 if _event == Event.SUNNY else (.65 if _event == Event.CLOUDY else .97)
	wind = _wind(seconds, rain, storm.strength)
	# Integrate the same wind on a fixed grid. Cache elapsed seconds so
	# each frame and backward seek costs a single interpolation.
	var whole := floori(seconds)
	while _drift.size() <= whole + 1:
		var t := _drift.size() - .5
		var front := storm.strength_at(t)
		_drift.append(_drift[-1] + .004 * _wind(t, _race_rain(t, front), front))
	cloud_offset = _drift[whole].lerp(_drift[whole + 1], seconds - whole)
	var shower := _event == Event.RAINY
	var water := .28 + .18 * (1.0 - exp(-seconds / 64.0)) if shower else .0
	wetness = minf(1.0, _initial_water + water)
	mud = minf(1.0, _initial_mud + water * .5)
	pools = smoothstep(.47, 1.0, wetness)
	if _event == Event.SNOWY:
		cover = (.60 + .26 * (1.0 - exp(-seconds / 90.0))) * (1.0 - .37 * _initial_water)
		shade_cover = minf(1.0, cover + .12)
	else:
		cover = 0.0
		shade_cover = 0.0
