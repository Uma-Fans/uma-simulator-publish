extends AnimatableBody3D

const RADIUS := .255
const HALF_DEPTH := .0475
const BODY_HEIGHT := 1.58

var rest: Transform3D
var pivot: Vector3
var turn: float
var travel: Vector3
var extension: float
var width: float
var height: float
var panel := MeshInstance3D.new()
var box := BoxShape3D.new()
var _travel_bound: float


func setup(part: Dictionary, mesh: ArrayMesh) -> void:
	# Blender Z-up to Godot Y-up. The local X axis runs along the leaf.
	var at := Vector3(part.center[0], part.center[2], -part.center[1])
	rest = Transform3D(Basis(Vector3.UP, deg_to_rad(part.yaw)), at)
	pivot = Vector3(part.pivot[0], at.y, -part.pivot[1])
	travel = Vector3(part.travel[0], 0, -part.travel[1])
	turn = deg_to_rad(part.turn)
	extension = part.scale
	width = part.size[0]
	height = part.size[1]
	# Upper bound on travel of any corner per unit pose parameter, including
	# extensions and the folding coach's translating hinge.
	var radius := at.distance_to(pivot) + width * maxf(extension, 1.) * .5 + HALF_DEPTH
	_travel_bound = radius * absf(turn) + width * absf(extension - 1.) * .5
	_travel_bound += travel.length() * (PI * .5 if turn else 1.)
	sync_to_physics = false
	panel.mesh = mesh
	add_child(panel)
	var collider := CollisionShape3D.new()
	collider.shape = box
	add_child(collider)
	apply_pose(0.0)


func pose(t: float) -> Transform3D:
	var swing := Basis(Vector3.UP, turn * t)
	# On a folding coach door the second pivot follows the first panel.
	var slide := sin(t * PI / 2.0) if turn != 0.0 else t
	return Transform3D(swing * rest.basis, pivot + swing * (rest.origin - pivot) + travel * slide)


func apply_pose(t: float) -> void:
	transform = pose(t)
	var span := lerpf(1.0, extension, t)
	box.size = Vector3(width * span, height, HALF_DEPTH * 2.)
	panel.transform = Transform3D(Basis.from_scale(Vector3(span, 1, 1)), Vector3.ZERO) * rest.inverse()


func obstructed(t: float, feet: Vector3) -> bool:
	return clearance(t, feet) < 0.


func clearance(t: float, feet: Vector3) -> float:
	var local := pose(t).affine_inverse() * feet
	if local.y > height * 0.5 or local.y + BODY_HEIGHT < -height * 0.5:
		return INF
	var dx := maxf(0, absf(local.x) - width * lerpf(1.0, extension, t) * 0.5)
	var dz := maxf(0, absf(local.z) - HALF_DEPTH)
	return sqrt(dx * dx + dz * dz) - RADIUS


# Distance to a fixed capsule changes by at most the travel of the panel.
# Subdivide only ambiguous intervals, so even a long tick tests the arc.
func sweeps(feet: Vector3, a: float, b: float, margin := 0.) -> bool:
	var start := clearance(a, feet) - margin
	var end := clearance(b, feet) - margin
	if start < 0. and margin == 0.:
		# A body already touching the leaf can still reverse it away.
		return end <= start or clearance(lerpf(a, b, .5), feet) < start
	return _crosses(feet, a, b, margin, start, end)


func _crosses(feet: Vector3, a: float, b: float, margin: float, start: float, end: float) -> bool:
	if start < 0. or end < 0.:
		return true
	var travel_limit := absf(b - a) * _travel_bound
	if start + end >= travel_limit:
		return false
	var mid := (a + b) * .5
	var gap := clearance(mid, feet) - margin
	if travel_limit < .001:
		return gap < 0.
	return _crosses(feet, a, mid, margin, start, gap) or _crosses(feet, mid, b, margin, gap, end)
