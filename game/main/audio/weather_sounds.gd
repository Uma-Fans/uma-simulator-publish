## Original environmental noise and short shoe contacts. The random stream is
## private to the mix and never advances the campus or race random sequence.
extends RefCounted

enum Surface { WATER, MUD, SNOW, DAMP, FILM }
const RATE := 22050
const STRIKE_LENGTH := .21
const ROLL_LENGTH := 3.2

var _noise := RandomNumberGenerator.new()
var _spray := Vector2.ZERO
var _mist := Vector2.ZERO
var _gust := Vector2.ZERO
var _sub := Vector2.ZERO
var _roof := Vector2.ZERO
var _previous := Vector2.ZERO
var _step_clips: Dictionary[Surface, AudioStreamWAV] = {}
var _age := ROLL_LENGTH
var _power := .0


func roll(distance: float) -> void:
	_age = 0.
	_power = clampf(650. / maxf(distance, 1.), .48, 1.15)


func rolling() -> bool:
	return _age < ROLL_LENGTH


func stop_roll() -> void:
	_age = ROLL_LENGTH


# Wind is a band of low frequencies. Outside we hear the fine spray close
# to the listener. Under a roof the patter of separate impacts takes over.
# Carry the filters between audio buffers so the bed has no repeat seam.
func ambient(count: int, rain: float, wind: float, outside: float, indoor: float,
		pan := 0., bearing := 0., playing := true) -> PackedVector2Array:
	var pcm := PackedVector2Array()
	pcm.resize(count)
	var shelter := 1.0 - outside
	var air := .44 * wind * (1.0 - .84 * indoor - .16 * shelter) * Vector2(1. - .53 * pan, 1. + .53 * pan)
	var fine := rain * (.038 + .068 * outside) * (1.0 - .85 * indoor)
	var distant := rain * (.115 - .045 * indoor)
	var patter := rain * (.009 + .055 * shelter) * (1.0 - .65 * indoor)
	var drops := (10.0 + 83.0 * rain) / RATE
	var thunder := _power * (1. - .66 * indoor - .1 * shelter) * Vector2(1. - .55 * bearing, 1. + .55 * bearing)
	for i in count:
		var white := Vector2(_noise.randf_range(-1., 1.), _noise.randf_range(-1., 1.))
		_spray += .54 * (white - _spray)
		_mist += .16 * (white - _mist)
		_gust += .036 * (white - _gust)
		_sub += .008 * (_gust - _sub)
		# A low, damped roof resonance under the sharper drop clicks. The
		# position and force of each impact vary independently of the wind.
		var strike := Vector2.ZERO
		if _noise.randf() < drops:
			var side := _noise.randf()
			strike = Vector2(side, 1.0 - side) * _noise.randf_range(-1.0, 1.0)
		var ring := 1.922 * _roof - .96 * _previous + strike
		_previous = _roof
		_roof = ring
		var sample := fine * (_spray - _mist) + distant * _mist + air * (_gust - _sub) + patter * (ring + strike)
		if playing and _age < ROLL_LENGTH:
			# A soft crack precedes the longer, lower roll. Indoor walls
			# absorb most of the high end. Advance only while mixing.
			var boom := smoothstep(0., .045, _age) * exp(-1.12 * _age) * (1. - smoothstep(2.35, ROLL_LENGTH, _age))
			var echoes := 1. + .29 * sin(13. * _age) + .18 * sin(21.3 * _age)
			var low := 1.47 * _sub + .77 * (_gust - _sub)
			var crack := .48 * (1. - .94 * indoor) * (_mist - _gust) * exp(-8. * _age)
			sample += thunder * boom * (echoes * low + crack)
			_age += 1. / RATE
		pcm[i] = sample
	return pcm


# Produce each mono clip once on demand. The spatial player varies pitch,
# loudness and position with each footfall.
func footstep(surface: Surface) -> AudioStreamWAV:
	if _step_clips.has(surface):
		return _step_clips[surface]
	var frames := roundi(RATE * STRIKE_LENGTH)
	var pcm := PackedByteArray()
	pcm.resize(frames * 2)
	var low := .0
	var body := .0
	var grains := .0
	var wet := surface in [Surface.WATER, Surface.FILM]
	var snow := surface == Surface.SNOW
	for i in frames:
		var time := float(i) / RATE
		var white := _noise.randf_range(-1., 1.)
		low += .42 * (white - low)
		body += .085 * (white - body)
		grains *= .968
		if _noise.randf() < (.013 if snow else .004):
			grains = _noise.randf_range(.3, 1.)
		# The heel compresses the surface. Water sprays quickly, mud has
		# a slower release, and grains fracture again as the toe rolls off.
		var heel := sin(TAU * (124. - minf(51., 500. * time)) * time) * exp(-52. * time)
		var toe := smoothstep(.06, .09, time) * (1. - smoothstep(.09, .18, time))
		var sound := .24 * heel
		if snow:
			sound += (.28 + grains) * (low - body) * (exp(-17. * time) + .55 * toe)
			sound += .85 * body * exp(-15. * time)
		elif surface == Surface.DAMP:
			sound += .67 * body * exp(-34. * time)
		else:
			var splash := .43 if surface == Surface.FILM else 1.
			var wash := exp(-time * (21. if wet else 15.))
			sound += splash * (1.05 * body + (.63 if wet else .17) * low) * wash
			sound += splash * grains * (white - low) * (.65 if wet else .14) * (wash + .5 * toe)
			var cavity := maxf(0., time - (.014 if wet else .055))
			sound += splash * .12 * sin(TAU * (318. if wet else 151.) * cavity * (1. + 2.8 * cavity)) * exp(-39. * cavity)
		sound *= smoothstep(0., .002, time) * (1. - smoothstep(.17, STRIKE_LENGTH, time))
		pcm.encode_s16(2 * i, roundi(clampf(sound, -1., 1.) * 32767.))
	var clip := AudioStreamWAV.new()
	clip.mix_rate = RATE
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.data = pcm
	_step_clips[surface] = clip
	return clip
