# Compare the saved runtime map against audit_source.py's Blender inventory.
extends SceneTree

const Index := preload("res://game/main/campus/region_index.gd")
var failures := 0
var water_rows := 0
var moving_meshes := 0
var reduced := 0
var wind := 0
var garden_bands := {}
var root_maps: Array[Image] = []
var tree_wells := 0
var names: PackedStringArray
var shaders: Dictionary[ShaderMaterial, bool] = {}
var cache: Dictionary[ArrayMesh, Dictionary] = {}


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[1] == "--experimental":
		Index.Settings.memory_tier = Index.Settings.MemoryTier.EXPERIMENTAL
		args.remove_at(1)
	if args.size() != 1 or not FileAccess.file_exists(args[0]):
		printerr("Pass the Blender inventory after -- and optionally --experimental")
		quit(1)
		return
	var expected: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var campus := Index.instantiate()
	if not expected is Dictionary or expected.is_empty() or not campus:
		printerr("Missing campus or invalid inventory")
		quit(1)
		return

	# Validate every full mesh against Blender, including regions outside
	# the starting view. Only this offline audit loads the complete union.
	var details := {}
	for part in campus.get_children():
		if not part.has_meta("region_mesh"):
			continue
		var id: int = part.get_meta("region_mesh")
		if not details.has(id):
			var mesh := load(Index.detail_path(id)) as ArrayMesh
			if not Index.bind_detail(mesh, part.mesh):
				_fail("Missing or incompatible detail for " + str(id))
				continue
			details[id] = mesh
		part.mesh = details[id]
	if Index.available() and details.size() != campus.get_meta("region_bytes").size():
		_fail("Regional index has unreachable detail")
	print("Verified detailed resources: ", details.size())
	root.add_child(campus)
	names = campus.get_meta("material_names", PackedStringArray())
	var field: PackedByteArray = campus.get_meta("light_samples", PackedByteArray())
	if field.size() != 256 * 256 * 32 * 4:
		_fail("Wrong size for the character light field")
	_check_detail(campus)
	_check_contacts(campus)
	water_rows = campus.get_meta("water_rows", 0)
	if water_rows < 36 or water_rows % 36:
		_fail("Missing water animation frames")
	var instances := campus.find_children("*", "MeshInstance3D", true, false)
	var triangles := 0
	for node: MeshInstance3D in instances:
		var label := String(node.get_meta("source_name", ""))
		if not expected.has(label):
			_fail("Extra, duplicate or unnamed instance: %s (%s)" % [label, node.name])
			continue
		var record: Dictionary = expected[label]
		expected.erase(label)
		if not _same_pose(node.global_transform, record.pose):
			_fail(label + " has a different transform")
		if not node.is_visible_in_tree() or node.visibility_range_begin != 0 or node.visibility_range_end != 0:
			_fail(label + " is hidden or has a visibility range")
		var mesh := node.mesh as ArrayMesh
		if not mesh:
			_fail(label + " has no ArrayMesh")
			continue
		if not cache.has(mesh):
			cache[mesh] = _measure(mesh, label)
		if label.begins_with("Zelkova"):
			_tree_well(mesh, node.global_position, label)
		var actual := cache[mesh]
		triangles += int(actual.triangles)
		if actual.triangles != record.triangles or actual.materials != record.materials:
			_fail("%s expected %d triangles %s, got %d %s" % [
				label, record.triangles, record.materials, actual.triangles, actual.materials])
	for label in expected:
		_fail("Missing instance: " + label)
	if moving_meshes != 4:
		_fail("Expected the weir and three animated jets")
	if reduced == 0 or wind == 0:
		_fail("Missing LOD buffers or wind coordinates")
	if garden_bands.size() != 5:
		_fail("Missing individual leaf and petal coordinates")
	print(tree_wells, " zelkova positions matched to exposed soil")
	print("%d reduced index buffers, %d surfaces with wind coordinates" % [reduced, wind])
	print("%d animated water meshes, %d frames per cycle" % [moving_meshes, 9 if Index.experimental() else 36])
	var variants := {}
	for material: ShaderMaterial in shaders:
		variants[material.shader.resource_path] = true
	if variants.size() != 5:
		_fail("Expected static, moving, residential, canopy and glass materials.")
	print("%d source materials, %d shared shader materials, %d programs" % [names.size(), shaders.size(), variants.size()])
	print("%d placements, %d meshes, %d triangles, %d mismatches" % [
		instances.size(), cache.size(), triangles, failures])
	quit(1 if failures else 0)


func _tree_well(mesh: ArrayMesh, pos: Vector3, label: String) -> void:
	if root_maps.is_empty():
		var material := mesh.surface_get_material(0) as ShaderMaterial
		for key in ["site_grounds", "site_verges"]:
			var texture := material.get_shader_parameter(key) as Texture2D
			var image := texture.get_image() if texture else null
			if image and image.is_compressed() and image.decompress() != OK:
				image = null
			root_maps.append(image)
	var center := Vector2(pos.x, pos.z)
	for index in 2:
		var atlas := root_maps[index]
		var st := (center + Vector2(0, 80 if index == 0 else 110)) / (384. if index == 0 else 768.) + Vector2(.5, .5)
		if index == 0 and not Rect2(0., 0., 1., 1.).has_point(st):
			continue
		# Alpha encodes distance from the nearest tree centre. Allow one
		# outer texel of tolerance at a floating-point cell boundary.
		if not atlas or not Rect2(0., 0., 1., 1.).has_point(st) or atlas.get_pixelv(Vector2i(st * Vector2(atlas.get_size()))).a > .18:
			_fail(label + " does not coincide with its soil opening")
			return
	tree_wells += 1


func _measure(mesh: ArrayMesh, label: String) -> Dictionary:
	var counts: Dictionary[int, int] = {}
	var triangles := 0
	var surfaces: Array = mesh.get("_surfaces")
	if label.begins_with("Bay   /   ") and mesh.get_surface_count() == 2:
		var glass: PackedVector3Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
		var low := glass[0].y
		for point in glass:
			low = minf(low, point.y)
		var material := mesh.surface_get_material(0) as ShaderMaterial
		var sill: Variant = material.get_shader_parameter("first_sill") if material else null
		if not sill is float or absf(float(sill) - low) > .0051:
			_fail(label + " rain marks do not match its first pane")
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i) as ShaderMaterial
		if not material:
			_fail(label + " is missing its campus shader")
		elif not shaders.has(material):
			shaders[material] = true
			_check_textures(material)
		var arrays := mesh.surface_get_arrays(i)
		if (mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES
				or arrays[Mesh.ARRAY_INDEX] == null or arrays[Mesh.ARRAY_TEX_UV] == null):
			_fail(label + " needs indexed triangles with material IDs")
			continue
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		var levels: Array = surfaces[i].get("lods", [])
		if uv.size() != arrays[Mesh.ARRAY_VERTEX].size() or uv.is_empty():
			_fail(label + " has incomplete material coordinates")
			continue
		if arrays[Mesh.ARRAY_TEX_UV2] != null:
			var movement: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var source := mesh.resource_name
			var shrub := (source.begins_with("Hedge • clipped box")
					or source.begins_with("Garden   /   mixed herbs and flowers")
					or source.begins_with("Station quarter")
					or source.contains(" /   Garden   /   benches, stone borders"))
			var street := source.begins_with("Garden lane") or source.begins_with("Residential block")
			wind += 1
			if movement.size() != uv.size():
				_fail(label + " incomplete wind coordinates")
				continue
			var lily := label.begins_with("Lotus and water lilies")
			var grass := label.begins_with("Fine grass") or label.begins_with("Verge • summer grass") or label.begins_with("Rail verge")
			for j in movement.size():
				var v := movement[j]
				if v.x >= 2. and v.x <= 6. and (shrub or (street and vertices[j].y < 1.75)):
					v.y -= 2.
				var valid := (v.x >= 0 and v.x <= 6.0 and v.y >= 0 and v.y <= 1)
				if lily:
					valid = v.distance_to(Vector2(8., 0.)) < 1.001 or v.distance_to(Vector2(11., 0.)) < .15
				elif grass:
					valid = v.distance_to(Vector2(1., .5)) < .012
				elif v.x < 0 and material and material.shader.resource_path.ends_with("/residential.gdshader"):
					var band := roundi((-v.x - 2.) / 3.)
					valid = band >= 0 and band < 5 and absf(v.x + 2. + 3. * band) <= 1.001 and v.y >= 0 and v.y <= 1.
					garden_bands[band] = true
				if not v.is_finite() or not valid:
					_fail(label + " invalid wind coordinates")
					break
		if uv[0].y > 0:
			moving_meshes += 1
			if not levels.is_empty():
				_fail(label + " animated water must keep the original vertex IDs")
			for coord in uv:
				if coord.y != round(coord.y) or coord.y < 1 or coord.y > 2048 * water_rows / 36:
					_fail(label + " invalid water vertex ID")
					break
		if indices.size() % 3 != 0 or indices.size() != mesh.surface_get_array_index_len(i):
			_fail(label + " has invalid indices")
			continue
		_check_levels(levels, indices.size(), uv, label)
		for j in range(0, indices.size(), 3):
			if mini(indices[j], mini(indices[j+1], indices[j+2])) < 0 or maxi(indices[j], maxi(indices[j+1], indices[j+2])) >= uv.size():
				_fail(label + " out-of-bounds source indices")
				break
			var value := uv[indices[j]].x
			var id := int(value)
			if value != id or uv[indices[j + 1]].x != value or uv[indices[j + 2]].x != value:
				_fail(label + " has nonintegral or mixed material IDs")
				break
			counts[id] = counts.get(id, 0) + 1
			triangles += 1
	# Godot parses JSON numbers as floats and object keys as strings.
	var materials := {}
	for id in counts:
		if id < 0 or id >= names.size():
			_fail(label + " has an unknown material index")
		materials[str(id)] = float(counts[id])
	return {"triangles": triangles, "materials": materials}


func _check_levels(levels: Array, count: int, uv: PackedVector2Array, label: String) -> void:
	# Serialized ArrayMesh LODs alternate a screen-space edge and unsigned
	# index bytes. A reduced surface can only reference its own source rows.
	if levels.size() % 2 != 0:
		_fail(label + " unpaired LOD data")
		return
	var last := 0.0
	var stride := 2 if uv.size() <= 65536 else 4
	for i in range(0, levels.size(), 2):
		var edge: float = levels[i]
		var data: PackedByteArray = levels[i+1]
		if not is_finite(edge) or edge <= last or data.is_empty() or data.size() >= count * stride or data.size() % (3 * stride):
			_fail(label + " unordered or invalid LOD buffers")
			return
		last = edge
		count = data.size() / stride
		var row := 0.0
		for j in count:
			var index := data.decode_u16(2*j) if stride == 2 else data.decode_u32(4*j)
			if index >= uv.size():
				_fail(label + " out-of-bounds LOD index")
				return
			if j % 3 == 0:
				row = uv[index].x
			if uv[index].x != row or row != floor(row) or row < 0 or row >= names.size() or uv[index].y != 0:
				_fail(label + " invalid or mixed LOD materials")
				return
		reduced += 1


func _check_detail(campus: Node3D) -> void:
	var counts := {}
	var floors := {}
	for part in campus.get_children():
		if part is MeshInstance3D and part.mesh.resource_name == "Parquet   /   first landing and teaching floor":
			if part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				_fail("Teaching floor is casting a second set of shadows")
			floors[part.transform] = true
	for batch: MultiMeshInstance3D in campus.find_children("*", "MultiMeshInstance3D", true, false):
		var group := batch.multimesh
		if not group or not group.mesh or group.instance_count == 0:
			_fail("Incomplete grounds batch")
			continue
		var label := group.mesh.resource_name
		if label == "Teaching floor shadows":
			if batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or batch.get_child_count():
				_fail("Floor shadows affect visible geometry or physics")
			# The headless server returns identity transforms from the live
			# renderer API. Inspect the three saved matrix rows per instance.
			var values := group.buffer
			if values.size() != group.instance_count * 12 or group.mesh.surface_get_array_len(0) != 300:
				_fail("Incorrect floor shadow geometry")
				continue
			for i in group.instance_count:
				var j := i * 12
				var basis := Basis(Vector3(values[j], values[j+1], values[j+2]),
						Vector3(values[j+4], values[j+5], values[j+6]),
						Vector3(values[j+8], values[j+9], values[j+10])).transposed()
				var origin := Vector3(values[j+3], values[j+7], values[j+11])
				if not floors.erase(batch.transform * Transform3D(basis, origin)):
					_fail("Unmatched slab placement")
			continue
		var material := group.mesh.surface_get_material(0) as ShaderMaterial
		var shader := "/campus.gdshader" if label.begins_with("Turf relief ") else "/grounds.gdshader"
		if not material or not material.shader.resource_path.ends_with(shader):
			_fail(label + " is missing its ground shader")
		var buffer := group.buffer
		if not group.use_custom_data or buffer.size() != group.instance_count * 16 or batch.get_child_count() != 0:
			_fail(label + " corrupt instance data or unexpected collider")
			continue
		if label.begins_with("Turf relief "):
			# Shallow slope belongs to the mesh. Flattening its transform
			# instead tilts the normal buffer and darkens entire patches.
			for point in range(0, buffer.size(), 16):
				var width := Vector2(buffer[point], buffer[point+2]).length()
				if not is_equal_approx(width, buffer[point+5]):
					_fail(label + " uses a nonuniform scale")
					break
		counts[label] = counts.get(label, 0) + group.instance_count
	if not floors.is_empty():
		_fail("Missing floor shadows")
	if counts.is_empty() or counts != campus.get_meta("ground_detail", {}):
		_fail("Ground details do not match the planting inventory")
	print("Ground details: ", counts)


func _check_contacts(campus: Node3D) -> void:
	var counts := {}
	var textures := {}
	var projections := campus.find_children("*", "Decal", true, false)
	for shadow: Decal in projections:
		var part := shadow.get_parent() as MeshInstance3D
		if not part or part.get_parent() != campus or not shadow.texture_albedo:
			_fail("A contact projection lost its furniture")
			continue
		var key := part.mesh.resource_name
		var box := part.mesh.get_aabb()
		var center := box.get_center()
		var size := box.size
		var tex := shadow.texture_albedo
		if (shadow.position.distance_to(Vector3(center.x, 0., center.z)) > .002
				or shadow.size.distance_to(Vector3(size.x+1.28, .125, size.z+1.28)) > .002
				or not shadow.basis.is_equal_approx(Basis.IDENTITY)
				or shadow.top_level or not shadow.distance_fade_enabled
				or tex.get_size() != Vector2(192, 192) or textures.get(key, tex) != tex):
			_fail("Incorrect ground projection for " + key)
		textures[key] = tex
		counts[key] = counts.get(key, 0) + 1
	if counts.is_empty() or counts != campus.get_meta("furniture_contacts", {}):
		_fail("Missing furniture shadows")
	print(projections.size(), " contact shadows, ", textures.size(), " shared masks")


func _check_textures(material: ShaderMaterial) -> void:
	var sizes := {
		"finishes": Vector2i(274, names.size()), "water_offsets": Vector2i(2048, water_rows),
		"sun_height": Vector2i(4096, 4096), "roof_height": Vector2i(4096, 4096),
		"inner_sun": Vector2i(4096, 4096),
		"fountain": Vector2i(1024, 512), "pond": Vector2i(1024, 512), "pool_hall": Vector2i(1024, 512)
	}
	var arrays := {"site_indirect": Vector3i(512, 512, 32)}
	if not material.shader.resource_path.ends_with("/canopy.gdshader"):
		arrays["window_faces"] = Vector3i(256, 256, 96)
		var sites: PackedVector4Array = material.get_shader_parameter("window_sites")
		if sites.size() != 16 or not material.get_shader_parameter("windows_ready"):
			_fail("Incomplete window reflections")
	if not material.shader.resource_path.ends_with("/glass.gdshader"):
		if material.shader.resource_path.get_file() in ["canopy.gdshader", "residential.gdshader"]:
			sizes["sprig"] = Vector2i(256, 512)
			sizes["cover"] = Vector2i(512, 512)
		var layer: Vector2 = material.get_shader_parameter("soil_layer")
		if layer.x < 0.0 or layer.y <= 0.0:
			_fail("Incomplete exposed soil profile")
		sizes["site_grounds"] = Vector2i(2048, 2048) if Index.experimental() else Vector2i(4096, 4096)
		sizes["site_verges"] = Vector2i(1536, 1536) if Index.experimental() else Vector2i(3072, 3072)
		if material.shader.resource_path.ends_with("/residential.gdshader"):
			var pollen: Vector2i = material.get_shader_parameter("pollen_rows")
			if pollen.x < 0 or pollen.y < 0 or pollen.x == pollen.y:
				_fail("Missing pollen material IDs")
		var count: int = JSON.parse_string(FileAccess.get_file_as_string("res://tools/walk/export/polyhaven.json")).size() - 1
		for key in ["site_albedo", "site_relief"]:
			arrays[key] = Vector3i(1024, 1024, count)
	if Index.experimental():
		sizes["roof_height"] = Vector2i(2048, 2048)
		for key in ["sun_height", "inner_sun"]:
			sizes[key] = Vector2i(1024, 1024)
		for key in ["pond", "fountain", "pool_hall"]:
			sizes[key] = Vector2i(512, 256)
		sizes["water_offsets"] = Vector2i(2048, int(water_rows / 4.))
		if material.get_shader_parameter("water_frames") != 9:
			_fail("Wrong water animation period")
		arrays["site_indirect"] = Vector3i(256, 256, 32)
		if arrays.has("window_faces"):
			arrays["window_faces"] = Vector3i(64, 64, 96)
	for key in arrays:
		var layers := material.get_shader_parameter(key) as Texture2DArray
		if not layers or Vector3i(layers.get_width(), layers.get_height(), layers.get_layers()) != arrays[key]:
			_fail("Missing or incorrectly sized shader array " + key)
	for key in sizes:
		var texture := material.get_shader_parameter(key) as Texture2D
		if not texture or Vector2i(texture.get_size()) != sizes[key]:
			_fail("Missing or incorrectly sized shader texture " + key)
		elif key in ["roof_height", "sun_height", "inner_sun"]:
			if not preload("res://tools/walk/pack/bake_daylight.gd").has_roofs(texture.get_image()):
				_fail("Empty daylight map " + key)


func _same_pose(pose: Transform3D, columns: Array) -> bool:
	for i in 4:
		var v: Array = columns[i]
		var actual := pose.origin if i == 3 else pose.basis[i]
		if actual.distance_to(Vector3(v[0], v[1], v[2])) > (0.0005 if i == 3 else 0.00001):
			return false
	return true


func _fail(reason: String) -> void:
	if failures < 10:
		printerr(reason)
	failures += 1
