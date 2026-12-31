## Local performance and contact sounds, independent of the campus music decks.
extends RefCounted

const Settings := preload("res://game/main/settings/game_settings.gd")
const RATE := 16000
const FADE := .18
const STROKES := 1.8
# Contact intervals on the same eight-beat clock as the chalk tip.
# Shorter crossbars leave more time to reposition for the next line.
const LETTER_BEATS := [
	Vector2(.0, .51), Vector2(.81, 1.20), Vector2(1.56, 2.17),
	Vector2(2.50, 2.93), Vector2(3.20, 3.52), Vector2(3.96, 4.42), Vector2(4.72, 5.32),
]
const BEAT := .30
const STEP := int(RATE * BEAT)
# Original miniature. The left hand plays the even indices.
const NOTES := [
	50, 66, 57, 69, 54, 76, 57, 73,
	47, 74, 54, 69, 57, 71, 54, 66,
	55, 67, 50, 71, 54, 74, 50, 78,
	45, 76, 52, 73, 55, 71, 52, 69,
	50, 66, 57, 74, 54, 76, 57, 81,
	47, 78, 54, 76, 57, 74, 54, 69,
	55, 71, 50, 74, 54, 69, 50, 67,
	45, 64, 52, 71, 55, 69, 52, 73,
]

var _voice: AudioStreamPlayer
var _output: AudioStreamGeneratorPlayback
var _settings: Settings
var _kind: String
var _letter := false
var _sample := 0
var _fade := 0.0
var _last_strike := 0
var _random := RandomNumberGenerator.new()
var _low := 0.0


static func note(step: int) -> int:
	return NOTES[posmod(step, NOTES.size())]


func start(player: Node, kind: String, elapsed := .0, letter := false) -> void:
	reset()
	if kind not in ["piano", "wish", "bell", "chalk", "paint"]:
		return
	_kind = kind
	_letter = letter
	# Follow the chalk's stroke clock and resume a blocked piano exit on beat.
	_sample = roundi(RATE * elapsed) if kind in ["piano", "chalk"] else 0
	_low = 0.0
	_fade = 0.0
	if kind == "piano":
		var orbit := player.get_node_or_null("Orbit")
		if orbit:
			_settings = orbit.get("settings")
	var source := AudioStreamGenerator.new()
	source.mix_rate = RATE
	source.buffer_length = .09
	_voice = AudioStreamPlayer.new()
	_voice.stream = source
	player.add_child(_voice)
	_voice.play()
	_output = _voice.get_stream_playback()
	tick(0.0)


func tick(delta: float) -> void:
	if not is_instance_valid(_voice):
		return
	if _kind in ["bell", "wish"] and _sample >= RATE * 1.3:
		release()
	if _fade > 0.0:
		_fade -= delta
		if _fade <= 0.0:
			reset()
			return
	var gain := smoothstep(0.0, FADE, _fade) if _fade > 0.0 else 1.0
	if _settings:
		gain *= 0.0 if _settings.music_muted else _settings.music_volume
	_voice.volume_linear = gain
	var frames := _output.get_frames_available()
	if frames > 0:
		_output.push_buffer(_render(frames))


func release() -> void:
	if _fade == 0.0:
		_last_strike = floori(float(_sample - 1) / STEP)
		_fade = FADE


func reset() -> void:
	_output = null
	_settings = null
	if is_instance_valid(_voice):
		_voice.stop()
		_voice.queue_free()
	_voice = null


# Refill just the frames consumed by the mixer. No PCM cache, file or bus edits.
func _render(frames: int) -> PackedVector2Array:
	var pcm := PackedVector2Array()
	pcm.resize(frames)
	if _kind == "piano":
		var first := floori(float(_sample) / STEP)
		var last := _last_strike if _fade > 0 else floori(float(_sample + frames - 1) / STEP)
		for step in range(maxi(0, first - 4), last + 1):
			_key(pcm, step)
	else:
		for i in frames:
			var t := float(_sample + i) / RATE
			var wave: float
			match _kind:
				"bell": wave = _bell(t)
				"wish": wave = _splash(t)
				_: wave = _stroke(t)
			pcm[i] = Vector2.ONE * wave
	_sample += frames
	return pcm


# A struck pair of slightly mistuned strings. The higher partials decay
# faster, leaving the preceding chord ringing quietly under the next.
func _key(pcm: PackedVector2Array, step: int) -> void:
	var start := step * STEP - _sample
	var hz := 440.0 * pow(2.0, (note(step) - 69.0) / 12.0)
	var pan := Vector2(1, .82) if step % 2 == 0 else Vector2(.82, 1)
	var accent := .14 if step % 4 == 0 else .115
	for i in range(maxi(0, start), mini(start + STEP * 5, pcm.size())):
		var t := float(i - start) / RATE
		var phase := TAU * hz * t
		var sustain := .67 * sin(phase) + .33 * sin(phase * 1.002)
		var strike := .38 * sin(phase * 2.001) + .17 * sin(phase * 3.006) + .08 * sin(phase * 4.014)
		var velocity := accent * smoothstep(0, .006, t) * (1.0 - smoothstep(1.2, 1.5, t))
		pcm[i] += pan * velocity * (sustain * exp(-2.8 * t) + strike * exp(-8.5 * t))


func _bell(t: float) -> float:
	var phase := TAU * 1180.0 * t
	var ring := sin(phase) + .33 * sin(phase * 1.003)
	var tap := .47 * sin(phase * 2.62) + .25 * sin(phase * 4.81)
	return .08 * smoothstep(0, .001, t) * (ring * exp(-3.9 * t) + tap * exp(-14.0 * t))


func _splash(t: float) -> float:
	# Brief surface slap, then a progressively darker wash. The returning
	# spray makes much smaller bubbles than the initial cavity.
	var noise := _random.randf_range(-1, 1)
	_low = lerpf(_low, noise, .35)
	var spray := .14 * (noise - _low) * exp(-94. * t) + .21 * _low * exp(-13. * t)
	spray *= smoothstep(0., .0015, t)
	var water := .108 * _bubble(t - .009, 182.) + .076 * _bubble(t - .028, 427.)
	water += .038 * _bubble(t - .063, 794.) + .035 * _bubble(t - .091, 541.)
	water += .021 * _bubble(t - .189, 932.) + .013 * _bubble(t - .254, 1162.)
	water += .016 * _bubble(t - .278, 753.) + .009 * _bubble(t - .356, 1278.)
	var ring := sin(TAU * 1320. * t) + .35 * sin(TAU * 2976. * t)
	return spray + water + .015 * smoothstep(.018, .044, t) * ring * exp(-5.6 * t)


static func _bubble(t: float, hz: float) -> float:
	if t <= .0 or t > .14:
		return .0
	var phase := TAU * hz * (1. + 3.6 * t) * t
	return smoothstep(0., .002, t) * sin(phase) * exp(-(41. + .052 * hz) * t)


static func stroke_index(beat: float, letter: bool) -> int:
	if letter:
		for i in range(LETTER_BEATS.size() - 1, 0, -1):
			if beat >= LETTER_BEATS[i].x:
				return i
		return 0
	return mini(4, floori(beat)) if beat < 6. else 5


static func stroke_span(index: int, letter: bool) -> Vector2:
	if letter:
		return LETTER_BEATS[index]
	return Vector2(6, 7) if index == 5 else Vector2(index, index + 1)


func _stroke(t: float) -> float:
	var beat := fposmod(t * STROKES, 8.)
	var span := stroke_span(stroke_index(beat, _letter), _letter)
	if beat >= span.y:
		return 0.0
	var noise := _random.randf_range(-1, 1)
	_low = lerpf(_low, noise, .24)
	var stroke := sin(PI * inverse_lerp(span.x, span.y, beat))
	var gain := stroke * stroke
	if _kind == "paint":
		return .054 * gain * _low
	var squeak := sin(TAU * 1850.0 * t + sin(TAU * 12.0 * t))
	return .026 * gain * (noise - _low + .2 * squeak)
