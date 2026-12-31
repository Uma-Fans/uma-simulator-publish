## Keep the transition envelope independent of live volume and mute previews.
extends AudioStreamPlayer

var mix := 1.0:
	set(value):
		mix = value
		volume_linear = mix * _gain
var _gain := 0.0
var _fade: Tween


func start(audio: AudioStreamMP3, offset: float) -> void:
	_adjust(0.0)
	stream = audio
	if audio:
		play(offset)


func fade(target: float, seconds: float, after := Callable()) -> void:
	if _fade:
		_fade.kill()
	_fade = create_tween().set_trans(Tween.TRANS_SINE)
	_fade.tween_method(_adjust, _gain, target, seconds)
	if after.is_valid():
		_fade.tween_callback(after)


func _adjust(gain: float) -> void:
	_gain = gain
	volume_linear = mix * _gain
