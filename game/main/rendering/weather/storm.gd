## A rain spell has at most two distant discharges. Track presentation time,
## never wall-clock timers, so a paused race cannot catch up on old thunder.
extends RefCounted

const SOUND_SPEED := 343.0
const RISE := .2
const DECAY := 1.05

var strength := 0.
var flash := 0.
var direction := Vector2.ZERO
var distance := 0.
var thunder := false
var _first := -1.
var _second := -1.
var _angle := 0.
var _time := 0.
var _strike := -1.
var _arrival := -1.
var _range := 0.


# A new attempt has its own UUID. Empty IDs (e.g. previews) stay calm.
func begin(value: int = -1) -> void:
	clear_cues()
	_time = 0.
	strength = 0.
	_first = -1.
	if value < 0 or value % 3 != 2:
		return
	_first = 24. + value % 11
	_second = _first + 12. + value % 7
	_angle = TAU * (value % 997) / 997.
	_range = SOUND_SPEED * (1.2 + .2 * (value % 8))


func clear_cues() -> void:
	_strike = -1.
	_arrival = -1.
	flash = 0.
	thunder = false


func strength_at(t: float) -> float:
	if _first < 0.:
		return 0.
	return smoothstep(_first - 16., _first, t) * (1. - smoothstep(_second - 3., _second + 15., t))


func sample(t: float, continuous := true) -> void:
	strength = strength_at(t)
	if not continuous or t < _time or t > _time + 1.:
		clear_cues()
	elif _first >= 0.:
		if _time < _first and t >= _first:
			_discharge(_first, _angle, _range)
		elif _time < _second and t >= _second:
			_discharge(_second, _angle + .41, _range * 1.35)
		if _strike >= 0.:
			var age := t - _strike
			flash = smoothstep(0., RISE, age) * (1. - smoothstep(RISE, DECAY, age))
			if t >= _arrival:
				thunder = true
				_strike = -1.
	_time = t


func _discharge(at: float, angle: float, metres: float) -> void:
	direction = Vector2.RIGHT.rotated(angle)
	distance = metres
	_strike = at
	_arrival = at + metres / SOUND_SPEED
