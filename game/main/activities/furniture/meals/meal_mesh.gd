extends RefCounted

# The three packed lunches share the same lacquer tray, dishes and sticks.
# Positions are tray-local metres in the axes of tools/tracen/dining/trays.py
# converted from Blender (x, y, z) to Godot (x, z, -y).
const TIPS := Vector3(-.114, .023, .106)
# The shafts drop 9 mm from tip to butt over 228 mm, 10 mm apart.
const HANDLE := Vector3(.146, -.146 * .009 / .228, 0)
const MOUTHFULS := 4
const DISHES := [
	Vector3(0, .02, -.014), Vector3(-.147, .03, .037), Vector3(-.146, .031, -.074),
	Vector3(.151, .033, -.074), Vector3(.151, .022, .037),
]

var original: Mesh
var cleared: Mesh
var sticks: Mesh
var pieces: Array[Mesh] = []
var centers := PackedVector3Array()
var plates: Array[Mesh] = []
var food: Array[Mesh] = []


func _init(mesh: Mesh, names: PackedStringArray) -> void:
	original = mesh
	var data := mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var dishes := PackedInt32Array()
	var utensils := PackedInt32Array()
	var sides: Array[PackedInt32Array] = []
	for dish in DISHES:
		sides.append(PackedInt32Array())
	var portions: Array[PackedInt32Array] = []
	for i in MOUTHFULS:
		portions.append(PackedInt32Array())
	var cubes := 0
	for offset in range(0, indices.size(), 3):
		var tri := indices.slice(offset, offset + 3)
		var p := (points[tri[0]] + points[tri[1]] + points[tri[2]]) / 3.0
		var label := names[int(uv[tri[0]].x)]
		if p.z > .093 and label in ["Lunch • black lacquer", "Gilt • polished rim"]:
			utensils.append_array(tri)
		elif _tableware(label, p):
			dishes.append_array(tri)
		else:
			var piece := -1
			if mesh.resource_name.begins_with("Vegetable") and label == "Café • custard":
				# Four diced vegetables. Each closed box has twelve triangles.
				piece = floori(cubes / 12.0)
				cubes += 1
			elif mesh.resource_name.begins_with("Rolled") and (label == "Lunch • egg" or (label == "Café • squash" and p.z > .02)):
				piece = roundi((p.x + .051) / .028)
			elif mesh.resource_name.begins_with("Grilled") and p.z > .009 and p.x > 0.0:
				if label == "Café • squash":
					piece = 0 if p.x < .040 else 2
				elif label == "Café • tomato":
					piece = 1 if p.x < .050 else 3
			if piece >= 0 and piece < MOUTHFULS:
				portions[piece].append_array(tri)
			else:
				sides[_dish(p)].append_array(tri)
	sticks = _part(data, utensils, TIPS, true)
	for side in sides:
		food.append(_part(data, side, Vector3.ZERO))
	for portion in portions:
		var bounds := AABB(points[portion[0]], Vector3.ZERO)
		for index in portion:
			bounds = bounds.expand(points[index])
		centers.append(bounds.get_center())
		pieces.append(_part(data, portion, bounds.get_center()))
	for eaten in MOUTHFULS:
		var remaining := dishes.duplicate()
		for i in range(eaten, MOUTHFULS):
			remaining.append_array(portions[i])
		plates.append(_part(data, remaining, Vector3.ZERO))
	plates.append(_part(data, dishes, Vector3.ZERO))
	dishes.append_array(utensils)
	cleared = _part(data, dishes, Vector3.ZERO)


func _dish(p: Vector3) -> int:
	if p.x < -.09:
		return 2 if p.z < -.018 else 1
	if p.x > .1:
		return 3 if p.z < -.016 else 4
	return 0


# A few palette entries are shared with food. Separate sesame from the soup
# bowl, tofu and lemon slices from the crockery, and gilding from the sticks.
func _tableware(label: String, p: Vector3) -> bool:
	match label:
		"Café • dark oak", "Lunch • curled maple", "Lunch • indigo motif", "Gilt • polished rim", "Lunch • cloth", "Lunch • urushi":
			return true
		"Lunch • black lacquer":
			return p.z < 0.0
		"Café • porcelain":
			return not (p.x < -.09 and p.z < -.02 and p.y > .05 or absf(p.x) < .072 and p.y > .05)
	return false


# Moving the upper stick in the plane of the tray would cross the two
# thick ends. Lift it with the index finger, opening slightly outwards too.
# Bake this once per recipe. Each diner only animates the instance weight.
func _opened(arrays: Array) -> Array:
	var pivot := HANDLE + Vector3.BACK * .005
	var turn := Basis(Vector3(0, .32, -1).normalized(), deg_to_rad(5))
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX].duplicate()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL].duplicate()
	for i in points.size():
		if points[i].z > 0:
			points[i] = pivot + turn * (points[i] - pivot)
			normals[i] = turn * normals[i]
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = points
	shape[Mesh.ARRAY_NORMAL] = normals
	return shape


func _part(data: Array, indices: PackedInt32Array, origin: Vector3, hinged := false) -> ArrayMesh:
	var arrays := data.duplicate()
	arrays[Mesh.ARRAY_INDEX] = indices
	if origin != Vector3.ZERO:
		# Rebase only the extracted vertices. The packed arrays are shared
		# between cuts and must retain their original tray-space positions.
		var points := PackedVector3Array()
		var normals := PackedVector3Array()
		var uv := PackedVector2Array()
		for i in indices:
			points.append(data[Mesh.ARRAY_VERTEX][i] - origin)
			normals.append(data[Mesh.ARRAY_NORMAL][i])
			uv.append(data[Mesh.ARRAY_TEX_UV][i])
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = null
		arrays[Mesh.ARRAY_TANGENT] = null
	var result := ArrayMesh.new()
	var shapes: Array[Array] = []
	if hinged:
		result.add_blend_shape("Open")
		result.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		shapes.append(_opened(arrays))
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes)
	result.surface_set_material(0, original.surface_get_material(0))
	return result
