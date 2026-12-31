# Run with --headless --fixed-fps 60. Check the actual map, capsule and selector.
extends "res://tools/walk/walk_driver.gd"

const BookVolume := preload("res://game/main/activities/furniture/books/book_volume.gd")
const FurnitureIndex := preload("res://game/main/activities/furniture/furniture_index.gd")
const EXPECTED := {
	"double bay in ash": 222, "Rare volumes": 8, "Bound periodicals": 24, "Reference shelf": 6,
	"botanical plates": 12, "pacing charts": 10, "field journal": 10, "bound volumes": 38,
	"Geometry notes": 10, "Stationery": 29, "Exercise books": 173, "reading pile": 5,
	"Maple desks, stationery, books and art": 16, "library alcove": 128,
	"Botany": 160, "Art": 160, "gallery rooms": 176,
}

var furniture: FurnitureIndex
var facing: Node3D
var capsule: CollisionShape3D
var clearance := PhysicsShapeQueryParameters3D.new()
var space: PhysicsDirectSpaceState3D
var distinct := {}


func _run() -> void:
	var game := _start_game()
	await _ticks(6)
	furniture = player.activity.furniture_index
	facing = player.get_node("Facing")
	capsule = player.get_node("Capsule")
	clearance.shape = capsule.shape
	clearance.collision_mask = player.collision_mask
	space = player.get_world_3d().direct_space_state
	_tabletops(game.get_node("Campus").get_child(0))
	var counts := {}
	var copies := {}
	var reachable := 0
	for spot in furniture.spots:
		if spot.kind != "read":
			continue
		var book: BookVolume = spot.book
		var label := _label(spot.host).get_file()
		counts[label] = counts.get(label, 0) + 1
		var id := [book.host, book._triangles[0]]
		var location := "%s at %s" % [label, spot.marker]
		_check(not copies.has(id), "one spot per copy " + location)
		copies[id] = true
		_check(book.available() and spot.point.is_equal_approx(book.transform.origin), "bound " + location)
		if _reachable(spot):
			reachable += 1
		else:
			_check(false, "can't select " + location)
		var variant := [book.host.mesh, book._triangles[0]]
		if not distinct.has(variant):
			distinct[variant] = true
			if label == "gallery rooms":
				_check(_twin_desk(book), "cover resting on desk " + location)
			_loan(book, location)
	_check(counts == EXPECTED, "book inventory %s" % counts)
	print("Books %d/%d reachable, %d distinct mesh selections, %d/%d checks passed" %
			[reachable, copies.size(), distinct.size(), checks - failed, checks])
	quit(1 if failed else 0)


# Test a real position on the floor in a clear capsule. An adjacent desk
# or a seat winning the prompt is a miss even if the book is within reach.
func _reachable(spot: Dictionary) -> bool:
	for radius: float in [.65, .48, .81, .97, 1.15, .35]:
		for i in 48:
			var direction: Vector3 = spot.forward.rotated(Vector3.UP, i * TAU / 48.0)
			if spot.book.upright and spot.forward.dot(direction) < .45:
				continue
			var p: Vector3 = spot.marker - direction * radius
			p.y = spot.floor
			var floor_ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * .27,
					p - Vector3.UP * .18, player.collision_mask)
			var hit := space.intersect_ray(floor_ray)
			if not hit or absf(hit.position.y - spot.floor) > .15 or hit.normal.y < .8:
				continue
			player.global_position = hit.position
			clearance.transform = capsule.global_transform.translated(Vector3.UP * .03)
			if not space.intersect_shape(clearance, 1).is_empty():
				continue
			facing.global_basis = Basis(Vector3.UP, atan2(direction.x, direction.z))
			var candidate: Dictionary = player.activity.nearby()
			if candidate.get("book") == spot.book:
				return true
	return false


func _loan(book: BookVolume, label: String) -> void:
	var host := book.host
	var original := host.mesh
	var before := host.global_transform
	host.hide()
	_check(not book.available() and book.take(player) == null, "hidden " + label)
	host.show()
	host.global_position += Vector3.UP * .1
	_check(not book.available() and book.take(player) == null, "moved " + label)
	host.global_transform = before
	var held := book.take(player)
	_check(is_instance_valid(held), "pick up " + label)
	if not held:
		return
	_check(not book.available() and not book.take(player), "no duplicate loan " + label)
	_check(held.mesh.surface_get_material(0) == original.surface_get_material(0), "material " + label)
	var original_count: int = original.surface_get_array_index_len(0)
	var left: int = host.mesh.surface_get_array_index_len(0) if host.visible else 0
	var taken: int = held.mesh.surface_get_array_len(0)
	_check(taken + left == original_count and taken == 3 * book._triangles.size(), "triangle count " + label)
	if left:
		var kept: PackedInt32Array = host.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		var all_ids: PackedInt32Array = original.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
		_check(_remainder(all_ids, book._triangles) == kept, "other objects unchanged " + label)
	_check(_matches(held, book, original), "same geometry and finish at first contact " + label)
	book.restore()
	_check(book.available() and host.mesh == original and host.global_transform == before and not held.visible,
			"put back " + label)


func _remainder(all_ids: PackedInt32Array, borrowed: PackedInt32Array) -> PackedInt32Array:
	var result := PackedInt32Array()
	var cursor := 0
	for i in all_ids.size():
		if cursor < borrowed.size() and i >= borrowed[cursor]:
			if i == borrowed[cursor] + 2:
				cursor += 1
		else:
			result.append(all_ids[i])
	return result


# The twin desk and both book rows are part of a single mesh. Check all four
# corners against actual tabletop faces after removing the selected volume.
func _twin_desk(book: BookVolume) -> bool:
	if book.upright or book._triangles.size() != 24:
		return false
	var mesh := book.host.mesh
	var data := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var kept := _remainder(data[Mesh.ARRAY_INDEX], book._triangles)
	var local := book.host.global_transform.affine_inverse() * book.transform
	var footprint := PackedVector3Array()
	for x: float in [-.5, .5]:
		for z: float in [-.5, .5]:
			footprint.append(local * (book.size * Vector3(x, -.5, z)))
	for i in range(0, kept.size(), 3):
		var a := points[kept[i]]
		var b := points[kept[i + 1]]
		var c := points[kept[i + 2]]
		if absf(a.y - .8135) + absf(b.y - .8135) + absf(c.y - .8135) > .0001:
			continue
		for j in range(footprint.size() - 1, -1, -1):
			var corner := footprint[j]
			var hit = Geometry3D.ray_intersects_triangle(corner + Vector3.UP * .01, Vector3.DOWN, a, b, c)
			if hit != null and corner.distance_to(hit) < .0001:
				footprint.remove_at(j)
	return footprint.is_empty()


func _matches(held: MeshInstance3D, book: BookVolume, original: Mesh) -> bool:
	var data := original.surface_get_arrays(0)
	var source: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var finish: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
	var part := held.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = part[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = part[Mesh.ARRAY_TEX_UV]
	var cursor := 0
	for offset in book._triangles:
		for corner in 3:
			var i := indices[offset + corner]
			if uv[cursor] != finish[i] or held.to_global(points[cursor]).distance_to(book.host.to_global(source[i])) > .0001:
				return false
			cursor += 1
	return true


func _label(node: MeshInstance3D) -> String:
	return node.mesh.resource_name.get_basename().replace("   /   ", "/").replace("  /  ", "/")


func _tabletops(campus: Node3D) -> void:
	var tables: Array[MeshInstance3D] = []
	var articles: Array[MeshInstance3D] = []
	var desks := {}
	for child in campus.get_children():
		if not child is MeshInstance3D:
			continue
		var label := _label(child)
		if label.begins_with("Study table/"):
			tables.append(child)
		elif label.begins_with("Study/"):
			articles.append(child)
		elif label.ends_with("/Writing desk"):
			desks[_desk_key(child)] = child
	var supported := 0
	for table in tables:
		var occupied: Array[AABB] = []
		for article in articles:
			var p := table.to_local(article.global_position)
			if absf(p.y - .788) > .001 or absf(p.x) > 1.8 or absf(p.z) > .71:
				continue
			var bounds := _on_top(table, article)
			for other in occupied:
				_check(not other.intersects(bounds), "overlap on table at %s" % table.global_position)
			occupied.append(bounds)
			supported += 1
	_check(supported == 80, "all 64 reading table groups and 16 letters supported")
	for spot in furniture.spots:
		if spot.kind == "read" and _label(spot.host).ends_with("/Exercise books"):
			_on_top(desks[_desk_key(spot.host)], spot.host)


func _desk_key(node: MeshInstance3D) -> String:
	return str(node.get_meta("source_name")).get_slice("  /  ", 0)


func _on_top(desk: MeshInstance3D, article: MeshInstance3D) -> AABB:
	var top := desk.get_aabb()
	var bounds := desk.global_transform.affine_inverse() * article.global_transform * article.get_aabb()
	_check(absf(bounds.position.y - top.end.y) < .002 and bounds.position.x >= top.position.x
			and bounds.position.z >= top.position.z and bounds.end.x <= top.end.x and bounds.end.z <= top.end.z,
			"supported on desk at %s" % desk.global_position)
	var next := article.get_parent().get_child(article.get_index() + 1)
	if next is StaticBody3D:
		_check(next.transform.is_equal_approx(article.transform), "collider at %s" % article.global_position)
	return bounds
