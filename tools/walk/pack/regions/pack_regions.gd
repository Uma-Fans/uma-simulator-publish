## Offline pass over the complete lighting, reflection and collision bake.
## Run with tools/walk/godot_offscreen.sh --script res://tools/walk/pack/regions/pack_regions.gd
extends SceneTree

const Index := preload("res://game/main/campus/region_index.gd")
const Tiny := preload("res://tools/walk/pack/regions/pack_experimental.gd")
const RaceKit := preload("res://tools/walk/pack/regions/pack_race_kit.gd")
const OUTPUT := "res://art/academy-regions.pck"
const FLAGS := ResourceSaver.FLAG_COMPRESS
# Only approved scenery is replaceable. Every other mesh, including all
# gameplay hosts and their adjacent collision shapes, stays in the base.
const SCENERY := [
	"Zelkova", "Hedge • clipped box", "Trained black pine", "Pocket woodland",
	"Residential block", "Garden lane ", "Station quarter ", "Town   /   ",
	"Garden   /   mixed herbs", "Rail verge", "Pavilion and stair", "Roof walks",
	"Wing wall • brick", "Splayed return", "Bay   /   ", "Pier   /   ",
	"Crown   /   ", "Cypress wing", "Cypress shelter", "Club porch", "Theatre • ",
	"Covered link   /   ", "Grand entrance", "Garden room   /   floor", "Parquet",
	"Dogleg stair", "Interior   /   cornice", "Forecourt • ", "Street   /   curbs",
	"Council   /   cherrywood", "Council   /   fluting", "Council   /   glass-fronted",
	"Training records   /   ", "Tactile paving", "Twin guides", "Guides • ",
	"Terraces • central", "Steel cantilever", "East circuit", "West circuit",
	"West terrace", "Gymnasium •", "Boundary wall", "Tennis •", "Gatepost",
	"Practice hall", "Natatorium •", "Roof stairwell", "Continuous roof",
	"Reading terrace", "Avenue • limestone", "Outer brick walk", "Cambered cedar",
	"Marble", "Chiton •", "Portrait •", "Lantern   /   keystones", "Rosa valencia",
	"Vestibule", "Trainer   /   paneled", "Trainer   /   laptop", "Trainer   /   lamp",
	"Tea room   /   ", "Bakery   /   ", "Oak servery", "Stove   /   ", "Bus   /   ",
	"Team   /   training records", "Arched headlining", "Coach   /   monocoque",
	"Refectory   /   wall", "Aquatics •", "Mountain silhouette",
]
var directory: String
var costs := PackedInt64Array()
var simple_bytes := 0
var placements := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("The reflection bake needs a graphics device.")
		quit(1)
		return
	directory = "res://build/regions-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error == OK:
		var ignore := FileAccess.open(directory.path_join(".gdignore"), FileAccess.WRITE)
		if not ignore:
			quit(1)
			return
		ignore.close()
		var source := load(Index.SOURCE) as PackedScene
		if not source:
			quit(1)
			return
		var campus := source.instantiate() as Node3D
		error = _bake(campus)
		campus.free()
	if error == OK:
		error = _pack()
	if error != OK:
		printerr("Regional bake failed: ", error_string(error), " in ", directory)
	else:
		for file in DirAccess.get_files_at(directory):
			DirAccess.remove_absolute(directory.path_join(file))
		DirAccess.remove_absolute(directory)
	quit(error)


func _bake(campus: Node3D) -> Error:
	var doors: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://game/main/campus/doors/panel_index.json"))
	if not doors is Dictionary or not doors.has("hosts"):
		return ERR_INVALID_DATA
	var hosts := {}
	for record in doors.hosts:
		for label in record.names:
			hosts[label] = true
	var groups: Dictionary[ArrayMesh, Array] = {}
	var protected := {}
	var windows: Array[ShaderMaterial] = []
	var materials: Array[ShaderMaterial] = []
	for node in campus.get_children():
		if not node is MeshInstance3D:
			continue
		var mesh: ArrayMesh = node.mesh
		if not groups.has(mesh):
			groups[mesh] = []
			for i in mesh.get_surface_count():
				var material := mesh.surface_get_material(i) as ShaderMaterial
				if material and material not in materials:
					materials.append(material)
				if material and material not in windows and material.get_shader_parameter("window_faces") != null:
					windows.append(material)
		if hosts.has(node.get_meta("source_name")):
			protected[mesh] = true
		groups[mesh].append(node)
	var error := RaceKit.bake(campus, directory, _compact)
	if error != OK:
		return error
	error = _reflections(windows)
	if error != OK:
		return error
	campus.set_meta("window_materials", windows)
	error = preload("res://tools/walk/pack/regions/pack_surfaces.gd").bake(campus, materials, directory)
	if error != OK:
		return error
	for mesh in groups:
		if protected.has(mesh) or not _scenery(mesh.resource_name):
			continue
		error = _split(mesh, groups[mesh])
		if error != OK:
			return error
	if costs.is_empty():
		return ERR_INVALID_DATA
	campus.set_meta("region_count", costs.size())
	var base := PackedScene.new()
	error = base.pack(campus)
	if error == OK:
		error = ResourceSaver.save(base, directory.path_join("base.scn"), FLAGS)
	if error != OK:
		return error
	var total := 0
	for cost in costs:
		total += cost
	print("Detail: %d unique resources, %d placements, %.1f MiB. Simple versions: %.1f MiB." %
			[costs.size(), placements, total / 1048576., simple_bytes / 1048576.])
	var shared := costs.size()
	var shared_placements := placements
	# Use a second base so the small profile never uploads the larger
	# geometry and light fields, even for a single frame during startup.
	for mesh in groups:
		var nodes: Array = groups[mesh]
		if protected.has(mesh) or nodes[0].has_meta("region_mesh") or Tiny.fixed(mesh.resource_name):
			continue
		error = _split(mesh, nodes, 24 * 1024)
		if error != OK:
			return error
	error = Tiny.lighting(campus, directory)
	if error != OK:
		return error
	campus.set_meta("region_count", costs.size())
	var tiny := PackedScene.new()
	error = tiny.pack(campus)
	if error == OK:
		error = ResourceSaver.save(tiny, directory.path_join(Index.TINY_BASE.get_file()), FLAGS)
	if error != OK:
		return error
	print("Experimental: %d detailed meshes, %d placements, %.1f MiB compact." %
			[costs.size(), placements, simple_bytes / 1048576.])
	var index := FileAccess.open(directory.path_join("index.json"), FileAccess.WRITE)
	if not index:
		return FileAccess.get_open_error()
	index.store_string(JSON.stringify({"version": Index.VERSION, "bytes": Array(costs.slice(0, shared)),
			"extra_bytes": Array(costs.slice(shared)), "placements": shared_placements,
			"tiny_placements": placements, "source": FileAccess.get_sha256(Index.SOURCE)}))
	index.close()
	return preload("res://tools/walk/pack/regions/pack_minimaps.gd").build(directory)


func _reflections(materials: Array[ShaderMaterial]) -> Error:
	if materials.is_empty():
		return ERR_INVALID_DATA
	var full := materials[0].get_shader_parameter("window_faces") as Texture2DArray
	if not full or full.get_layers() != 96:
		return ERR_INVALID_DATA
	var error := ResourceSaver.save(full, directory.path_join("window_faces.res"), FLAGS)
	if error != OK:
		return error
	var images: Array[Image] = []
	for i in full.get_layers():
		var image := full.get_layer_data(i)
		if not image:
			return ERR_INVALID_DATA
		image.clear_mipmaps()
		image.resize(128, 128, Image.INTERPOLATE_BILINEAR)
		image.generate_mipmaps()
		images.append(image)
	var low := Texture2DArray.new()
	error = low.create_from_images(images)
	if error != OK:
		return error
	for material in materials:
		if material.get_shader_parameter("window_faces") != full:
			return ERR_INVALID_DATA
		material.set_shader_parameter("window_faces", null)
	error = ResourceSaver.save(low, directory.path_join("window_low.res"), FLAGS)
	if error != OK:
		return error
	for image in images:
		image.clear_mipmaps()
		image.resize(64, 64, Image.INTERPOLATE_BILINEAR)
		image.generate_mipmaps()
	var tiny := Texture2DArray.new()
	error = tiny.create_from_images(images)
	if error != OK:
		return error
	return ResourceSaver.save(tiny, directory.path_join("window_tiny.res"), FLAGS)


func _scenery(label: String) -> bool:
	for prefix: String in SCENERY:
		if label.begins_with(prefix):
			return true
	return false


func _bytes(surfaces: Array) -> int:
	var size := 0
	for surface: Dictionary in surfaces:
		for key in ["vertex_data", "index_data", "attribute_data", "skin_data"]:
			if surface.has(key):
				size += surface[key].size()
		for item in surface.get("lods", []):
			if item is PackedByteArray:
				size += item.size()
	return size


func _split(mesh: ArrayMesh, nodes: Array, threshold := 128 * 1024) -> Error:
	var surfaces: Array = mesh.get("_surfaces")
	var size := _bytes(surfaces)
	if size < threshold:
		return OK
	var simple := ArrayMesh.new()
	simple.resource_name = mesh.resource_name
	simple.custom_aabb = mesh.get_aabb()
	for i in surfaces.size():
		var arrays := mesh.surface_get_arrays(i)
		var levels: Array = surfaces[i].get("lods", [])
		if not levels.is_empty():
			arrays = _compact(arrays, levels[-1])
		simple.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		simple.surface_set_material(i, mesh.surface_get_material(i))
		# Save bare geometry. The base already owns the shared shader and
		# texture graph, including the selected reflection array.
		surfaces[i].erase("material")
	var reduced := _bytes(simple.get("_surfaces"))
	if reduced * 2 >= size:
		return OK
	var detail := ArrayMesh.new()
	detail.resource_name = mesh.resource_name
	detail.set("_surfaces", surfaces)
	if detail.get_surface_count() != mesh.get_surface_count():
		return ERR_INVALID_DATA
	var id := costs.size()
	var path := directory.path_join(Index.detail_path(id).get_file())
	var error := ResourceSaver.save(detail, path, FLAGS)
	if error != OK:
		return error
	costs.append(size)
	simple_bytes += reduced
	for node: MeshInstance3D in nodes:
		node.set_meta("region_mesh", id)
		node.mesh = simple
		placements += 1
	return OK


## The usual LOD only replaces the index buffer. Remap used vertices,
## normals, material UVs and optional wind UVs to independent short arrays.
func _compact(original: Array, bytes: PackedByteArray) -> Array:
	var map := PackedInt32Array()
	map.resize(original[Mesh.ARRAY_VERTEX].size())
	map.fill(-1)
	var indices := PackedInt32Array()
	if map.size() <= 65536:
		indices.resize(bytes.size() >> 1)
		for i in indices.size():
			indices[i] = bytes.decode_u16(i * 2)
	else:
		indices = bytes.to_int32_array()
	var used := PackedInt32Array()
	for i in indices.size():
		var old := indices[i]
		if map[old] < 0:
			map[old] = used.size()
			used.append(old)
		indices[i] = map[old]
	var result := []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_INDEX] = indices
	for channel in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var source: Variant = original[channel]
		if source == null:
			continue
		var reduced: Variant = source.slice(0, 0)
		reduced.resize(used.size())
		for i in used.size():
			reduced[i] = source[used[i]]
		result[channel] = reduced
	return result


func _pack() -> Error:
	# A failed GDScript subcall may return the zero value of Error.
	# Never replace a usable sidecar with a partial bake.
	for required in [Index.INDEX, Index.BASE, Index.TINY_BASE, Index.TINY_ENV, "minimap-low.res", "minimap-tiny.res"]:
		if not FileAccess.file_exists(directory.path_join(required.get_file())):
			return ERR_FILE_MISSING_DEPENDENCIES
	var pack := PCKPacker.new()
	var staging := OUTPUT + ".tmp"
	var error := pack.pck_start(staging)
	if error != OK:
		return error
	for file in DirAccess.get_files_at(directory):
		if file.begins_with("."):
			continue
		error = pack.add_file(Index.ROOT + file, directory.path_join(file))
		if error != OK:
			return error
	error = pack.flush()
	if error != OK:
		return error
	print("Regional pack: %.1f MiB" % (FileAccess.open(staging, FileAccess.READ).get_length() / 1048576.))
	return DirAccess.rename_absolute(staging, OUTPUT)
