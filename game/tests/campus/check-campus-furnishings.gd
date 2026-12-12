extends SceneTree

const WALK := preload("res://game/campus/campus-walk.tscn")
const PREVIEW := preload("res://art/campus/campus-preview.gd")


func _initialize() -> void:
	call_deferred("_check")


func _check() -> void:
	var scene := WALK.instantiate()
	scene.get_node("Residents").free()
	root.add_child(scene)
	await physics_frame
	var campus := scene.get_node("Campus/Campus") as Node3D
	var space := campus.get_world_3d().direct_space_state
	var expected := ResourceLoader.exists(PREVIEW.LOCAL_ROOMS)
	var pieces := 0
	var models := {}
	var failures := 0
	for node in campus.find_children("*", "MeshInstance3D", false, false):
		var piece := node as MeshInstance3D
		if piece.mesh == null or piece.mesh.get_surface_count() != 1:
			continue
		var finish := piece.get_active_material(0) as StandardMaterial3D
		if finish == null or finish.resource_name != &"Academy furnishings":
			continue
		pieces += 1
		if not models.has(piece.mesh):
			models[piece.mesh] = true
			if not finish.vertex_color_use_as_albedo or not (piece.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_COLOR):
				push_error("Missing furniture colors on %s" % piece.name)
				failures += 1
		var bounds := piece.global_transform * piece.get_aabb()
		var top := bounds.get_center() + Vector3.UP * bounds.size.y * 0.5
		var ray := PhysicsRayQueryParameters3D.create(top + Vector3.UP * 0.04, top - Vector3.UP * 0.04, 1)
		if space.intersect_ray(ray).is_empty():
			push_error("Missing furniture collision on %s" % piece.name)
			failures += 1
	if pieces != (217 if expected else 0) or models.size() != (6 if expected else 0):
		push_error("Unexpected furniture kit size.")
		failures += 1
	var desk := campus.get_node("School desk_001") as MeshInstance3D
	if desk == null or not desk.is_visible_in_tree():
		push_error("Missing classroom desk.")
		failures += 1
	print("Campus furnishings checked %d pieces, %d shared meshes, %d failures." % [pieces, models.size(), failures])
	quit(1 if failures else 0)
