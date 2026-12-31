extends SceneTree

const I18n := preload("res://game/main/i18n/i18n.gd")
const Signs := preload("res://game/main/i18n/race_signs.gd")
const Catalog := preload("res://game/main/apis/catalog/models/ProfileList.gd")
const Wire := preload("res://game/main/apis/wire.gd")
const Line := preload("res://game/main/racing/course/course_line.gd")
const Arena := preload("res://game/main/racing/course/course_mesh.gd")
const Kit := preload("res://game/main/racing/course/academy_kit.gd")
const Regions := preload("res://game/main/campus/region_index.gd")
const Local := preload("res://game/main/apis/local_server.gd")

var _checked := {}
var _loops := 0
var _textures: Dictionary[String, Texture2DArray] = {}


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var args := OS.get_cmdline_user_args()
	var tier := args.find("--tier")
	if tier >= 0:
		if tier + 1 >= args.size() or args[tier + 1] not in ["0", "1", "2"]:
			return _fail("Pass a valid memory tier")
		Regions.Settings.memory_tier = int(args[tier + 1])
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(
			Local.stage_directory().path_join("courses/index.json")))
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://backend/target/profile-list.json"))
	if not Wire.accepts("ProfileList", raw):
		return _fail("Invalid profile list")
	var catalog := Catalog.new(raw)
	if index.paths.size() != 138 or index.catalog != catalog.version:
		return _fail("Build the matching course pack before running the checks.")
	# Hold only the source fixture for this exhaustive test. Production has
	# no static mesh cache, and each arena must release its own materials.
	var mounted := Regions.mount()
	if mounted != OK and (mounted != ERR_FILE_NOT_FOUND or FileAccess.file_exists(Regions.pack_path())):
		return _fail("Invalid academy pack")
	var fixture: Resource
	if mounted == OK:
		var expected := Kit.TINY_VENUE if Regions.experimental() else Kit.VENUE
		fixture = load(expected if Regions.available() else Regions.SOURCE)
		if not fixture:
			return _fail("Missing race kit")
		if Regions.available():
			_textures = Regions.surface_textures()
			if _textures.size() != 2:
				return _fail("Missing venue texture arrays")
	var last_mesh: WeakRef
	for course in catalog.courses:
		var id := course.courseId
		var path := Line.packaged(id, index.catalog)
		if not path or path.version != index.paths[str(id)]:
			return _fail("Bad version %d" % id)
		var line := Line.new(path, course.direction)
		if line.length != course.length or line.stations[0] != 0:
			return _fail("Wrong length %d" % id)
		for i in range(1, line.stations.size()):
			var m := line.stations[i]
			var middle := line.sample(m, line.width*0.5)
			if m <= line.stations[i-1] or not middle.origin.is_equal_approx(line.centres[i]):
				return _fail("Incorrect interpolation %d" % id)
			if line.period > 0 and m >= line.period:
				var first := line.sample(m - line.period, line.width*0.5)
				if middle.origin.distance_to(first.origin) > 0.1:
					return _fail("Lap seam %d" % id)
		var model := Arena.new()
		root.add_child(model)
		model.build(line,course)
		if not model.get_node_or_null("Track") or model.get_child_count() < 5:
			return _fail("Missing track or stands %d" % id)
		if fixture and not _check_venue(model, line):
			return _fail("Academy assets, materials or stands missing for %d" % id)
		if Regions.available():
			var selected: Dictionary = fixture.get_meta("meshes")
			if model.kit.meshes[Kit.TREES[0]] != selected[Kit.TREES[0]]:
				return _fail("Loaded the wrong venue for %d" % id)
		var arch := model.finish_line
		var laps := ceili(line.length / float(line.period)) - 1 if line.period > 0 else 0
		Signs.attach(model, laps)
		I18n.set_language(I18n.LANGUAGES[id % 3])
		if line.period > 0 and line.length > line.period:
			var key := "race.sign.lap" if laps == 1 else "race.sign.laps"
			if arch._face.tr(arch._face.text) != I18n.t(key, [laps]):
				return _fail("Early lap marked as finish %d" % id)
			arch.update(line.period - 1,line.period)
		if arch._face.tr(arch._face.text) != I18n.t("race.sign.finish", [I18n.venue(course.venue).to_upper()]):
			return _fail("Final approach missing finish sign %d" % id)
		var kit := weakref(model.kit) as WeakRef
		if fixture:
			last_mesh = weakref(model.kit.meshes[Kit.TERRACES])
		model.free()
		if kit.get_ref():
			return _fail("Retained arena after %d" % id)
	fixture = null
	_textures = {}
	await process_frame
	if Regions.available():
		for asset in [Regions.SOURCE, Regions.BASE, Regions.TINY_BASE, Kit.VENUE, Kit.TINY_VENUE,
				Regions.ROOT + "window_faces.res", Regions.ROOT + "window_low.res",
				Regions.ROOT + "window_tiny.res", "res://art/academy-summer/indirect.res"]:
			if ResourceLoader.has_cached(asset):
				return _fail("Campus or race asset retained: " + asset)
		if last_mesh.get_ref():
			return _fail("Race mesh outlived the arena")
		for key in ["site_albedo", "site_relief"]:
			if ResourceLoader.has_cached(Regions.surface_path(key)):
				return _fail("Retained race texture: " + key)
	print("All 138 course paths, repeat laps and finish signs passed.")
	if _checked.is_empty():
		print("Packed academy unavailable. Skipped venue asset checks.")
	else:
		print("Rails, stands and crowd visibility passed. ", _checked.size(),
				" shared academy materials checked, ", _loops, " infields with warm-up circuits.")
	quit(0)


func _check_venue(model: Arena, line: Line) -> bool:
	var meshes := model.kit.meshes
	if not model.kit.complete() or model._rows.has(-1):
		return false
	for wing in ["CrowdLeft", "CrowdRight"]:
		var crowd := model.get_node_or_null(wing) as MultiMeshInstance3D
		if not crowd or crowd.get_child_count() != 2 or crowd.visibility_range_begin <= 0.0 \
				or crowd.visibility_range_end <= crowd.visibility_range_begin or crowd.multimesh.instance_count == 0:
			return false
		for detail: MultiMeshInstance3D in crowd.get_children():
			if detail.get_node_or_null(detail.visibility_parent) != crowd or detail.custom_aabb != crowd.custom_aabb \
					or detail.multimesh.instance_count == 0 or detail.visibility_range_end > 0.0:
				return false
	var track: ShaderMaterial = model.get_node("Track").mesh.surface_get_material(0)
	if not _independent_lighting(track) or track.get_shader_parameter("finishes") == null \
			or not is_equal_approx(track.get_shader_parameter("half_width"), line.width * 0.5):
		return false
	for key in _textures:
		if track.get_shader_parameter(key) != _textures[key]:
			return false
	var terraces := 0
	var sockets := 0
	for node in model.get_children():
		if node is MeshInstance3D and node.mesh:
			var mesh: Mesh = node.mesh
			if mesh.resource_name not in meshes:
				continue
			if mesh == meshes[Kit.TERRACES]:
				terraces += 1
				var anchor := line.sample(line.length-100, line.width*0.5)
				var front: Vector3 = anchor.affine_inverse() * (node.transform * Vector3(0, 0, -221))
				if front.x * line.outside <= line.width*0.5 or absf(front.z) > 0.01:
					return false
			elif mesh == meshes[Kit.CIRCUITS]:
				_loops += 1
			for i in mesh.get_surface_count():
				if not _outdoors(mesh.surface_get_material(i), node.get_active_material(i)):
					return false
		elif node is MultiMeshInstance3D and node.multimesh:
			var mesh: Mesh = node.multimesh.mesh
			if mesh == meshes[Kit.SOCKET]:
				sockets += node.multimesh.instance_count
			if mesh.resource_name in meshes and not _outdoors(mesh.surface_get_material(0), node.material_override):
				return false
	return terraces == 1 and sockets >= 3 * ceili(line.mesh_end()/4.0)


func _outdoors(source: ShaderMaterial, material: ShaderMaterial) -> bool:
	if not material or source == material or source.shader != material.shader:
		return false
	if _checked.has(material.get_instance_id()):
		return true
	_checked[material.get_instance_id()] = true
	for key in _textures:
		if source.get_shader_parameter(key) != null:
			return false
		if key in source.get_meta(Kit.SURFACES) and material.get_shader_parameter(key) != _textures[key]:
			return false
	return _independent_lighting(material) \
			and material.get_shader_parameter("finishes") == source.get_shader_parameter("finishes") \
			and (_independent_lighting(source) if Regions.available() else source.get_shader_parameter("use_site_maps") != false)


func _independent_lighting(material: ShaderMaterial) -> bool:
	# The renderer can expose the default daylight value after compiling a
	# shader. Headless Godot leaves an unset parameter null.
	var tint: Variant = material.get_shader_parameter("campus_light")
	if material.get_shader_parameter("use_site_maps") != false or tint not in [null, Vector4(1, 1, 1, 0)]:
		return false
	for key in ["site_indirect", "roof_height", "sun_height", "inner_sun", "site_grounds",
			"site_verges", "window_faces", "pond", "fountain", "pool_hall"]:
		if material.get_shader_parameter(key) != null:
			return false
	return true


func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
