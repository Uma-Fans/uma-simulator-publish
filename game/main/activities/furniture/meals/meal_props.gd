extends RefCounted

const MealMesh := preload("res://game/main/activities/furniture/meals/meal_mesh.gd")
# The four physical portions remain the unit of progress. The mean period is
# also used by recording tools. The last bar stays on that clock for docking.
const BITE_TIME := 3.24
const BARS := [3.00, 3.45, 3.27, BITE_TIME]
const DURATION := MealMesh.MOUTHFULS * BITE_TIME
const GRASP := .39
const RETURN := .73
const PICK := .11
const DELIVER := .36
const DOCK := 3.814
const RELEASE := 3.868

var sticks: MeshInstance3D
var bite: MeshInstance3D
var _facing: Node3D
var _tray: MeshInstance3D
var _meal: MealMesh
var _layouts: Dictionary[Mesh, MealMesh] = {}
var _food: Array[MeshInstance3D] = []


func bind(parent: Node3D) -> void:
	_facing = parent
	sticks = MeshInstance3D.new()
	sticks.name = "Chopsticks"
	sticks.hide()
	parent.add_child(sticks)
	bite = MeshInstance3D.new()
	bite.name = "Mouthful"
	bite.hide()
	sticks.add_child(bite)
	for anchor in MealMesh.DISHES:
		var part := MeshInstance3D.new()
		part.hide()
		parent.add_child(part)
		_food.append(part)


func begin(tray: MeshInstance3D) -> void:
	restore()
	_tray = tray
	if not _layouts.has(tray.mesh):
		_layouts[tray.mesh] = MealMesh.new(tray.mesh, tray.get_parent().get_meta("material_names"))
	_meal = _layouts[tray.mesh]
	sticks.mesh = _meal.sticks
	for i in _food.size():
		_food[i].mesh = _meal.food[i]


static func turns_at(seconds: float) -> float:
	for i in BARS.size():
		if seconds < BARS[i]:
			return i + seconds / BARS[i]
		seconds -= BARS[i]
	return float(MealMesh.MOUTHFULS)


func grip() -> Vector3:
	return sticks.transform * MealMesh.HANDLE


func hold(seated: float, turns: float) -> float:
	return smoothstep(0, GRASP, seated) * (1.0 - smoothstep(RELEASE, 4.0, turns))


func _travel(seated: float, turns: float) -> float:
	# Reserve the upper part of the seat clock for returning a loaded pair.
	return smoothstep(GRASP, .97 if turns == 0.0 else RETURN, seated) * (1.0 - smoothstep(3.605, DOCK, turns))


# Pick up a horizontal pair with the fingertips before seating it in the palm.
func on_rest(seated: float, turns: float) -> float:
	return 1.0 - _travel(seated, turns)


func aperture(turns: float, seated: float) -> float:
	var cycle := fposmod(turns, 1.0)
	var pinch := smoothstep(.062, PICK, cycle) - smoothstep(DELIVER, .414, cycle)
	# The tips close gently while waiting, then open over the next piece.
	var ease := smoothstep(.46, .64, cycle) - smoothstep(.86, 1, cycle)
	var park := smoothstep(3.56, 3.74, turns)
	return (1.0 - pinch - .76 * ease) * (1.0 - park) * _travel(seated, turns)


func lift_at(turns: float, seated: float) -> float:
	var cycle := fposmod(turns, 1.0)
	var arc := smoothstep(PICK, .332, cycle) - smoothstep(.39, .627, cycle)
	return arc * smoothstep(RETURN, 1, seated)


# All endpoints are in facing space. The seat clock runs backwards on E
# while the bite clock freezes. Return food first, then dock empty sticks.
func serve(mouth: Vector3, lift: float, turns: float, seated: float) -> Vector3:
	var plate := _facing.global_transform.affine_inverse() * _tray.global_transform
	var rest := plate.translated_local(MealMesh.TIPS)
	var index := mini(floori(turns), MealMesh.MOUTHFULS - 1)
	var cycle := fposmod(turns, 1.0)
	var picked := _travel(seated, turns)
	sticks.set_blend_shape_value(0, aperture(turns, seated))
	if picked <= 0.0:
		sticks.transform = rest
		_dock(turns >= DOCK)
		return grip()
	var source := plate * _meal.centers[index]
	# Traverse between pieces above the dish, not through it. End both
	# sides of the cycle on exactly the same hover point.
	var next := mini(index + 1, MealMesh.MOUTHFULS - 1)
	source = source.lerp(plate * _meal.centers[next], smoothstep(.66, .97, cycle))
	var wait := 1.0 - smoothstep(.0, .085, cycle) + smoothstep(.39, .61, cycle)
	var float_height := .044 + .006 * sin(TAU * cycle)
	var hover := Vector3(-.022, float_height, -.036) * wait
	var tip := (source + hover).lerp(mouth, lift)
	var retract := smoothstep(DELIVER, .48, cycle) * (1 - smoothstep(.48, .63, cycle))
	tip += Vector3(-.018, .034, .012) * sin(PI * lift)
	tip += Vector3(-.026, -.007, .054) * retract * smoothstep(RETURN, 1, seated)
	var held := Transform3D(_angle(lift).scaled(plate.basis.get_scale()), tip)
	sticks.transform = rest.interpolate_with(held, picked)
	sticks.position.y += .049 * sin(PI * picked)
	sticks.show()
	var consumed := turns >= index + DELIVER
	var loaded := turns >= index + PICK and not consumed and seated > RETURN
	bite.mesh = _meal.pieces[index]
	bite.basis = _angle(0).inverse() * plate.basis.orthonormalized()
	bite.visible = loaded
	_tray.mesh = _meal.plates[index + int(loaded or consumed)]
	var progress := (index + smoothstep(.18, .52, cycle)) / MealMesh.MOUTHFULS
	_portions(plate, progress * smoothstep(GRASP, .94, seated))
	return grip()


func _angle(lift: float) -> Basis:
	# +X runs from tips to butt. Keep the tail in front of the cheek
	# and outside the nose as the narrow end meets the lips.
	var axis := Vector3(-.59, .68, -.65).lerp(Vector3(-.83, -.26, .52), lift).normalized()
	var up := Vector3.UP.slide(axis).normalized()
	return Basis(axis, up, axis.cross(up))


# A bite is lifted intact. Reduce the rest of the entrée and the contents
# of each bowl toward its own base while leaving all porcelain in place.
func _portions(plate: Transform3D, progress: float) -> void:
	for i in _food.size():
		var anchor: Vector3 = MealMesh.DISHES[i]
		var width := 1.0 - progress * (.46 if i == 0 else .17)
		var amount := Vector3(width, 1.0 - progress, width)
		amount *= 1.0 - smoothstep(.77, 1.0, progress)
		_food[i].visible = amount.y > .001
		if _food[i].visible:
			var base := plate.translated_local(anchor).scaled_local(amount)
			_food[i].transform = base.translated_local(-anchor)


func finish_meal(tray: MeshInstance3D) -> void:
	tray.mesh = _meal.cleared
	tray.set_meta("eaten", true)
	restore()


func _dock(done := false) -> void:
	if is_instance_valid(_tray) and _meal and not _tray.get_meta("eaten", false):
		if _tray.mesh in _meal.plates or _tray.mesh == _meal.cleared:
			_tray.mesh = _meal.cleared if done else _meal.original
	sticks.hide()
	bite.hide()
	for part in _food:
		part.hide()


func restore() -> void:
	_dock()
	_tray = null
	_meal = null
