extends RefCounted

# The campus packer joins all the pieces of each bicycle. Split the connected
# islands of the actual mesh, preserving every triangle, UV and material.
# Measurements are from bicycle() in wayfinding.py and bike() in
# athletics_detail.py. Both frames are rotated to rider-local +Z forward.
const CycleGeometry := preload("res://game/main/activities/cycling/cycle_geometry.gd")
enum Part { FRAME, FRONT, REAR, CRANK, LEFT, RIGHT }
const ROAD_AXLE := Vector3(0, 0.289, -0.129)
const FIXED_AXLE := Vector3(0, 0.331, -0.058)
const FLYWHEEL := Vector3(0, 0.404, 0.456)
const ROAD_HUB := Vector3(0, 0.348, 0.562)
const STREET_SCALE := CycleGeometry.RADIUS / ROAD_HUB.y

var parts: Dictionary[int, ArrayMesh] = {}
var pivots: Dictionary[int, Vector3] = {}
var fixed := false
var rest_angle: float


func _init(stationary: bool) -> void:
	fixed = stationary
	pivots[Part.FRAME] = Vector3.ZERO
	pivots[Part.FRONT] = FLYWHEEL if fixed else ROAD_HUB
	if not fixed:
		pivots[Part.REAR] = ROAD_HUB * Vector3(1, 1, -1)
	pivots[Part.CRANK] = FIXED_AXLE if fixed else ROAD_AXLE
	for side: float in [1.0, -1.0]:
		var offset := Vector3(side * 0.14, -side * 0.134, -0.113) if fixed else Vector3(0.151, 0.129, -0.067) * side
		pivots[Part.LEFT if side > 0 else Part.RIGHT] = pivots[Part.CRANK] + offset
	var arm := pivots[Part.LEFT] - pivots[Part.CRANK]
	rest_angle = atan2(arm.z, arm.y)


func prepare(mesh: Mesh) -> void:
	if not parts.is_empty():
		return
	var arrays := mesh.surface_get_arrays(0)
	var rotation := Basis(Vector3.UP, PI if fixed else -PI * 0.5)
	var vertices: PackedVector3Array = Transform3D(rotation, Vector3.ZERO) * arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = Transform3D(rotation, Vector3.ZERO) * arrays[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var buckets: Dictionary[int, Array] = {}
	for part in pivots:
		buckets[part] = []
	var groups := _classify(vertices, indices)
	for index in indices:
		buckets[groups[vertices[index]]].append(index)
	for part in pivots:
		var points := PackedVector3Array()
		var fitted := PackedVector3Array()
		var directions := PackedVector3Array()
		var texture := PackedVector2Array()
		var triangles := PackedInt32Array()
		var vertex_map: Dictionary[int, int] = {}
		for index: int in buckets[part]:
			if not vertex_map.has(index):
				vertex_map[index] = points.size()
				var v := vertices[index]
				var local := v - pivots[part]
				points.append(local)
				fitted.append(_fit(part, v))
				directions.append(normals[index])
				texture.append(uv[index])
			triangles.append(vertex_map[index])
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = points
		data[Mesh.ARRAY_NORMAL] = directions
		data[Mesh.ARRAY_TEX_UV] = texture
		data[Mesh.ARRAY_INDEX] = triangles
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = fitted
		shape[Mesh.ARRAY_NORMAL] = directions
		var result := ArrayMesh.new()
		result.add_blend_shape("RiderFit")
		result.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [shape])
		result.surface_set_material(0, mesh.surface_get_material(0))
		parts[part] = result


# Weld position keys only for classification. The render geometry retains
# separate vertices at hard edges. Merge smaller islands into the larger one.
func _classify(vertices: PackedVector3Array, indices: PackedInt32Array) -> Dictionary[Vector3, int]:
	var owner: Dictionary[Vector3, int] = {}
	var islands: Dictionary[int, Array] = {}
	for i in range(0, indices.size(), 3):
		var id := owner.get(vertices[indices[i]], i) as int
		if not islands.has(id):
			islands[id] = []
		for j in 3:
			var point := vertices[indices[i + j]]
			if not owner.has(point):
				owner[point] = id
				islands[id].append(point)
			elif id != owner[point]:
				var old := owner[point]
				if islands[old].size() > islands[id].size():
					var tmp := id
					id = old
					old = tmp
				for key in islands[old]:
					owner[key] = id
				islands[id].append_array(islands[old])
				islands.erase(old)
	for island: Array in islands.values():
		var bounds := AABB(island[0], Vector3.ZERO)
		for point in island:
			bounds = bounds.expand(point)
		var part := _part_for(bounds.get_center())
		for point in island:
			owner[point] = part
	return owner


func _part_for(center: Vector3) -> Part:
	for part: int in [Part.LEFT, Part.RIGHT]:
		if center.distance_to(pivots[part]) < (0.045 if fixed else 0.005):
			return part as Part
	var axle := pivots[Part.CRANK]
	# The chainring and axle rotate about X together with the two arms.
	if (center - axle).slide(Vector3.RIGHT).length() < 0.004:
		return Part.CRANK
	var rod := Vector3(0.097, 0.067, 0.0565) if fixed else Vector3(0.0955, 0.0645, 0.0335)
	if (center - axle).abs().distance_to(rod) < 0.004:
		return Part.CRANK
	if fixed:
		return Part.FRONT if center.distance_to(FLYWHEEL) < 0.004 else Part.FRAME
	var wheel := Part.FRONT if center.z > 0 else Part.REAR
	var radial := (center - pivots[wheel]).slide(Vector3.RIGHT)
	var spoke := absf(absf(center.x) - 0.022) < 0.002 and absf(radial.length() - 0.165) < 0.003
	var reflector := radial.distance_to(Vector3(0, 0.119, 0.167)) < 0.003
	if radial.length() < 0.004 or spoke or reflector:
		return wheel
	return Part.FRAME


# Fit the mapped bike to the same saddle, grips, crank and hubs used by IK.
# Interpolate between these coordinates and the unmodified campus geometry
# while boarding, then reverse that adjustment on parking.
func _fit(part: Part, v: Vector3) -> Vector3:
	var local := v - pivots[part]
	match part:
		Part.FRONT, Part.REAR:
			return local * (0.78 if fixed else STREET_SCALE)
		Part.LEFT, Part.RIGHT:
			var top := 0.0155 if fixed else 0.0185
			return local * Vector3(0.78, CycleGeometry.PLATFORM / top, 0.85)
		Part.CRANK:
			# The trainer mesh parks both pedals behind the axle. Extend
			# the right crank forward to oppose the left under load.
			# Its cylinder has rings at radius 0.115, well between the
			# two ends of the arm. Keep that hub concentric.
			if fixed and local.x < 0 and absf(local.slide(Vector3.RIGHT).length() - 0.115) > 0.01:
				local = local.rotated(Vector3.RIGHT, 2 * atan2(0.113, 0.134))
			var radius := (pivots[Part.LEFT] - pivots[Part.CRANK]).slide(Vector3.RIGHT).length()
			return local * Vector3(0.78, CycleGeometry.ARM / radius, CycleGeometry.ARM / radius)
	if fixed:
		var top := smoothstep(0.72, 1.0, v.y)
		var bar := smoothstep(-0.04, 0.20, v.z)
		# The cardio machine's hooks normally curl towards the knees.
		# Flare the open ends forward while preserving the silver grips.
		var hook := smoothstep(1.09, 1.13, v.y) * smoothstep(.119, .175, absf(v.x))
		hook *= 1.0 - smoothstep(.105, .232, v.z)
		return Vector3(v.x * .785 + signf(v.x) * .043 * hook,
				v.y * .785 + top * lerpf(-.061, .022 + CycleGeometry.BAR_RISE, bar),
				.0975 + v.z * .785 + top * .057 + .105 * hook)
	# Fold the kickstand up as the rider takes the bike off the stand.
	if v.x > 0.12 and v.z < -0.52 and v.y < 0.03:
		v = Vector3(0.097, 0.32, -0.82) + (v - Vector3(0.224, 0.003, -0.591))
	# Fit the basket as a rigid piece so its walls and cargo stay upright.
	if v.z > 0.376 and v.y > 0.73:
		return Vector3(v.x * 0.757, v.y * STREET_SCALE - 0.025, v.z * STREET_SCALE + 0.103)
	var post := smoothstep(0.72, 0.94, v.y)
	# Include the flared ends of the swept-back grips in the same
	# transform as the centres. The saddle stops behind this split.
	var bars := smoothstep(-.072, .028, v.z)
	var center := 1.0 - smoothstep(0.02, 0.42, absf(v.z + 0.129))
	var offset := lerpf(0.081, 0.103, smoothstep(-0.54, 0.54, v.z)) + center * 0.073
	var grips := lerpf(0.12, 0.301, smoothstep(0.93, 1.125, v.y))
	var z := STREET_SCALE * v.z + lerpf(offset, lerpf(0.133, grips, bars), post)
	var y := STREET_SCALE * v.y + post * bars * CycleGeometry.BAR_RISE + center * 0.015 * (1.0 - post) - post * lerpf(0.056, 0.032, bars)
	return Vector3(v.x * 0.757, y, z)
