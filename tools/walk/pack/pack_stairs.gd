## Pack the rehearsal stairwell, diving tower and local stair collision shapes.
extends SceneTree

const StairCollision := preload("res://game/main/campus/stair_collision.gd")
const OUTPUT := "res://game/main/campus/stair_collision.res"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not FileAccess.file_exists(args[0]):
		printerr("Pass the output of export_stairs.py after --")
		quit(1)
		return
	var file := FileAccess.open(args[0], FileAccess.READ)
	if not file:
		printerr(error_string(FileAccess.get_open_error()))
		quit(1)
		return
	if file.get_buffer(4).get_string_from_ascii() != "STR2":
		printerr("Re-export the stairwell and diving tower with export_stairs.py")
		quit(1)
		return
	var stairs := StairCollision.new()
	for label: String in [StairCollision.REHEARSAL, StairCollision.TOWER]:
		var mesh := _read_display(file, label, stairs.replacements.size())
		if not mesh:
			printerr("Incomplete mesh data for ", label)
			quit(1)
			return
		stairs.replacements[label] = mesh
	while file.get_position() < file.get_length():
		var names: Variant = JSON.parse_string(file.get_buffer(file.get_32()).get_string_from_utf8())
		var size := file.get_32()
		# Each triangle stores three XYZ vertices as 32-bit floats.
		if not names is Array or names.is_empty() or size <= 0 or size % 36 != 0 \
				or size > file.get_length() - file.get_position():
			printerr("Invalid stair collision batch")
			quit(1)
			return
		var shape := ConcavePolygonShape3D.new()
		# Stable subresource IDs make repeated bakes comparable byte for byte.
		shape.resource_scene_unique_id = "stair_%d" % stairs.shapes.size()
		shape.backface_collision = true
		shape.set_faces(file.get_buffer(size).to_vector3_array())
		for label in names:
			if not label is String or label.is_empty() or stairs.shapes.has(label):
				printerr("Invalid or duplicate stair assembly ", label)
				quit(1)
				return
			stairs.shapes[label] = shape
	if stairs.shapes.size() != 18:
		printerr("Expected 18 stair assemblies, got ", stairs.shapes.size())
		quit(1)
		return
	var uid := ResourceLoader.get_resource_uid(OUTPUT)
	if uid == ResourceUID.INVALID_ID:
		uid = ResourceUID.create_id_for_path(OUTPUT)
	var err := ResourceSaver.save(stairs, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if err == OK:
		err = ResourceSaver.set_uid(OUTPUT, uid)
	print(OUTPUT, "  ", error_string(err))
	quit(int(err != OK))


func _read_display(file: FileAccess, label: String, index: int) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = file.get_buffer(file.get_32()).to_vector3_array()
	arrays[Mesh.ARRAY_NORMAL] = file.get_buffer(file.get_32()).to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV] = file.get_buffer(file.get_32()).to_vector2_array()
	arrays[Mesh.ARRAY_INDEX] = file.get_buffer(file.get_32()).to_int32_array()
	var count: int = arrays[Mesh.ARRAY_VERTEX].size()
	if count == 0 or arrays[Mesh.ARRAY_NORMAL].size() != count \
			or arrays[Mesh.ARRAY_TEX_UV].size() != count or arrays[Mesh.ARRAY_INDEX].is_empty() \
			or arrays[Mesh.ARRAY_INDEX].size() % 3 != 0:
		return null
	var mesh := ArrayMesh.new()
	mesh.resource_name = label
	mesh.resource_scene_unique_id = "display_%d" % index
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh if mesh.get_surface_count() else null
