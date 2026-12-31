## The launcher prepares only the playable base. The scene consumes it once.
## No packed scene, reflection array or mesh lives in a permanent static cache.
extends RefCounted

const Settings := preload("res://game/main/settings/game_settings.gd")
const ROOT := "res://art/regions/"
const INDEX := ROOT + "index.json"
const BASE := ROOT + "base.scn"
const SOURCE := "res://art/academy.scn"
const PACK := "academy-regions.pck"
const VERSION := 3
const TINY_BASE := ROOT + "base_tiny.scn"
const TINY_ENV := ROOT + "sky_tiny.res"
const DAYLIGHT := "res://game/main/rendering/summer_daylight.tres"
const SURFACES := {
	"site_grounds": "res://art/academy-summer/grounds.res",
	"site_verges": ROOT + "verges.res",
	"site_albedo": "res://art/academy-summer/albedo.res",
	"site_relief": "res://art/academy-summer/relief.res",
}

static var _mounted := false
static var _prepared: PackedScene
static var _windows: Texture2DArray
static var _sky: Environment
static var _textures: Dictionary[String, Texture] = {}
static var _costs := PackedInt64Array()


static func pack_path() -> String:
	if OS.has_feature("editor"):
		return "res://art/" + PACK
	var directory := OS.get_executable_path().get_base_dir()
	if OS.get_name() == "macOS":
		directory = directory.path_join("../Resources").simplify_path()
	return directory.path_join("tracen").path_join(PACK)


static func mount() -> Error:
	if _mounted:
		return OK
	var path := pack_path()
	if not FileAccess.file_exists(path):
		# Allow source tools to inspect the original bake before splitting.
		return OK if OS.has_feature("editor") and FileAccess.file_exists(SOURCE) else ERR_FILE_NOT_FOUND
	if not ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(path), false):
		return ERR_FILE_CORRUPT
	_mounted = true
	return OK


static func available() -> bool:
	return _mounted


static func detail_path(id: int) -> String:
	return ROOT + "mesh_%04d.res" % id


static func experimental() -> bool:
	return Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL


static func environment() -> Environment:
	if not experimental():
		return load(DAYLIGHT) as Environment
	if _sky:
		return _sky
	if mount() != OK or not ResourceLoader.exists(TINY_ENV):
		return null
	return load(TINY_ENV) as Environment


static func base_path() -> String:
	return TINY_BASE if experimental() else BASE


static func surface_path(key: String) -> String:
	if Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL:
		return ROOT + key + "_bc7.res"
	return SURFACES[key]


## The race kit and campus must share the same cached texture arrays.
static func surface_textures() -> Dictionary[String, Texture2DArray]:
	var arrays: Dictionary[String, Texture2DArray] = {}
	for key: String in ["site_albedo", "site_relief"]:
		var path := surface_path(key)
		var texture := load(path) as Texture2DArray if ResourceLoader.exists(path) else null
		if not texture or texture.get_layers() != 19:
			return {}
		arrays[key] = texture
	return arrays


static func _load_surfaces() -> Error:
	if Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL:
		var device := RenderingServer.get_rendering_device()
		if device and not device.texture_is_format_supported_for_usage(
				RenderingDevice.DATA_FORMAT_BC7_UNORM_BLOCK, RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT):
			return ERR_UNAVAILABLE
	var arrays := surface_textures()
	if arrays.is_empty():
		return ERR_FILE_CORRUPT
	for key in arrays:
		_textures[key] = arrays[key]
	for key: String in ["site_grounds", "site_verges"]:
		var path := surface_path(key)
		if not ResourceLoader.exists(path):
			return ERR_FILE_NOT_FOUND
		_textures[key] = load(path) as Texture2D
		if not _textures[key]:
			return ERR_FILE_CORRUPT
	return OK


static func prepare() -> Error:
	release()
	var error := mount()
	if error != OK:
		return error
	if available():
		var file := FileAccess.open(INDEX, FileAccess.READ)
		if not file:
			return ERR_FILE_NOT_FOUND
		var data: Variant = JSON.parse_string(file.get_as_text())
		if not data is Dictionary or not data.get("bytes") is Array:
			return ERR_FILE_CORRUPT
		# The shared profiles are unchanged from the previous distribution.
		if data.get("version") != VERSION and (experimental() or data.get("version") != 2):
			return ERR_FILE_CORRUPT
		var sizes: Array = data.bytes
		if experimental():
			if not data.get("extra_bytes") is Array or data.extra_bytes.is_empty():
				return ERR_FILE_CORRUPT
			sizes = sizes + data.extra_bytes
			_sky = environment()
			if not _sky or not _sky.sky:
				release()
				return ERR_FILE_CORRUPT
		for amount in sizes:
			if not (amount is float or amount is int) or amount <= 0 or amount != floor(amount) or amount > 1073741824:
				release()
				return ERR_FILE_CORRUPT
			_costs.append(int(amount))
		var path: String = ROOT + ["window_faces.res", "window_low.res", "window_tiny.res"][Settings.memory_tier]
		if _costs.is_empty() or not ResourceLoader.exists(path) or not ResourceLoader.exists(base_path()):
			release()
			return ERR_FILE_NOT_FOUND
		_windows = load(path) as Texture2DArray
		if not _windows or _windows.get_layers() != 96:
			release()
			return ERR_FILE_CORRUPT
		error = _load_surfaces()
		if error != OK:
			release()
			return error
	elif Settings.memory_tier != 0:
		# Never silently retry a reduced-memory request with the entire scene.
		return ERR_FILE_NOT_FOUND
	_prepared = load(base_path() if available() else SOURCE) as PackedScene
	if not _prepared or not _prepared.can_instantiate() or (available() and not _valid_base(_prepared.get_state())):
		release()
		return ERR_FILE_CORRUPT
	return OK


static func _valid_base(state: SceneState) -> bool:
	var surfaces := false
	var windows := false
	var count_ok := false
	for j in state.get_node_property_count(0):
		var key := state.get_node_property_name(0, j)
		var value: Variant = state.get_node_property_value(0, j)
		if key == &"metadata/surface_materials" and value is Dictionary:
			for id in SURFACES:
				if not value.get(id) is Array or value[id].is_empty():
					return false
			surfaces = true
		if key == &"metadata/window_materials" and value is Array:
			windows = not value.is_empty()
		if key == &"metadata/region_count":
			count_ok = value == _costs.size()
	return windows and surfaces and count_ok


static func release() -> void:
	_prepared = null
	_sky = null
	_windows = null
	_textures.clear()
	_costs = PackedInt64Array()


static func instantiate() -> Node3D:
	if not _prepared and prepare() != OK:
		return null
	var campus := _prepared.instantiate() as Node3D
	if campus and available():
		for material: ShaderMaterial in campus.get_meta("window_materials"):
			material.set_shader_parameter("window_faces", _windows)
		var bindings: Dictionary = campus.get_meta("surface_materials")
		for key in _textures:
			for material: ShaderMaterial in bindings[key]:
				material.set_shader_parameter(key, _textures[key])
		campus.set_meta("region_bytes", _costs)
	release()
	return campus


## The compact meshes carry the exact same material objects as the close view.
## This keeps current weather, lighting and reflections across a visual swap.
static func bind_detail(mesh: ArrayMesh, simple: Mesh) -> bool:
	if not mesh or mesh.get_surface_count() != simple.get_surface_count() or mesh.resource_name != simple.resource_name:
		return false
	for i in mesh.get_surface_count():
		mesh.surface_set_material(i, simple.surface_get_material(i))
	return true
