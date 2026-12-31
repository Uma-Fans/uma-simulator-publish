extends RefCounted

const MeshLods := preload("res://game/main/campus/mesh_lods.gd")

const BookVolume := preload("res://game/main/activities/furniture/books/book_volume.gd")
const OPEN := ["Study/botanical plates", "Study/pacing charts", "Study/field journal"]

var _pairs: Dictionary[Vector3i, MeshInstance3D] = {}
var _cache: Dictionary[Mesh, Dictionary] = {}
var _materials: PackedStringArray


func bind(campus: Node3D) -> void:
	_materials = campus.get_meta("material_names", PackedStringArray())
	_cache.clear()
	_pairs.clear()
	var tables: Array[MeshInstance3D] = []
	var articles: Array[MeshInstance3D] = []
	var arranged: Dictionary[Mesh, Mesh] = {}
	for child in campus.get_children():
		if not child is MeshInstance3D or not child.mesh:
			continue
		if child.mesh.resource_name.begins_with("Bindings"):
			_pairs[_key(child.global_position)] = child
		elif child.mesh.resource_name.begins_with("Study"):
			var label: String = child.mesh.resource_name.get_basename().replace("   /   ", "/")
			if label == "Study table/pegged maple and ash":
				tables.append(child)
			elif label in OPEN or label == "Study/bound volumes":
				articles.append(child)
		elif child.mesh.resource_name.contains("gallery rooms") or child.mesh.resource_name.begins_with("Garden"):
			var label: String = child.mesh.resource_name.get_basename().replace("   /   ", "/").replace("  /  ", "/")
			if label == "Garden/reading pile" or label.ends_with("/Twin/gallery rooms"):
				if not arranged.has(child.mesh):
					arranged[child.mesh] = _arrange(child.mesh, label == "Garden/reading pile")
				child.mesh = arranged[child.mesh]
	for article in articles:
		_present(article, tables)


# The study tables seat six. Slide the existing journal and stack toward
# the short ends or between two chairs before the scene becomes interactive.
# Keep the whole arrangement, including pencils and notes, on its own top.
func _present(article: MeshInstance3D, tables: Array[MeshInstance3D]) -> void:
	for desk in tables:
		var pose := desk.global_transform.affine_inverse() * article.global_transform
		var p := pose.origin
		if absf(p.x) > 1.55 or absf(p.z) > .58 or absf(p.y - .788) > .001:
			continue
		var top := desk.get_aabb().grow(-.014)
		var bounds := Transform3D(pose.basis, Vector3.ZERO) * article.get_aabb()
		var x := (-1.0 if p.x < 0 else 1.0) * (1.48 if absf(p.x) > .65 else .56)
		p.x = clampf(x, top.position.x - bounds.position.x, top.end.x - bounds.end.x)
		p.z = clampf(signf(p.z) * .50, top.position.z - bounds.position.z, top.end.z - bounds.end.z)
		var old := article.global_transform
		article.global_position = desk.to_global(p)
		# pack_campus places the collision body immediately after the prop.
		var next := article.get_index() + 1
		if next < article.get_parent().get_child_count():
			var body := article.get_parent().get_child(next) as StaticBody3D
			if body and body.global_transform.is_equal_approx(old):
				body.global_transform = article.global_transform
		return


# The room mesh includes its furniture and contents. A new mesh shared by
# like rooms preserves the packed copy. Collision omits both small details.
func _arrange(mesh: Mesh, garden: bool) -> Mesh:
	if mesh.get_surface_count() != 1:
		return mesh
	var data := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	if garden:
		_set_aside_pencil(points, data[Mesh.ARRAY_TEX_UV])
	else:
		_lower_twin_books(points, data[Mesh.ARRAY_NORMAL])
	data[Mesh.ARRAY_VERTEX] = points
	var result := ArrayMesh.new()
	result.resource_name = mesh.resource_name
	var levels: Array = mesh.get("_surfaces")[0].get("lods", [])
	var lods := MeshLods.split(levels, points.size(), [data[Mesh.ARRAY_INDEX]])
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], lods[0])
	result.surface_set_material(0, mesh.surface_get_material(0))
	return result


# roofscape.notes lays a pencil across the cover. Rest those two wooden
# pieces beside the pile so they stay on the table during a loan.
func _set_aside_pencil(points: PackedVector3Array, uv: PackedVector2Array) -> void:
	var wood := [_materials.find("Terrace • honey chestnut"), _materials.find("Joinery • walnut")]
	var low := INF
	for i in points.size():
		if int(uv[i].x) in wood:
			low = minf(low, points[i].y)
	if low < .11 or low > .111:
		return
	for i in points.size():
		if int(uv[i].x) in wood:
			points[i] += Vector3(0, -low, .124)


# residences.writing_corner puts every volume above a 1.474 m shelf.
# Lay one on the empty front corner, clear of the desk light and notepad.
# Rotate the cover and spine label together, retaining their original size.
func _lower_twin_books(points: PackedVector3Array, normals: PackedVector3Array) -> void:
	for side: float in [-1.0, 1.0]:
		var shelf := _region(Vector3(side * 2.095, 1.62, -2.945), Vector3(.299, .299, .074))
		var turn := Basis(Vector3.RIGHT, side * PI * .5)
		var ids := PackedInt32Array()
		var box: AABB
		for i in points.size():
			if not shelf.has_point(points[i]):
				continue
			var v := turn * points[i]
			box = AABB(v, Vector3.ZERO) if ids.is_empty() else box.expand(v)
			ids.append(i)
		# The volume and label each have 24 vertices. Leave other shapes alone.
		if ids.size() != 48:
			continue
		var offset := _twin_corner(side) - box.get_center()
		for i in ids:
			points[i] = turn * points[i] + offset
			normals[i] = turn * normals[i]


func _twin_corner(side: float) -> Vector3:
	return Vector3(side * 1.753, .8135 + .071 * .5, -4.044)


func _key(p: Vector3) -> Vector3i:
	return Vector3i((p * 1000.0).round())


# Resolve the placement hint to an individual mesh region before indexing
# the spot. A matching case without a visible binding cannot offer a book.
func resolve(spot: Dictionary) -> bool:
	var host: MeshInstance3D = spot.host
	var label := host.mesh.resource_name.get_basename().replace("   /   ", "/").replace("  /  ", "/")
	var hint := host.to_local(spot.point)
	if label == "Stacks/double bay in ash":
		# The case and its six separate pairs of book rows share a rotation.
		# Look for the middle pair on this side as built by reading_room.case.
		var pair := Vector3(signf(hint.x) * .556, .84605, 0)
		host = _pairs.get(_key(host.to_global(pair)))
		if not host:
			return false
		hint = Vector3.ZERO
	var key := Vector2i(roundi(hint.x * 10), roundi(hint.z * 10))
	if not _cache.has(host.mesh):
		_cache[host.mesh] = {}
	var parts := _cache[host.mesh]
	if not parts.has(key):
		parts[key] = _part(host.mesh, label, hint)
	if parts[key].is_empty():
		return false
	var book := BookVolume.new(host, parts[key], spot.host)
	spot.book = book
	spot.point = book.transform.origin
	if book.upright:
		spot.shelf = true
		spot.forward = book.transform.basis.x.normalized()
	return true


# Split at the natural gaps between neighbouring bindings or stacked covers.
# Use a shared selection per mesh and slot, then build the two draw surfaces
# only during the actual loan. No connected-components pass on the whole map.
func _part(mesh: Mesh, label: String, hint: Vector3) -> Dictionary:
	if mesh.get_surface_count() != 1:
		return {}
	var data := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	if ids.is_empty() or uv.size() != points.size():
		return {}
	var box: AABB
	var upright := false
	var opened := false
	var axes := Basis.IDENTITY
	var side := signf(hint.x)
	var start := 0
	if label == "Stacks/double bay in ash" or label in ["Rare volumes", "Bound periodicals", "Reference shelf"]:
		upright = true
		axes = _shelf_axes(Vector3.FORWARD)
		box = _binding(points, uv, ids, label == "Stacks/double bay in ash", hint.x)
	elif label.contains("/Single/"):
		# residences.shared_rooms, the upper book on the small bedside unit.
		box = _region(Vector3(.189 * side, .967, -.57), Vector3(.348, .042, .3))
		axes = Basis(Vector3.UP, .375 + PI * .5)
	elif label.ends_with("/Twin/gallery rooms"):
		axes = Basis(Vector3.UP, PI) if side < 0 else Basis.IDENTITY
		box = _region(_twin_corner(side), Vector3(.299, .072, .269))
	elif label.ends_with("/Maple desks, stationery, books and art"):
		upright = true
		axes = _shelf_axes(side * Vector3.RIGHT)
		box = _region(Vector3(side * 2.079, .98, -2.851), Vector3(.26, .35, .059))
	elif label.ends_with("/Study/library alcove"):
		upright = true
		axes = _shelf_axes(side * Vector3.RIGHT)
		var row := -1.482 if hint.z > -2 else -2.667
		box = _region(Vector3(side * 1.829, 1.09, row), Vector3(.30, .33, .09))
	elif label.ends_with("/Geometry notes"):
		opened = true
		axes = Basis(Vector3.UP, PI * .5)
		box = _region(Vector3(-.04, .76, -.02), Vector3(.32, .034, .43))
	elif label in OPEN:
		opened = true
		axes = Basis(Vector3.UP, PI)
		box = _region(Vector3(0, .023, .01), Vector3(.347, .05, .288))
	elif label == "Study/bound volumes":
		# _stack emits each volume beginning with the box of page edges.
		# Taking the final run keeps the gilt on the lower cover in place.
		var edges := _materials.find("Pages • cut edges")
		start = _last_run(ids, uv, edges)
		if start < 0:
			return {}
		box = mesh.get_aabb().grow(.001)
		axes = Basis(Vector3.UP, PI * .5 + _desk_angle(points, ids, box, start))
	elif label == "Garden/reading pile":
		# Top blue notebook, including its title but excluding the bookmark below.
		box = _region(Vector3(0, .097, 0), Vector3(.33, .048, .28))
		while start < ids.size() and absf(points[ids[start]].y - .074) > .00001:
			start += 3
		axes = Basis(Vector3.UP, .238 + PI * .5)
	elif label.ends_with("/Exercise books"):
		var top := mesh.get_aabb().end.y
		box = _region(Vector3(0, top - .011, -.14), Vector3(.46, .0221, .338))
		axes = Basis(Vector3.UP, _desk_angle(points, ids, box, 0))
	elif label.ends_with("/Stationery"):
		# classwork.other_work also emits pencil pouches with this label.
		if mesh.get_aabb().size.y > .03:
			return {}
		box = _region(Vector3(.021, .76, -.13), Vector3(.31, .021, .23))
		axes = Basis(Vector3.UP, -.104)
	else:
		return {}
	if box.size.is_zero_approx():
		return {}
	return _collect(points, ids, start, box, axes, upright, opened)


func _region(center: Vector3, extent: Vector3) -> AABB:
	return AABB(center - 0.5 * extent, extent)


func _shelf_axes(width: Vector3) -> Basis:
	return Basis(width, Vector3.UP.cross(width), Vector3.UP)


func _last_run(ids: PackedInt32Array, uv: PackedVector2Array, material: int) -> int:
	for i in range(ids.size() - 3, -1, -3):
		if int(uv[ids[i]].x) == material:
			while i > 0 and int(uv[ids[i - 3]].x) == material:
				i -= 3
			return i
	return -1


# Main cases have page blocks between two thin boards. Smaller atelier cases
# have a single solid cover box and gilt strips. Find a horizontal face with
# the expected depth and thickness on the accessible row, ignoring leaners.
func _binding(v: PackedVector3Array, uv: PackedVector2Array, ids: PackedInt32Array,
		library: bool, target: float) -> AABB:
	var edge_id := _materials.find("Pages • cut edges")
	var best := .16
	var selected := AABB()
	for i in range(0, ids.size(), 3):
		var a := v[ids[i]]
		if library:
			if int(uv[ids[i]].x) != edge_id or absf(a.y - .00275) > .00001:
				continue
		elif absf(a.y - .873) > .002 and absf(a.y - .819667) > .0001:
			continue
		var b := v[ids[i + 1]]
		var c := v[ids[i + 2]]
		if absf(a.y - b.y) + absf(a.y - c.y) > .00001:
			continue
		var face := AABB(a, Vector3.ZERO).expand(b).expand(c)
		if face.size.x < .021 or face.size.x > .076:
			continue
		if library:
			if absf(face.position.z + .067) > .0001 or face.size.z < .14:
				continue
		elif absf(face.size.z - .252) > .0001:
			continue
		var score := absf(face.get_center().x - target)
		if score < best:
			var slip := .0031 if library else .00025
			var base := Vector3(face.position.x - slip, a.y - .003, -.14)
			selected = AABB(base, Vector3(face.size.x + 2.0 * slip, .302, .41))
			best = score
	return selected


# Find a long horizontal edge on a swivelled book. Its axial direction in
# the imported mesh records the actual yaw of that copy.
func _desk_angle(v: PackedVector3Array, ids: PackedInt32Array, box: AABB, start: int) -> float:
	for i in range(start, ids.size(), 3):
		for j in 3:
			var a := v[ids[i + j]]
			var b := v[ids[i + (j + 1) % 3]]
			var line := b - a
			if absf(line.x) > .21 and absf(line.z) < .077 and box.has_point(a) and box.has_point(b):
				return atan(-line.z / line.x)
	return 0.0


func _collect(points: PackedVector3Array, ids: PackedInt32Array, start: int,
		box: AABB, axes: Basis, upright: bool, opened: bool) -> Dictionary:
	var selected := PackedInt32Array()
	var bounds: AABB
	for i in range(start, ids.size(), 3):
		var a := points[ids[i]]
		if not box.has_point(a):
			continue
		var b := points[ids[i + 1]]
		var c := points[ids[i + 2]]
		if not box.has_point(b) or not box.has_point(c):
			continue
		if selected.is_empty():
			bounds = AABB(a * axes, Vector3.ZERO)
		selected.append(i)
		bounds = bounds.expand(a * axes).expand(b * axes).expand(c * axes)
	if selected.size() < 12 or bounds.size.x < .12 or bounds.size.z < .13:
		return {}
	return {"frame": Transform3D(axes, axes * bounds.get_center()), "size": bounds.size,
			"upright": upright, "open": opened, "triangles": selected}
