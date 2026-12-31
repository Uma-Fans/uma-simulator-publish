extends RefCounted

const BODY := 0.145
const STANCE := 0.363
const WALKERS := 1 << 3
const BACKLESS := ["Waiting bench/", "Oak slats/", "Infield • team bench", "Bench • oiled slats",
		"Slat bench", "Fitness • change bench", "Ward stool", "Keyboard bench", "Reading room/emerald ottoman"]

var _space: PhysicsDirectSpaceState3D
var _frame: Transform3D
var _start: Vector3
var _host: MeshInstance3D
var _height: float
var _label: String
var _probe := PhysicsShapeQueryParameters3D.new()
var _box := BoxShape3D.new()
var _capsule := CapsuleShape3D.new()
var _front := INF
var _back := .285
var _width := .226
var _stance := STANCE
var _movable := false
var _bench := false
var _booth := false
var _advance := 0.0


# A classroom desk or chair is taller than the maximum walkable riser.
# Keep its full collider for sliding, reaching, planting and pulling.
static func mark_desk(host: MeshInstance3D) -> void:
	var body := _collider(host)
	if body:
		body.add_to_group("classroom_furniture")


static func add_missing_collision(campus: Node3D, spots: Array[Dictionary]) -> void:
	# The packer omits faces under 0.04 m². Bentwood chairs and the bistro
	# family can therefore have no collision even though the seat blocks a path.
	# Parent the two simple shapes under their own placement so pulls move both.
	var shapes := {}
	for spot in spots:
		if spot.kind not in ["sit", "eat"]:
			continue
		var host: MeshInstance3D = spot.host
		if host.get_parent() != campus or _collider(host):
			continue
		var label := host.mesh.resource_name
		if not (label.ends_with("Bentwood chair") or "bentwood chair" in label or "bistro chair" in label
				or label.begins_with("Administration ") or label.begins_with("Folding chair")):
			continue
		var body := StaticBody3D.new()
		body.name = "ChairClearance"
		var frame := Transform3D(Basis.looking_at(-spot.forward), spot.point)
		body.transform = host.global_transform.affine_inverse() * frame
		var bounds := (frame.affine_inverse() * host.global_transform) * host.get_aabb()
		var width := minf(bounds.size.x, .46)
		var depth := minf(bounds.size.z, .425)
		for size in [Vector3(width, .10, depth), Vector3(width, bounds.end.y, .05)]:
			if not shapes.has(size):
				var box := BoxShape3D.new()
				box.size = size
				shapes[size] = box
			var part := CollisionShape3D.new()
			part.shape = shapes[size]
			part.position = Vector3(0, -.05, 0) if size.z == depth else Vector3(0, size.y / 2, -.194)
			body.add_child(part)
		host.add_child(body)
		if label.ends_with("Bentwood chair"):
			body.add_to_group("classroom_furniture")


static func _collider(host: MeshInstance3D) -> StaticBody3D:
	var child := host.get_node_or_null("ChairClearance")
	if child is StaticBody3D:
		return child
	var i := host.get_index() + 1
	if i < host.get_parent().get_child_count():
		var body := host.get_parent().get_child(i)
		if body is StaticBody3D and body.transform.is_equal_approx(host.transform):
			return body
	return null


# Normalized arc length keeps the approach and the return on the same
# piecewise path, including the section around the backrest.
static func at(route: Dictionary, progress: float) -> Vector3:
	var path: PackedVector3Array = route.path
	var left: float = clampf(progress, 0.0, 1.0) * route.length
	for i in range(1, path.size()):
		var span := path[i - 1].distance_to(path[i])
		if left < span:
			return path[i - 1].lerp(path[i], left / span)
		left -= span
	return path[-1]


# Positions are in world metres. Pull the chair once clear of its backrest,
# then slide the chair and its occupant back together after sitting. If no
# collision-free route exists, the caller skips this seat and tries another.
static func plan(player: CharacterBody3D, spot: Dictionary, preview := {}) -> Dictionary:
	return new()._plan(player, spot, preview)


func standing_clear(player: CharacterBody3D, at: Vector3, own: StaticBody3D = null) -> bool:
	_space = player.get_world_3d().direct_space_state
	_probe.collision_mask = player.collision_mask | WALKERS
	_probe.exclude = [player.get_rid(), own.get_rid()] if own else [player.get_rid()]
	_probe.motion = Vector3.ZERO
	var standing := player.get_node("Capsule") as CollisionShape3D
	_probe.shape = standing.shape
	_probe.transform = standing.transform.translated(at + Vector3.UP * .03)
	return _space.intersect_shape(_probe, 1).is_empty()


# Check the standing capsule at the exit, and repeat the original sweep
# along the remaining route. Exclude only the moving chair, which returns
# to its original footprint as the actor goes back around the rail.
func return_clear(player: CharacterBody3D, host: MeshInstance3D, route: Dictionary, walked: float) -> bool:
	var path: PackedVector3Array = route.path
	if not standing_clear(player, path[0], _collider(host)):
		return false
	_capsule.height = 1.33
	_capsule.radius = BODY
	_probe.shape = _capsule
	var left: float = route.length * walked
	for i in range(1, path.size()):
		var step := (path[i] - path[i - 1]).limit_length(left)
		if not _clear(path[i - 1], path[i - 1] + step):
			return false
		left -= step.length()
		if left <= .0001:
			break
	return true


func _plan(player: CharacterBody3D, spot: Dictionary, preview: Dictionary) -> Dictionary:
	_space = player.get_world_3d().direct_space_state
	_host = spot.host
	_label = _host.mesh.resource_name.get_basename().replace("   /   ", "/").replace("  /  ", "/")
	var seat: Vector3 = spot.point
	seat.y = spot.floor
	_height = spot.point.y - spot.floor
	var forward: Vector3 = spot.forward
	if (player.global_position - seat).dot(forward) < 0:
		for label in BACKLESS:
			if _label.begins_with(label):
				forward = -forward
				break
	_frame = Transform3D(Basis.looking_at(-forward), seat)
	_start = _frame.affine_inverse() * player.global_position
	_probe.collision_mask = player.collision_mask
	_measure()
	var side := signf(_start.x) if absf(_start.x) > .006 else 1.0
	var rear := _start.z < -_back - .045
	if _bench and _start.z < .18 and absf(_start.x) < _width + BODY:
		return {}
	if not _booth and not _bench and not rear and absf(_start.x) < _width + .032 and _start.z < .26:
		return {}
	# Only the two chair-relative probes are reusable. A backless bench
	# changes direction when approached from the opposite aisle.
	var measured: bool = preview.has("frame") and preview.frame == _frame
	if measured:
		_front = preview.front
	else:
		_measure_front()
	_capsule.height = 1.33
	_capsule.radius = BODY
	var required := maxf(0.0, _stance + BODY + .033 - _front)
	var pull := 0.0
	if _movable and required > 0.0:
		pull = preview.pull if measured else minf(required, _rear_room())
	if preview and not measured:
		preview.frame = _frame
		preview.front = _front
		preview.pull = pull
	for s: float in [side, -side]:
		if _booth and (s * _host.to_local(spot.point).x) < 0.0:
			continue
		if _start.x * s < -.19 and not rear:
			continue
		if pull >= required - .01:
			# Give the skirt a wider arc where the aisle permits it.
			# Test the same collider sweeps on narrow and wide approaches.
			if pull > .05:
				for room: float in [.112, .065]:
					var roomy := _route(s, pull, false, 0.0, 0.0, room)
					if roomy and roomy.pause:
						return roomy
			var straight := _route(s, pull, false)
			if straight:
				return straight
		if not _bench:
			var slide := _route(s, minf(pull, .16), true)
			if slide:
				return slide
			if _movable:
				var shifted := _route(s, minf(pull, .14), true, .13)
				if shifted:
					return shifted
				if _label.begins_with("Seat/") and _adjoining(s):
					var across := _route(s, 0.0, true, 0.0, .636)
					if across:
						return across
	return {}


func _measure() -> void:
	var bounds := (_frame.affine_inverse() * _host.global_transform) * _host.get_aabb()
	_booth = _label.begins_with("Salon/")
	_bench = bounds.size.x > .91 and bounds.size.z < 1.06
	if _bench:
		_width = maxf(absf(bounds.position.x), bounds.end.x)
		_stance = clampf(bounds.end.z + .162, .351, .70)
		_advance = maxf(0.0, bounds.end.z - .247)
	elif _booth:
		_width = .445
		_back = .41
	elif bounds.size.x <= .9 and bounds.size.z < .92:
		_width = clampf(bounds.size.x * .5, .191, .34)
		_back = clampf(-bounds.position.z, .202, .395)
		_stance = clampf(bounds.end.z + .159, .354, .56)
		if _label.begins_with("Vocal ensemble"):
			_stance = .354
		_advance = maxf(0.0, bounds.end.z - .247)
		_movable = (_label.ends_with("Bentwood chair") or _label.begins_with("Ash chair/")
				or _label.begins_with("Seat/") or _label == "Seat" or _label.begins_with("Reader’s chair/")
				or _label.begins_with("Counter/") or _label == "Administration/chair"
				or _label == "Garden/bistro chair" or _label == "Clerk/bentwood chair")
		if _movable:
			var body := _collider(_host)
			if body:
				_probe.exclude = [body.get_rid()]
	else:
		_width = .258
		if _label.begins_with("Rehearsal • upright piano"):
			_width = .36
		elif _label.ends_with("/Garden/benches, stone borders, timber tubs and lanterns"):
			_stance = .43
			_bench = true
		elif _label.ends_with("/Shared lounge/cinema, reading rug and noticeboard"):
			_stance = .57
			_advance = .129
		elif _label.begins_with("Terrace • deck chair"):
			_stance = .57
			_advance = .115


# Probe for a tabletop only once the player clears the seat footprint.
# A thin horizontal sweep catches even a single triangle at waist height.
func _measure_front() -> void:
	_box.size = Vector3(.26, .151, .018)
	_probe.shape = _box
	_probe.transform = _frame.translated_local(Vector3(0, _height + .25, .071))
	_probe.motion = _frame.basis.z * .60
	var hit := _space.cast_motion(_probe)[0]
	if hit < 1.0:
		_front = hit * .60 + .08


func _rear_room() -> float:
	_box.size = Vector3(2.0 * _width - .02, .71, .021)
	_probe.transform = _frame.translated_local(Vector3(0, .54, -_back))
	_probe.motion = -_frame.basis.z * .48
	return maxf(0.0, _space.cast_motion(_probe)[0] * .48 - .012)


# The gallery has four armless chairs per table side. At a central setting
# the aisle is outside the next chair. Sit at its edge first and scoot across
# the neighbouring cushion only when both surfaces line up and the torso
# can pass between their backrests and the banquet table.
func _adjoining(side: float) -> bool:
	var next := _frame * Vector3(.636 * side, _height, 0)
	var ray := PhysicsRayQueryParameters3D.create(next + .025 * Vector3.UP,
			next - .025 * Vector3.UP, _probe.collision_mask)
	var support := _space.intersect_ray(ray)
	if not support or support.collider.get_parent() != _host.get_parent() or support.collider.get_index() == 0:
		return false
	var other := _host.get_parent().get_child(support.collider.get_index() - 1)
	if not other is MeshInstance3D or other.mesh != _host.mesh or other.global_basis.z.dot(_frame.basis.z) < .99:
		return false
	_box.size = Vector3(.157, .76, .296)
	_probe.shape = _box
	_probe.transform = _frame.translated_local(Vector3(0, _height + .46, .039))
	_probe.motion = _frame.basis.x * side
	return _space.cast_motion(_probe)[0] >= .999


func _route(side: float, pull: float, scoot: bool, shift := 0.0, adjacent := 0.0, room := 0.0) -> Dictionary:
	var x := side * (_width + BODY + .012 - shift + adjacent + room)
	var z := minf(.091, _front - BODY - .023) if scoot else _stance - pull
	var end := Vector3(x if scoot else 0.0, 0.0, z)
	var local := PackedVector3Array([_start])
	var from_front := _start.z >= _stance - .062 and pull == 0 and not scoot
	var pull_index := 0
	if not from_front:
		# Step around the rear corner first. Moving the chair while the body
		# is directly behind the backrest would push it through the torso.
		if _start.z < -_back - .04 and (_start.x * side < absf(x) - .004 or shift > 0):
			var behind := -_back - BODY - .045 - shift - .64 * room
			if _start.x * side < -.04 and _start.z > behind:
				local.append(Vector3(_start.x, 0.0, behind))
			local.append(Vector3(x, 0.0, behind))
			pull_index = local.size() - 1
		elif _start.x * side < _width + BODY - .03 and _start.z < .20:
			return {}
		local.append(Vector3(x, 0.0, z))
	if not scoot:
		local.append(end)
	var path := PackedVector3Array([_frame * _start])
	var length := 0.0
	var pull_at := Vector2(0, 1)
	_probe.shape = _capsule
	for i in range(1, local.size()):
		var target := _frame * local[i]
		var ray := PhysicsRayQueryParameters3D.create(target + .28 * Vector3.UP,
				target - .28 * Vector3.UP, _probe.collision_mask)
		var ground := _space.intersect_ray(ray)
		if ground.is_empty() or ground.normal.y < .6:
			return {}
		target.y = ground.position.y
		var from := path[-1]
		if absf(target.y - from.y) > .242 or not _clear(from, target):
			return {}
		length += from.distance_to(target)
		path.append(target)
		if i == pull_index:
			pull_at.x = length
		if i == pull_index + 1:
			pull_at.y = length
	if length < .002:
		length = 0.0
		pull_at = Vector2(0, 1)
	else:
		pull_at /= length
		if pull_at.y - pull_at.x < .001:
			pull_at = Vector2(0, 1)
		if shift > 0.0:
			pull_at.x *= .45
			pull_at.y = minf(pull_at.y, pull_at.x + .28)
	# The moving chair itself is excluded from the static sweep. Recheck
	# that its shifting corners never cross the actor's path.
	var offset := -_frame.basis.z * pull - _frame.basis.x * side * shift
	if _movable and not _clears_chair(path, length, pull_at, offset):
		return {}
	# Stop alongside the back rail to withdraw a free-standing chair.
	# Verify the changed timing against the moving footprint as well.
	var stop := false
	if pull > .05 and shift == 0.0 and length > .10:
		var rail := Vector3(_width * side + side * .157, 0, -_back - .5 * pull + .04)
		var a := _frame.affine_inverse() * path[pull_index]
		var b := _frame.affine_inverse() * path[pull_index + 1]
		var nearest := Geometry3D.get_closest_point_to_segment(rail, a, b)
		var t := pull_at.x + a.distance_to(nearest) / length
		var gap := Vector2(maxf(0, t - .01), minf(1, t + .01))
		if rail.distance_to(nearest) < .172 and _clears_chair(path, length, gap, offset):
			pull_at = gap
			stop = true
	var rest_pull := -_frame.basis.z * clampf(.181 - _front, 0.0, pull)
	return {"seat": _frame.origin + _frame.basis.z * _advance, "forward": _frame.basis.z,
			"rest_pull": rest_pull, "path": path, "length": length,
			"side": 0.0 if from_front else side, "room": room, "front": _front, "pull": offset,
			"pull_at": pull_at, "pause": stop, "scoot": scoot}


func _clears_chair(path: PackedVector3Array, length: float, interval: Vector2, offset: Vector3) -> bool:
	var frame := _frame.affine_inverse()
	var box := (frame * _host.global_transform) * _host.get_aabb()
	var footprint := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	var route := {"length": length, "path": path}
	# Bound the distance between samples to 3 cm, also for long detours.
	var n := maxi(2, ceili(length / .03))
	for i in range(n + 1):
		var t := float(i) / n
		var chair := smoothstep(interval.x, interval.y, t) * offset
		var p := frame * (at(route, t) - chair)
		var point := Vector2(p.x, p.z)
		if point.distance_squared_to(point.clamp(footprint.position, footprint.end)) < .14 * .14:
			return false
	return true


func _clear(from: Vector3, to: Vector3) -> bool:
	_probe.transform = Transform3D(Basis.IDENTITY, to + Vector3.UP * .909)
	_probe.motion = Vector3.ZERO
	if not _space.intersect_shape(_probe, 1).is_empty():
		return false
	_probe.motion = from - to
	return _space.cast_motion(_probe)[0] >= .999
