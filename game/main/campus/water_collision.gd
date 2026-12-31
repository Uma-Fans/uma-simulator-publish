# The rendered meshes include moving water, static stone and fine decoration.
# Keep physics on the solid parts, independently of the display LOD.
extends RefCounted

const Pool := preload("res://game/main/activities/swimming/pool.gd")
const SEGMENTS := 96
const POND_WATER := 0.142


static func install(campus: Node) -> void:
	var fountain: MeshInstance3D
	for child in campus.get_children():
		if not child is MeshInstance3D:
			continue
		var label: String = child.get_meta("source_name", "")
		if label.begins_with("Reflecting pool • thirty-two coping stones"):
			fountain = child
		elif label.begins_with("Pool • mosaic basin"):
			_remove_plane(child, Pool.WATER)
		elif label == "Sunken garden   /   reflecting pool":
			_remove_plane(child, POND_WATER)
	if not fountain:
		push_error("Missing courtyard fountain")
		return
	# Older packers appended a solid cylinder over the entire fountain.
	var cap := campus.get_child(-1) as StaticBody3D
	if cap and cap.get_child_count() == 1 and cap.position.is_equal_approx(fountain.position + Vector3.UP * 0.5):
		var collider := cap.get_child(0) as CollisionShape3D
		if collider and collider.shape is CylinderShape3D and is_equal_approx(collider.shape.radius, 4.59):
			cap.free()
	_fountain(fountain)


static func _remove_plane(basin: MeshInstance3D, height: float) -> void:
	# Compatibility for maps built before export_campus filtered water.
	# A packed collider, if present, immediately follows its render mesh.
	var next := basin.get_index() + 1
	if next >= basin.get_parent().get_child_count():
		return
	var body := basin.get_parent().get_child(next) as StaticBody3D
	if not body or body.get_child_count() != 1 or not body.transform.is_equal_approx(basin.transform):
		return
	var collider := body.get_child(0) as CollisionShape3D
	if not collider:
		return
	var original := collider.shape as ConcavePolygonShape3D
	if not original:
		return
	var faces := original.get_faces()
	var kept := PackedVector3Array()
	for i in range(0, faces.size(), 3):
		if (is_equal_approx(faces[i].y, height) and is_equal_approx(faces[i + 1].y, height)
				and is_equal_approx(faces[i + 2].y, height)):
			continue
		kept.append(faces[i])
		kept.append(faces[i + 1])
		kept.append(faces[i + 2])
	if kept.size() == faces.size():
		return
	if kept.is_empty():
		collider.shape = null
	else:
		var solid := ConcavePolygonShape3D.new()
		solid.backface_collision = original.backface_collision
		solid.set_faces(kept)
		collider.shape = solid


static func _fountain(host: MeshInstance3D) -> void:
	# Radius and elevation in metres from tools/tracen/grounds/fountain.py. Revolve
	# the coping, both linings and the vase without the fine decorative seams.
	var profile := PackedVector2Array([
		Vector2(4.60, 0.04), Vector2(4.60, 0.264), Vector2(4.29, 0.264),
		Vector2(4.29, 0.054), Vector2(1.84, 0.054), Vector2(1.84, 0.419),
		Vector2(1.934, 0.486), Vector2(1.914, 0.504), Vector2(0.602, 0.504),
		Vector2(0.99, 0.663), Vector2(1.08, 0.884), Vector2(0.93, 1.17),
		Vector2(0.46, 1.42), Vector2(0.71, 1.88), Vector2(0.71, 2.02),
		Vector2(0.65, 4.1),
	])
	var faces := PackedVector3Array()
	for i in SEGMENTS:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / SEGMENTS)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / SEGMENTS)
		for j in range(1, profile.size()):
			var p := profile[j - 1]
			var q := profile[j]
			var first := a * p.x + Vector3.UP * p.y
			var second := b * q.x + Vector3.UP * q.y
			faces.append_array([first, b * p.x + Vector3.UP * p.y, second,
					first, second, a * q.x + Vector3.UP * q.y])
		var top := profile[-1]
		var centre := Vector3.UP * top.y
		faces.append_array([centre, centre + a * top.x, centre + b * top.x])
	var surface := ConcavePolygonShape3D.new()
	surface.backface_collision = true
	surface.set_faces(faces)
	var body := StaticBody3D.new()
	host.add_child(body)
	body.add_to_group("no_auto_step")
	var collider := CollisionShape3D.new()
	collider.shape = surface
	body.add_child(collider)
