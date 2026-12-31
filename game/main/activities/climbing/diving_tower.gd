## Local coordinates of the welded ladder in tools/tracen/sports/pool.py.
## Both sections share the same centreline. The gap at the splice is 342 mm.
extends RefCounted

const HOST := "Natatorium • two diving platforms and springboard"
const DECK := 1.661
const MIDDLE := 4.8825
const SIDE_OFFSET := 1.24
const TOP := 8.0145
const X := -10.61
const Z := 2.70
const HALF := .36
const RADIUS := .019
const RUNG_COUNT := 22

var host: MeshInstance3D
var body: StaticBody3D


static func rung(index: int) -> float:
	return (4.751 if index < 11 else 7.883) - (10 - index % 11) * .279


func bind(campus: Node3D) -> void:
	for child in campus.get_children():
		if child is MeshInstance3D and child.get_meta("source_name", "") == HOST:
			host = child
			break
	if not host:
		return
	# The campus area filter omits the stainless bars. Keep the opening
	# between the uprights clear so a capsule can step over the last rung.
	body = StaticBody3D.new()
	body.name = "DivingLadder"
	body.add_to_group("no_auto_step")
	host.add_child(body)
	var bar := CylinderShape3D.new()
	bar.height = HALF * 2.0
	bar.radius = RADIUS
	for i in RUNG_COUNT:
		var shape := CollisionShape3D.new()
		shape.shape = bar
		shape.rotation.x = PI * .5
		shape.position = Vector3(X, rung(i), Z)
		body.add_child(shape)
	var upright := CylinderShape3D.new()
	upright.height = 4.06
	upright.radius = .034
	for height: float in [4.751, 7.883]:
		for sign_z: float in [-1, 1]:
			var shape := CollisionShape3D.new()
			shape.shape = upright
			shape.position = Vector3(-10.6035, height - .94, Z + HALF * sign_z)
			shape.rotation.z = -atan(.015 / upright.height)
			body.add_child(shape)
