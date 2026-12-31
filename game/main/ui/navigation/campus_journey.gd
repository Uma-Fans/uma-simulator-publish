## Shared by free walks and the approach to a workout. The mesh and minimap
## read the same sampled centre line. Walking only changes the cut-off distance.
extends RefCounted

const Paths := preload("res://game/main/ui/navigation/campus_paths.gd")
const Surface := preload("res://game/main/ui/navigation/walk_surface.gd")
const SAMPLE := Surface.SAMPLE
const LIFT := .075
const REJOIN := 1.85
const NEARBY := 1.8
const SLICE_USEC := 640

var goal := Vector2.INF
var points := PackedVector3Array()
var metres := PackedFloat32Array()
var cursor := 0
var travelled := 0.0
var remaining: float:
	get:
		return metres[-1] - travelled if not metres.is_empty() else INF
var revision := 0
var _paths := Paths.new()
var _surface := Surface.new()
var _turns := PackedVector2Array()
var _turn := 0
var _attempt := Vector3.INF
var _building := false
var _last_position := Vector3.INF
var _samples := PackedVector3Array()
var _lengths := PackedFloat32Array()


func bind(player: CharacterBody3D) -> void:
	clear()
	_surface.bind(player)
	_paths.prepare_links()


func clear() -> void:
	if _building:
		# Drain the single pending continuation, including any nested link
		# probes. A new destination must never receive an old ribbon.
		_surface.cancelled = true
		_surface.next_slice.emit()
	if goal.is_finite():
		goal = Vector2.INF
		_reset()


func _reset() -> void:
	revision += 1
	points.clear()
	metres.clear()
	_turns.clear()
	_turn = 0
	cursor = 0
	travelled = 0


# Workout steering needs its next turn immediately. The free-walk HUD owns
# one slice per physics tick and can keep the previous verified line visible.
func follow(at: Vector3, target: Vector2, sliced: bool = false) -> Vector3:
	_surface.deadline = Time.get_ticks_usec() + SLICE_USEC if sliced else 0
	var pos := Vector2(at.x, at.z)
	var teleported := _last_position.is_finite() and _last_position.distance_squared_to(at) > 1.
	_last_position = at
	if goal != target or (_building and (_attempt.distance_to(at) > 12. or absf(at.y - _attempt.y) > 1.65)):
		# Never display the previous destination during an asynchronous join.
		clear()
		_plan(at, target)
	elif _building:
		_surface.next_slice.emit()
		if not points.is_empty():
			_project(pos)
	elif points.is_empty():
		if _attempt.distance_to(at) > .5:
			_plan(at, target)
	else:
		var gap := _project(pos)
		var changed_floor := absf(points[cursor].y - at.y) > 1.65
		if gap > REJOIN or changed_floor:
			if changed_floor or gap > 2. * REJOIN:
				_reset()
			if teleported:
				_surface.deadline = 0
			_plan(at, target)
	if points.is_empty():
		return Vector3.INF
	while _turn < _turns.size() - 1:
		# Keep the next steering point until the capsule clears the jamb.
		if pos.distance_to(_turns[_turn]) >= .14:
			break
		_turn += 1
	var turn := _turns[_turn]
	return Vector3(turn.x, .12, turn.y)


func _plan(at: Vector3, target: Vector2) -> void:
	goal = target
	_attempt = at
	_building = true
	_surface.cancelled = false
	_surface.refresh_doors()
	var raw := await _paths.route(at, target, _surface)
	var turns := PackedVector2Array()
	for p in raw:
		if turns.is_empty() or p.distance_to(turns[-1]) > .01:
			turns.append(p)
	if not _surface.cancelled and not turns.is_empty():
		turns[-1] = goal
		await _sample(turns, at.y)
	_building = false
	if not _surface.cancelled:
		_reset()
		# Publish both layers together, and only on the destination floor.
		if not _samples.is_empty() and _paths.on_target_floor(goal, _samples[-1].y - LIFT):
			_turns = turns
			points = _samples
			metres = _lengths
	_samples = PackedVector3Array()
	_lengths = PackedFloat32Array()


func _sample(turns: PackedVector2Array, y: float) -> void:
	var level := _surface.height(turns[0], y)
	if not is_finite(level):
		return
	_append(turns[0], level)
	for i in range(1, turns.size()):
		var b := turns[i]
		if i == turns.size() - 1:
			await _line(b)
			break
		# Keep a rounded join within the clearance of the walked centre line.
		var a := turns[i - 1]
		var c := turns[i + 1]
		var r := minf(.32, minf(a.distance_to(b), b.distance_to(c)) * .36)
		var begin := b.move_toward(a, r)
		var end := b.move_toward(c, r)
		if not await _line(begin):
			return
		for j in range(1, 5):
			var t := j / 4.0
			if not await _line(begin.lerp(b, t).lerp(b.lerp(end, t), t)):
				return


func _line(end: Vector2) -> bool:
	var start := Vector2(_samples[-1].x, _samples[-1].z)
	var n := ceili(start.distance_to(end) / SAMPLE)
	for i in range(1, n + 1):
		if _surface.exhausted():
			await _surface.next_slice
			if _surface.cancelled:
				return false
		var p := start.lerp(end, float(i) / n)
		var level := _samples[-1].y - LIFT
		var h := _surface.ribbon_height(p, level) if _lengths[-1] > 8. else _surface.height(p, level)
		# A short drop from a seat / terrace is steeper than a step up.
		if not is_finite(h) or h - level > Surface.RISE + .025 or level - h > .54:
			# Never bridge a hole or extrapolate off a roof.
			_samples.clear()
			_lengths.clear()
			return false
		if absf(h - level) > .07:
			_step(Vector2(_samples[-1].x, _samples[-1].z), p, level, h)
		_append(p, h)
	return true


func _step(a: Vector2, b: Vector2, from: float, to: float) -> void:
	# Straddle the riser with samples on their own treads. Resolve the lip to
	# under 1 mm, then ease the low end of the strip away from the vertical face.
	var low := a if from < to else b
	var high := b if from < to else a
	for i in 8:
		var mid := low.lerp(high, .5)
		if _surface.height(mid, from) > (from + to) * .5:
			high = mid
		else:
			low = mid
	if from < to:
		_append(low.move_toward(a, .045), from)
		_append(high, to)
	else:
		_append(high, from)
		_append(low.move_toward(b, .045), to)


func _append(point: Vector2, level: float) -> void:
	var next := Vector3(point.x, level + LIFT, point.y)
	var d := 0.0
	if not _samples.is_empty():
		var gap := _samples[-1].distance_to(next)
		if gap < .001:
			return
		d = _lengths[-1] + gap
	_samples.append(next)
	_lengths.append(d)


func _project(pos: Vector2) -> float:
	if points.size() == 1:
		return pos.distance_to(goal)
	var nearest := INF
	var start := maxi(0, cursor - 12)
	var end := mini(points.size() - 1, cursor + 18)
	for i in range(start, end):
		var a := Vector2(points[i].x, points[i].z)
		var b := Vector2(points[i + 1].x, points[i + 1].z)
		var q := Geometry2D.get_closest_point_to_segment(pos, a, b)
		var distance := pos.distance_to(q)
		if distance < nearest:
			nearest = distance
			cursor = i
			travelled = lerpf(metres[i], metres[i + 1],
					a.distance_to(q) / maxf(.0001, a.distance_to(b)))
	return nearest
