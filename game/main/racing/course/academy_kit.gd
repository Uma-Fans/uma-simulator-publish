extends RefCounted

# Reuse the packed school's shared meshes. Keep the race in its own World3D,
# without importing campus collision, lighting probes or interaction scripts.
const TREES := ["Zelkova • -10", "Zelkova • -9", "Zelkova • -8", "Zelkova • -7"]
const HEDGE := "Hedge • clipped box"
const TERRACES := "Terraces • central underpass, stairs and landings"
const AISLES := "Grandstand • aisle landings, panel joints, tunnel graphics and suspended lamps"
const BANKS := "Grandstand • lighting banks"
const ROOF := "Steel cantilever • roof, braces and viewing deck"
const RISERS := "Grandstand • raked seating platform"
const SEATS := ["Grandstand • formed shell", "Grandstand • formed shell.016", "Grandstand • formed shell.032"]
const SHELTER := "Infield • recovery canopy"
const BENCH := "Infield • team bench"
const TOWER := "Judges’ lookout • lattice tower"
const FLOOD := "Floodlights • 3 by 7 reflectors"
const STAND := "Far straight • team stand"
const LAMP := "Path lanterns"
const FLOWERS := "Garden   /   mixed herbs and flowers"
const VERGE := "Rail verge • tuft drifts"
const SOCKET := "Track • socket and top rail fitting"
const HURDLE := "Infield • adjustable hurdle"
const CIRCUITS := "Six warmup circuits"
const CONE := "Infield • course markers"
const BAY := "Bay   /   3 floors"
const PIER := "Pier   /   3 floors"
const ENTRY := "Grand entrance   /   orders, arcade and tall transoms"
const CROWN := "Crown   /   pitched zinc, bell, clapper and horseshoe"
const BELFRY := "Crown   /   south belfry arcade"
const CREST := "Enamel crest   /   hand-set laurel leaves"
const HILL := "Mountain silhouette • "
const HOMES := ["Residential block 08", "Residential block 03", "Residential block 13", "Residential block 01"]
const GROVES := ["Pocket woodland 01", "Pocket woodland 03", "Pocket woodland 00"]
const HOTEL := "Town   /   Glass House.001"
const GAZEBO := "Town   /   Gazebo"
const ASSETS := TREES + HOMES + GROVES + SEATS + [HEDGE, TERRACES, AISLES, BANKS, ROOF, RISERS,
		SHELTER, BENCH, TOWER, FLOOD, STAND, LAMP, FLOWERS, VERGE, SOCKET, HURDLE, CONE, CIRCUITS,
		HILL+"1", HILL+"2", HILL+"3", HOTEL, GAZEBO, BAY, PIER, ENTRY, CROWN, BELFRY, CREST]
const Regions := preload("res://game/main/campus/region_index.gd")
const VENUE := "res://art/regions/race.res"
const TINY_VENUE := "res://art/regions/race_tiny.res"
const SURFACES := &"race_surface_keys"

# Owned by one arena. Neither the meshes nor the material tables survive
# a return to the campus. Concurrent previews share only read-only assets.
var meshes: Dictionary[String, Mesh] = {}
var parent: Node3D
var _names: PackedStringArray
var _outdoor: Dictionary[ShaderMaterial, ShaderMaterial] = {}
var _textures: Dictionary[String, Texture2DArray] = {}


static func venue_path() -> String:
	return TINY_VENUE if Regions.experimental() else VENUE


func _init(campus: Node3D = null, venue: Resource = null) -> void:
	if Regions.mount() != OK:
		return
	if Regions.available():
		# The career loads in the background. Standalone previews and course
		# checks may construct the same kit without a live career.
		var path := venue_path()
		if not venue and ResourceLoader.exists(path):
			venue = load(path)
		if not venue or not venue.has_meta("material_names") or not venue.has_meta("meshes"):
			return
		var names: Variant = venue.get_meta("material_names")
		var parts: Variant = venue.get_meta("meshes")
		if not names is PackedStringArray or not parts is Dictionary:
			return
		# One lookup per arena. Use the exact same arrays as the active
		# campus, including the reduced-memory profile.
		_textures = Regions.surface_textures()
		if _textures.is_empty():
			return
		for key: String in ASSETS:
			var mesh := parts.get(key) as ArrayMesh
			if not _valid_mesh(mesh, key):
				meshes.clear()
				return
			meshes[key] = mesh
		_names = names
		return
	# Only source checkouts with no regional pack may inspect the old bake.
	if not OS.has_feature("editor") or Regions.Settings.memory_tier != Regions.Settings.MemoryTier.HIGH:
		return
	if campus and campus.get_child_count():
		_names = campus.get_child(0).get_meta("material_names")
		for child in campus.get_child(0).get_children():
			if child is MeshInstance3D and child.mesh:
				_register(child.mesh)
		return
	# Standalone course previews have no active school scene.
	var packed := load(Regions.SOURCE) as PackedScene
	if not packed:
		return
	var state := packed.get_state()
	for j in state.get_node_property_count(0):
		if state.get_node_property_name(0,j) == &"metadata/material_names":
			_names = state.get_node_property_value(0,j)
			break
	for i in state.get_node_count():
		if state.get_node_type(i) != &"MeshInstance3D":
			continue
		for j in state.get_node_property_count(i):
			if state.get_node_property_name(i,j) == &"mesh":
				_register(state.get_node_property_value(i,j))
				break
		if meshes.size() == ASSETS.size():
			break


func _valid_mesh(mesh: ArrayMesh, key: String) -> bool:
	if not mesh or mesh.resource_name != key or mesh.get_surface_count() == 0:
		return false
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i) as ShaderMaterial
		if not material or not material.shader or not material.get_shader_parameter("finishes"):
			return false
		if not material.has_meta(SURFACES) or not material.get_meta(SURFACES) is PackedStringArray:
			return false
		for uniform in material.get_meta(SURFACES):
			if not _textures.has(uniform):
				return false
	return true


func complete() -> bool:
	return meshes.size() == ASSETS.size() and not _names.is_empty()


func finish_row(label: String) -> int:
	var index := _names.find("Athletics • " + label)
	if index < 0 and not _names.is_empty():
		push_error("Missing academy track finish: " + label)
	return index


# Save only the names used by this shader. Glass does not need the opaque
# arrays. A serialized reference here would force the full textures on all tiers.
static func surface_keys(source: ShaderMaterial) -> PackedStringArray:
	var keys := PackedStringArray()
	for key in ["site_albedo", "site_relief"]:
		if source.get_shader_parameter(key) != null:
			keys.append(key)
	return keys


# Also used at bake time. Never save references to the school's window,
# water, shadow or indirect light textures in the separate racing asset.
static func outdoor_material(source: ShaderMaterial) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = source.shader
	for key in ["finishes", "soil_layer", "sprig", "cover", "pollen_rows", "first_sill"]:
		var value: Variant = source.get_shader_parameter(key)
		if value != null:
			material.set_shader_parameter(key, value)
	material.set_shader_parameter("use_site_maps", false)
	return material


func _material(source: ShaderMaterial) -> ShaderMaterial:
	if not _outdoor.has(source):
		var material := outdoor_material(source)
		if _textures.is_empty():
			# Original developer bake, before a regional pack exists.
			for key in surface_keys(source):
				material.set_shader_parameter(key, source.get_shader_parameter(key))
		else:
			for key in source.get_meta(SURFACES):
				material.set_shader_parameter(key, _textures[key])
		_outdoor[source] = material
	return _outdoor[source]


func ground_material(half_width: float) -> Material:
	if not meshes.has(TERRACES):
		var bare := StandardMaterial3D.new()
		bare.vertex_color_use_as_albedo = true
		bare.vertex_color_is_srgb = true
		bare.cull_mode = BaseMaterial3D.CULL_DISABLED
		return bare
	var track := _material(meshes[TERRACES].surface_get_material(0)).duplicate() as ShaderMaterial
	track.shader = preload("res://game/main/racing/shaders/track.gdshader")
	track.set_shader_parameter("half_width", half_width)
	return track


func _register(mesh: Mesh) -> void:
	if mesh.resource_name in ASSETS:
		meshes[mesh.resource_name] = mesh


func place(key: String, pose: Transform3D, distance := 250.0) -> void:
	if not meshes.has(key):
		return
	var model := MeshInstance3D.new()
	model.mesh = meshes[key]
	model.transform = pose
	model.visibility_range_end = distance
	model.visibility_range_end_margin = 8.0
	model.lod_bias = 0.86 if key in TREES else 0.65
	# The lattice, stairways and handrails disappear before their decks.
	if key in [TOWER, FLOOD, SHELTER, GAZEBO, HURDLE, STAND, LAMP, TERRACES, BANKS, AISLES]:
		model.lod_bias = 4.0
	for i in model.mesh.get_surface_count():
		model.set_surface_override_material(i, _material(model.mesh.surface_get_material(i)))
	parent.add_child(model)


func cluster(key: String, poses: Array[Transform3D], distance: float) -> void:
	if not meshes.has(key) or poses.is_empty():
		return
	var batch := MultiMesh.new()
	batch.mesh = meshes[key]
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i,poses[i])
	var row := MultiMeshInstance3D.new()
	row.multimesh = batch
	row.material_override = _material(batch.mesh.surface_get_material(0))
	row.visibility_range_end = distance
	row.visibility_range_end_margin = 4
	row.lod_bias = 1.6 if key in [HEDGE, FLOWERS] else 0.45
	if key == VERGE:
		row.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(row)
