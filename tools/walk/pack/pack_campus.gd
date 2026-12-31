# Offline second half of export_campus.py. The gameplay scene shares whole
# evaluated meshes across placements, including the original near-camera trees.
extends SceneTree

const OUTPUT := "res://art/academy.scn"
var campus := Node3D.new()
var opaque := ShaderMaterial.new()
var glass := ShaderMaterial.new()
var moving: Array[ArrayMesh] = []
var flowers: Dictionary[ArrayMesh, bool] = {}
var bays: Dictionary[ArrayMesh, float] = {}
var occluders := PackedVector3Array()
var file: FileAccess
var sheltered := {}


func _initialize() -> void:
	_pack.call_deferred()


func _pack() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Use Forward+ to bake the campus daylight maps. On macOS use tools/walk/godot_offscreen.sh.")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	if args.size() < 1 or args.size() > 2 or not FileAccess.file_exists(args[0]):
		printerr("Pass the Blender exporter output after --")
		quit(1)
		return
	file = FileAccess.open(args[0], FileAccess.READ)
	if file.get_buffer(4).get_string_from_ascii() != "TAC5":
		printerr("Rebuild the map with export_campus.py before packing.")
		quit(1)
		return
	campus.name = "Campus"
	var build := args[0].get_base_dir()
	var shadows := FileAccess.get_file_as_string(build.path_join("sheltered.json"))
	var samples := FileAccess.get_file_as_bytes(build.path_join("indirect.rgba"))
	if shadows.is_empty() or samples.size() != 32 * 512 * 512 * 4:
		printerr("Run bake_light.py on the exported campus first.")
		quit(1)
		return
	for label in JSON.parse_string(shadows):
		sheltered[label] = true
	# A half-resolution, CPU-readable copy for characters. No GPU readback
	# or texture upload is needed during movement or character selection.
	var field := Image.create_from_data(512, 512*32, false, Image.FORMAT_RGBA8, samples)
	field.resize(256, 256*32, Image.INTERPOLATE_BILINEAR)
	campus.set_meta("light_samples", field.get_data())
	var names: Array = JSON.parse_string(_bytes().get_string_from_utf8())
	var data := _bytes()
	var width := data.size() / (16 * names.size())
	var finishes := Image.create_from_data(width, names.size(), false, Image.FORMAT_RGBAF, data)
	var table := ImageTexture.create_from_image(finishes)
	var soil := finishes.get_pixel(272, names.find("Avenue • Loam • hedge borders"))
	campus.set_meta("material_names", PackedStringArray(names))
	# The texture arrays are shared between rebuilds and both shader passes.
	for key in ["albedo", "relief", "indirect", "grounds"]:
		var texture := load("res://art/academy-summer/" + key + ".res")
		if not texture:
			printerr("Run pack_summer.gd before packing the academy.")
			quit(1)
			return
		opaque.set_shader_parameter("site_" + key, texture)
		if key == "indirect":
			glass.set_shader_parameter("site_indirect", texture)
	var flow := _bytes()
	var flow_rows := int(flow.size() / (2048 * 8))
	if flow_rows < 36 or flow_rows % 36:
		printerr("Incomplete fountain animation")
		quit(1)
		return
	var atlas := ImageTexture.create_from_image(Image.create_from_data(
			2048, flow_rows, false, Image.FORMAT_RGBAH, flow))
	campus.set_meta("water_rows", flow_rows)
	opaque.shader = preload("res://game/main/rendering/shaders/campus.gdshader")
	opaque.set_shader_parameter("soil_layer", Vector2(soil.r, soil.g))
	var verges := FileAccess.get_file_as_bytes(build.path_join("verges.rgba"))
	if verges.size() != 3072 * 3072 * 4:
		printerr("Rebuild the outer ground survey with bake_light.py.")
		quit(1)
		return
	var edges := Image.create_from_data(3072, 3072, false, Image.FORMAT_RGBA8, verges)
	edges.generate_mipmaps()
	opaque.set_shader_parameter("site_verges", ImageTexture.create_from_image(edges))
	glass.shader = preload("res://game/main/rendering/shaders/glass.gdshader")
	for material in [opaque, glass]:
		material.set_shader_parameter("finishes", table)
		material.set_shader_parameter("water_offsets", atlas)
	for name in ["pond", "fountain", "pool_hall"]:
		var image := Image.load_from_file(args[0].get_base_dir().path_join(name + ".exr"))
		if not image or image.generate_mipmaps() != OK:
			printerr("Rebuild the ", name, " reflection with export_campus.py")
			quit(1)
			return
		var reflection := ImageTexture.create_from_image(image)
		for material in [opaque, glass]:
			material.set_shader_parameter(name, reflection)
	for lamp in JSON.parse_string(_bytes().get_string_from_utf8()):
		_add_light(lamp)
	for i in file.get_32():
		_read_mesh()
	if file.get_position() != file.get_length():
		printerr("Unexpected data after campus geometry")
		quit(1)
		return
	file.close()
	if not await preload("res://tools/walk/pack/bake_daylight.gd").bake(self, campus, opaque, glass):
		campus.free()
		quit(1)
		return
	# Separate plants and animated surfaces so static geometry can share
	# the engine's depth and shadow pass.
	var motion := ShaderMaterial.new()
	motion.shader = preload("res://game/main/rendering/shaders/moving.gdshader")
	var canopy := ShaderMaterial.new()
	canopy.shader = preload("res://game/main/rendering/shaders/canopy.gdshader")
	var housing := ShaderMaterial.new()
	housing.shader = preload("res://game/main/rendering/shaders/residential.gdshader")
	housing.set_shader_parameter("pollen_rows", Vector2i(names.find("Summer • sweet pollen"), names.find("Summer • sun")))
	for next in [motion, canopy, housing]:
		for uniform in next.shader.get_shader_uniform_list():
			var parameter = opaque.get_shader_parameter(uniform.name)
			if parameter != null:
				next.set_shader_parameter(uniform.name, parameter)
	for key in ["sprig", "cover"]:
		var leaf := FileAccess.get_file_as_bytes(build.path_join(key + ".rgba"))
		var size := 256 if key == "sprig" else 512
		if leaf.size() != size * 512 * 4:
			printerr("Regenerate the leaf textures with ground_detail.py.")
			campus.free()
			quit(1)
			return
		var image := Image.create_from_data(size, 512, false, Image.FORMAT_RGBA8, leaf)
		image.generate_mipmaps()
		var texture := ImageTexture.create_from_image(image)
		for foliage in [canopy, housing]:
			foliage.set_shader_parameter(key, texture)
	for mesh in moving:
		var label := mesh.resource_name
		if label.begins_with("Zelkova") or label.begins_with("Hedge • clipped box"):
			mesh.surface_set_material(0, canopy)
		elif flowers.has(mesh) or label.begins_with("Garden lane") or label.begins_with("Residential block"):
			mesh.surface_set_material(0, housing)
		else:
			mesh.surface_set_material(0, motion)
	# There are three window layouts. Share one material per layout instead
	# of reserving an instance uniform for every opaque object on the map.
	var walls: Dictionary[float, ShaderMaterial] = {}
	for mesh in bays:
		var height := bays[mesh]
		if not walls.has(height):
			var wall := opaque.duplicate() as ShaderMaterial
			wall.set_shader_parameter("first_sill", height)
			walls[height] = wall
		mesh.surface_set_material(0, walls[height])
	if (not preload("res://tools/walk/pack/pack_grounds.gd").attach(campus, build, opaque)
			or not preload("res://tools/walk/pack/pack_contacts.gd").attach(campus, build)):
		campus.free()
		quit(1)
		return
	_add_occlusion()
	if not await preload("res://tools/walk/pack/bake_windows.gd").bake(self, campus, glass):
		campus.free()
		quit(1)
		return
	for material in [opaque, motion, housing] + walls.values():
		for parameter in ["window_sites", "window_faces", "windows_ready"]:
			material.set_shader_parameter(parameter, glass.get_shader_parameter(parameter))
	var packed := PackedScene.new()
	var error := packed.pack(campus)
	if error == OK:
		error = ResourceSaver.save(packed, args[1] if args.size() > 1 else OUTPUT, ResourceSaver.FLAG_COMPRESS)
	print("Campus: ", campus.get_child_count(), " nodes, ", names.size(), " materials, ", error_string(error))
	campus.free()
	quit(error)


func _bytes() -> PackedByteArray:
	return file.get_buffer(file.get_32())


func _read_mesh() -> void:
	var names: Array = JSON.parse_string(_bytes().get_string_from_utf8())
	var label: String = names[0]
	var placements := _bytes().to_vector3_array()
	var triangles := _bytes().to_vector3_array()
	var blockers := _bytes().to_vector3_array()
	var mesh := ArrayMesh.new()
	mesh.resource_name = label
	_read_surface(mesh, opaque)
	_read_surface(mesh, glass)
	var shape: Shape3D
	var offset := Vector3.ZERO
	var deck := label == "Parquet   /   first landing and teaching floor" and not blockers.is_empty()
	var floors: Array[Transform3D] = []
	if label.begins_with("Bay   /   ") and mesh.get_surface_count() == 2:
		# Read the first pane in each of the shared bay variants. A glazed
		# door starts higher than the standard ground-floor classroom sash.
		var panes: PackedVector3Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
		var first_sill := panes[0].y
		for point in panes:
			first_sill = minf(first_sill, point.y)
		bays[mesh] = snappedf(first_sill, .01)
	if label.begins_with("Zelkova"):
		shape = _cylinder(0.35, 3.0)
		offset.y = 1.5
	elif label.begins_with("Hedge"):
		shape = _cylinder(0.45, 0.7)
		offset.y = 0.35
	elif not triangles.is_empty():
		var solid := ConcavePolygonShape3D.new()
		solid.backface_collision = true
		solid.set_faces(triangles)
		shape = solid
	for index in names.size():
		var i := index * 4
		var pose := Transform3D(placements[i], placements[i+1], placements[i+2], placements[i+3])
		var prop := MeshInstance3D.new()
		prop.set_meta("source_name", names[index])
		prop.mesh = mesh
		prop.transform = pose
		# Small props need less screen coverage than the trees or architecture
		# before losing their sub-pixel bevels and fittings.
		var span := (pose * mesh.get_aabb()).get_longest_axis_size()
		prop.lod_bias = lerpf(.48, 1., smoothstep(.9, 4., span))
		if label.begins_with("Zelkova"):
			# Keep full leaves close. Individual folded blades on the next
			# tree are already smaller than the projected leaf clusters.
			prop.lod_bias = .61
			prop.extra_cull_margin = .55
		elif label.begins_with("Hedge • clipped box"):
			prop.lod_bias = .38
		elif flowers.has(mesh):
			# Preserve the width of fronds and petals in the garden paths.
			prop.lod_bias = .94
		if deck:
			floors.append(pose)
		if deck or sheltered.has(names[index]):
			prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		campus.add_child(prop)
		prop.owner = campus
		if shape:
			_add_collider(shape, pose.translated_local(offset))
		if not blockers.is_empty():
			occluders.append_array(pose * blockers)
	if deck:
		_floor_shadows(blockers, floors)


func _floor_shadows(slabs: PackedVector3Array, floors: Array[Transform3D]) -> void:
	# Slabs under the individual parquet strips follow all nine sections
	# around the stairwell. Their upper faces are 21 mm below the boards.
	# The depth and colour passes still draw the actual woodwork.
	var mesh := ArrayMesh.new()
	mesh.resource_name = "Teaching floor shadows"
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = slabs
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, material)
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = mesh
	group.instance_count = floors.size()
	for index in floors.size():
		group.set_instance_transform(index, floors[index])
	var shadows := MultiMeshInstance3D.new()
	shadows.multimesh = group
	shadows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	campus.add_child(shadows)
	shadows.owner = campus


func _read_surface(mesh: ArrayMesh, material: Material) -> void:
	var points := _bytes().to_vector3_array()
	if points.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = _bytes().to_vector3_array()
	arrays[Mesh.ARRAY_TEX_UV] = _bytes().to_vector2_array()
	arrays[Mesh.ARRAY_INDEX] = _bytes().to_int32_array()
	var wind := _bytes().to_vector2_array()
	if material == opaque and (not wind.is_empty() or arrays[Mesh.ARRAY_TEX_UV][0].y > 0):
		moving.append(mesh)
	if not wind.is_empty():
		arrays[Mesh.ARRAY_TEX_UV2] = wind
		for coord in wind:
			if coord.x < 0:
				flowers[mesh] = true
				break
	var lods := {}
	for index in file.get_32():
		var edge := file.get_float()
		lods[edge] = _bytes().to_int32_array()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


func _add_occlusion() -> void:
	var indices := PackedInt32Array()
	indices.resize(occluders.size())
	for i in indices.size():
		indices[i] = i
	var faces := ArrayOccluder3D.new()
	faces.set_arrays(occluders, indices)
	var node := OccluderInstance3D.new()
	node.occluder = faces
	campus.add_child(node)
	node.owner = campus


func _add_light(source: Dictionary) -> void:
	var light: Light3D
	var power: float = source.power
	match source.kind:
		"SUN":
			var sun := DirectionalLight3D.new()
			sun.light_energy = power * 1.48 / PI
			sun.light_angular_distance = 0.66
			sun.shadow_enabled = true
			sun.directional_shadow_max_distance = 16.0
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.directional_shadow_fade_start = 0.8
			for material in [opaque, glass]:
				material.set_shader_parameter("shadow_range", sun.directional_shadow_max_distance)
			sun.shadow_normal_bias = 0.55
			sun.shadow_bias = 0.028
			light = sun
		"AREA":
			# Approximate the disk's cosine distribution with a wide spot.
			# Broad window fills and soft pendants are integrated in the probe
			# volume. Retain narrow highlights close to the brighter luminaires.
			if source.size > 1.45 or power < 25:
				return
			var spot := SpotLight3D.new()
			spot.spot_angle = 78.0
			spot.spot_range = clampf(sqrt(power) * 0.44, 3.1, 6.0)
			spot.spot_attenuation = 2.0
			# Limit light leaking across floors from the large window fills.
			var fill := 0.23 / (1.0 + power / 480.0)
			spot.light_energy = fill * power / (PI * PI) / (1.0 + pow(source.size / 5.0, 2))
			spot.light_specular = 0.22
			light = spot
		"POINT":
			var point := OmniLight3D.new()
			point.omni_range = clampf(sqrt(power) * 0.75, 2.0, 12.0)
			point.omni_attenuation = 2.0
			point.light_energy = power / (4.0 * PI * PI)
			light = point
		_:
			push_error("Unsupported light: " + source.kind)
			return
	if source.kind != "SUN":
		light.distance_fade_enabled = true
		light.distance_fade_begin = 10.0
		light.distance_fade_length = 9.0
	light.light_color = Color(source.color[0], source.color[1], source.color[2]).linear_to_srgb()
	light.position = Vector3(source.position[0], source.position[1], source.position[2])
	var direction := Vector3(source.direction[0], source.direction[1], source.direction[2])
	light.basis = Basis.looking_at(direction, Vector3.RIGHT if absf(direction.y) > 0.99 else Vector3.UP)
	campus.add_child(light)
	light.owner = campus


func _add_collider(shape: Shape3D, pose: Transform3D) -> void:
	var body := StaticBody3D.new()
	body.transform = pose
	campus.add_child(body)
	body.owner = campus
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	collider.owner = campus


func _cylinder(radius: float, height: float) -> CylinderShape3D:
	var cylinder := CylinderShape3D.new()
	cylinder.height = height
	cylinder.radius = radius
	return cylinder
