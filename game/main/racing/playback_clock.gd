## A common display time for the whole field. Never extrapolate distance or
## race order. A late delivery naturally leaves more buffered time on recovery.
extends RefCounted

const RaceConstants := preload("res://game/main/apis/race/RaceConstants.gd")
const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const RunnerSnapshot := preload("res://game/main/apis/race/models/RunnerSnapshot.gd")
# Reserve 50 ms between the running clock and the next expected packet.
# The initial snapshot may be stationary for a long time waiting for green.
const RESERVE := .75
const MAX_BACKLOG := 3.0

class Sample:
	var tick: int
	var runners: Dictionary[int, RunnerSnapshot] = {}

	func _init(snapshot: RaceSnapshot) -> void:
		tick = snapshot.tick
		# Race order can change between the endpoints of this segment.
		for runner in snapshot.field:
			runners[runner.runnerId] = runner

var previous: Sample
var current: Sample
var weight := 0.0
var _buffer: Array[Sample] = []
var _cursor := 0.0
var _reserve := 0.0
var _rate := 1.0
var _peak := 0.0
var _window := 0


func receive(snapshot: RaceSnapshot, first: bool) -> void:
	# A seek within a presentation can jump across whole sectors. Never
	# interpolate a discontinuity as if it were one running stride, or
	# leave the tape/runout waiting to cover that distance at race pace.
	if not first and not _buffer.is_empty():
		var anchor := snapshot.field[0]
		var previous_anchor := _buffer[-1].runners[anchor.runnerId]
		var elapsed := snapshot.tick - _buffer[-1].tick
		if elapsed <= 0:
			return
		first = absf(anchor.metres - previous_anchor.metres) > 6.0 * elapsed
	if first:
		_buffer.clear()
		_cursor = snapshot.tick
		_reserve = RESERVE
		_rate = 1.0
		_peak = 0.0
		_window = 0
	elif not _buffer.is_empty():
		var gap := snapshot.tick - _buffer[-1].tick
		# A late packet temporarily lowers the fill. Estimate surplus from
		# the high water mark over a whole second, not each individual gap.
		_peak = maxf(_peak, snapshot.tick - _cursor + _reserve)
		_window += gap
		if _window >= RaceConstants.TICK_RATE:
			var excess := _peak - (1.0 + RESERVE)
			_rate = 1.0 if absf(excess) < .2 else 1.0 + clampf(.035 * excess, -.02, .025)
			_peak = 0.0
			_window = 0
		# A suspended tab can deliver many old packets in one frame.
		# Bound both retained samples and recovery from an actual outage.
		if snapshot.tick - _cursor > MAX_BACKLOG:
			_cursor = snapshot.tick - MAX_BACKLOG
			_reserve = 0.0
			_trim()
	_buffer.append(Sample.new(snapshot))


func _trim() -> void:
	while _buffer.size() > 1 and _buffer[1].tick <= _cursor:
		_buffer.pop_front()


func advance(delta: float) -> void:
	if _buffer.is_empty():
		return
	if _buffer.size() > 1:
		var ticks := delta * RaceConstants.TICK_RATE
		var fill := minf(ticks, _reserve)
		_reserve -= fill
		_cursor = minf(_buffer[-1].tick, _cursor + (ticks - fill) * _rate)
		_trim()
	previous = _buffer[0]
	current = _buffer[1] if _buffer.size() > 1 else previous
	weight = inverse_lerp(previous.tick, current.tick, _cursor) if current != previous else 0.0
