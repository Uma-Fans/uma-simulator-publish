# Run with --headless --fixed-fps 60. Inspect one of each linked packed meal.
extends "res://tools/walk/walk_driver.gd"

const FurnitureIndex := preload("res://game/main/activities/furniture/furniture_index.gd")
const MealProps := preload("res://game/main/activities/furniture/meals/meal_props.gd")
var props := MealProps.new()
var facing := Node3D.new()


func _run() -> void:
	var campus := preload("res://game/main/campus/region_index.gd").instantiate()
	root.add_child(campus)
	var furniture := FurnitureIndex.new()
	furniture.bind(campus)
	root.add_child(facing)
	props.bind(facing)
	var groups := {}
	for place in furniture.spots:
		if place.kind == "eat":
			if not groups.has(place.serving):
				groups[place.serving] = []
			groups[place.serving].append(place)
	_check(groups.size() == 3, "three packed recipes")
	for group in groups.values():
		_check(group.size() >= 2, "at least two settings per shared recipe")
		if group.size() >= 2:
			_serve(group[0], group[1].tray)
	print("Meal meshes %d/%d checks passed" % [checks - failed, checks])
	quit(1 if failed else 0)


# Sample the first, middle and final triangle from the extracted object
# in tray space. They must match original rendered triangles within 0.1 mm.
func _from_tray(place: Dictionary, item: MeshInstance3D) -> bool:
	var data: Array = place.serving.surface_get_arrays(0)
	var before: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var after: PackedVector3Array = item.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var local: Transform3D = place.tray.global_transform.affine_inverse() * item.global_transform
	for i in [0, floori(after.size() / 6.0) * 3, after.size() - 3]:
		var a: Vector3 = local * after[i]
		var b: Vector3 = local * after[i + 1]
		var c: Vector3 = local * after[i + 2]
		var match_found := false
		for j in range(0, indices.size(), 3):
			if a.distance_to(before[indices[j]]) < .0001 and b.distance_to(before[indices[j + 1]]) < .0001 \
					and c.distance_to(before[indices[j + 2]]) < .0001:
				match_found = true
				break
		if not match_found:
			return false
	return true


# Evaluate the two baked endpoints directly, even with the headless renderer.
func _hinge(recipe: String) -> void:
	var mesh := props.sticks.mesh
	_check(props.sticks.get_blend_shape_count() == 1, "one opening target per pair")
	if props.sticks.get_blend_shape_count() != 1:
		return
	var rest: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var spread: PackedVector3Array = mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
	var pivot := MealProps.MealMesh.HANDLE + Vector3.BACK * .005
	var fixed := 0
	var moved := 0
	var radius_error := 0.
	var chord_error := 0.
	var lift := 0.
	# A separating plane gives a conservative bound on every triangle at
	# every weight. Both morphing and triangle interpolation are linear.
	var axis := Vector3(-.012, -.32, 1.).normalized()
	var fixed_edge := -INF
	var moving_edge := INF
	for i in rest.size():
		if rest[i].z < 0:
			fixed_edge = maxf(fixed_edge, maxf(rest[i].dot(axis), spread[i].dot(axis)))
			if rest[i].is_equal_approx(spread[i]):
				fixed += 1
			continue
		if rest[i].distance_to(spread[i]) > .001:
			moved += 1
		var radius := rest[i].distance_to(pivot)
		radius_error = maxf(radius_error, absf(radius - spread[i].distance_to(pivot)))
		chord_error = maxf(chord_error, radius - rest[i].lerp(spread[i], .5).distance_to(pivot))
		lift = maxf(lift, spread[i].y - rest[i].y)
		moving_edge = minf(moving_edge, minf(rest[i].dot(axis), spread[i].dot(axis)))
	var clearance := moving_edge - fixed_edge
	_check(fixed == 112 * 3 and moved == 112 * 3, "one fixed shaft, one moving shaft including gilding")
	_check(radius_error < .00001 and lift > .011 and lift < .014, "rotate about the finger and lift the tip by 12 mm")
	_check(chord_error < .00015, "intermediate blend shortens the shaft by less than 0.15 mm")
	print("%s: local tip rise %.3f mm, midpoint contraction %.3f mm, clearance %.3f mm" % [
			recipe, lift * 1000., chord_error * 1000., clearance * 1000.])
	_check(clearance > .001, "thick ends stay apart while opening")


func _sample(mouth: Vector3, turns: float, seated := 1.0) -> void:
	props.serve(mouth, props.lift_at(turns, seated), turns, seated)


func _serve(place: Dictionary, neighbor: MeshInstance3D) -> void:
	var tray: MeshInstance3D = place.tray
	facing.global_transform = Transform3D(Basis.looking_at(-place.forward), place.point)
	facing.global_position.y = place.floor
	var mouth := Vector3(-.018, 1.21, .163)
	props.begin(tray)
	_hinge(place.serving.resource_name)
	_sample(mouth, 0.0, .30)
	_check(tray.mesh == place.serving and not props.sticks.visible, "unchanged before taking hold")
	_check(props.sticks.mesh.get_faces().size() == 224 * 3 and _from_tray(place, props.sticks),
			"lacquer shafts and gilding match the tray at rest")
	# Interrupt an actual lift, then repeat it with the cached geometry.
	var pair := props.sticks.mesh
	_sample(mouth, .24)
	_check(props.sticks.visible and props.bite.visible and tray.mesh != place.serving, "carrying before cancel")
	_sample(mouth, .24, .30)
	_check(tray.mesh == place.serving and not props.sticks.visible and not props.bite.visible
			and _from_tray(place, props.sticks), "cancel returns food and both sticks")
	props.restore()
	props.begin(tray)
	_check(props.sticks.mesh == pair, "reuse recipe geometry")
	_sample(mouth, 0.0)
	var vertices := tray.mesh.get_faces().size()
	for part: MeshInstance3D in facing.find_children("*", "MeshInstance3D", true, false):
		if part.is_visible_in_tree():
			vertices += part.mesh.get_faces().size()
	_check(vertices == place.serving.get_faces().size(), "pickup conserves rendered triangles")
	for i in 4:
		_sample(mouth, i)
		_check(props.sticks.get_blend_shape_value(0) > .1, "open above the plate")
		var before := tray.mesh.get_faces().size()
		_sample(mouth, i + .11)
		_check(props.sticks.get_blend_shape_value(0) < .01, "close on the food")
		_check(props.bite.visible and _from_tray(place, props.bite), "lift a real piece for bite %d" % (i + 1))
		_check(before == tray.mesh.get_faces().size() + props.bite.mesh.get_faces().size(),
				"piece leaves this plate exactly once")
		_sample(mouth, i + .34)
		_check(props.bite.visible and props.sticks.position.distance_to(mouth) < .001, "bring bite to mouth")
		_check(props.sticks.get_blend_shape_value(0) < .01, "hold the bite until it reaches the lips")
		_sample(mouth, i + .36)
		_check(not props.bite.visible and props.sticks.position.distance_to(mouth) < .001, "release at contact")
		_sample(mouth, i + .40)
		_check(not props.bite.visible and props.sticks.get_blend_shape_value(0) > .1, "open after the bite")
		_sample(mouth, i + .55)
		_check(not props.bite.visible and neighbor.mesh == place.serving, "independent servings")
	_sample(mouth, 3.97)
	_check(not props.sticks.visible and _from_tray(place, props.sticks), "return both sticks to rest")
	_check(props.sticks.get_blend_shape_value(0) == 0., "close before returning to rest")
	props.finish_meal(tray)
	props.restore()
	_check(tray.visible and tray.get_meta("eaten", false) and tray.mesh.get_faces().size() == 4768 * 3,
			"retain original tray, dishes, rest and chopsticks")
	_check(neighbor.visible and neighbor.mesh == place.serving and not neighbor.get_meta("eaten", false),
			"linked serving left untouched")
