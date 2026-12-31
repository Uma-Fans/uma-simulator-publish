extends "res://game/main/rendering/weather/weather_controller.gd"

const Clock := preload("res://game/main/campus/academy_clock.gd")

@onready var _clock: Clock = $"../Clock"
@onready var _light := $"../Bounce"
var _last_time := 0.
var _accelerated := false


func _ready() -> void:
	super()
	bind_campus(_light.cycle, $"../Player")
	_last_time = _clock.elapsed_minutes


func snow_at(point: Vector3) -> float:
	if is_equal_approx(cover, shade_cover):
		return cover
	# Use the same sky probe as the shaded thaw line in weather_finish.
	return lerpf(shade_cover, cover, smoothstep(.27, .94, sky_at(point)))


func sky_at(point: Vector3) -> float:
	return _light.sample(point + .32 * Vector3.UP).a


func _process(delta: float) -> void:
	active = _clock.book.state != _clock.book.State.RACING
	playing = _clock.advancing()
	camera = get_viewport().get_camera_3d()
	var daylight: float = 1. - _light.cycle.twilight
	surface_delta = _clock.elapsed_minutes - _last_time if active and playing else 0.
	if _clock.fast and not _accelerated:
		_audio.stop_thunder()
	_accelerated = _clock.fast
	state.advance_campus(surface_delta, daylight, _accelerated or surface_delta > delta * 4. + .1)
	_last_time = _clock.elapsed_minutes
	present(delta, daylight)
