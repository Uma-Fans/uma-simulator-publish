## Sample movement after campus collisions. Keep both endpoints and bound the network payload
## even if the player stops for a long time in the middle of a section.
extends RefCounted

const LIMIT := 48
var seconds := 0.0
var _points: Array = []
var _interval := 0.12


func begin(at: Vector3) -> void:
	_points = []
	seconds = 0.0
	_interval = 0.12
	_record(at)


func track(delta: float, at: Vector3) -> void:
	seconds += delta
	if seconds - float(_points[-1].elapsedMs) * .001 >= _interval:
		_record(at)


func finish(at: Vector3, book: Variant = null) -> Dictionary:
	if roundi(seconds * 1000) == int(_points[-1].elapsedMs):
		_points.pop_back()
	_record(at)
	return {"trace": _points, "book": book}


func _record(at: Vector3) -> void:
	if _points.size() >= LIMIT:
		_points = _points.slice(0, _points.size(), 2)
		_interval *= 2
	_points.append({"elapsedMs": roundi(seconds * 1000),
			"x": snappedf(at.x, .001), "y": snappedf(at.y, .001), "z": snappedf(at.z, .001)})
