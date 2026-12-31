@tool
extends Node3D

const Settings := preload("res://game/main/settings/game_settings.gd")
const Index := preload("res://game/main/campus/region_index.gd")
const RegionStream := preload("res://game/main/campus/region_stream.gd")
const StairCollision := preload("res://game/main/campus/stair_collision.gd")
const GLASS := preload("res://game/main/rendering/shaders/glass.gdshader")
const POOL := "Athletics • Swimming pool • ripple glass"

# Positive allowlist. Shared desks, seats, movable books, meals, doors,
# markers and landmarks never inherit the cutoff of a nearby decoration.
const CLUTTER := [
	"Plant nursery", "Garden   /   mixed herbs and flowers", "Staff desk accessories",
	"Quartermaster • inventory boxes", "Quartermaster • practice balls", "Quartermaster • colour tubs",
	"Recovery • flask", "Recovery • kit bag", "Pair   /   bound slippers",
	"Setting   /   porcelain & folded linen", "Bottle, pepper mill and linen", "Desk lamp",
	"Articulated lamp", "Study pendant", "Changing • basin and fittings", "Spider plant",
	"Reading room   /   orange step", "Monitor, leads and keyboard", "Rock garden",
	"Study   /   letter and glasses", "Paper and brushes", "Armrest   /   insert and pivot",
]

var regions: RegionStream
var _grounds_released := false
var _player: CharacterBody3D
var _preview: Node3D
var _settings: Settings
var _tier := -1
var _small: Array[MeshInstance3D] = []
var _detail: Dictionary[MeshInstance3D, Vector3] = {}


func _ready() -> void:
	if Engine.is_editor_hint() and DisplayServer.get_name() == "headless":
		return
	var campus := Index.instantiate()
	if not campus:
		push_error("Cannot load campus. Check that the campus assets are installed.")
		if not Engine.is_editor_hint():
			get_tree().quit(1)
		return

	_bind_water(campus)
	var stairs: StairCollision = preload("res://game/main/campus/stair_collision.res")
	stairs.install(campus)
	if not Engine.is_editor_hint():
		# Physics must be present before the first player movement tick.
		preload("res://game/main/campus/water_collision.gd").install(campus)
		add_to_group(Settings.CAMPUS_GROUP)
		add_child(campus)
		if campus.has_meta("region_bytes"):
			_player = $"../Player"
			regions = RegionStream.new(campus, Settings.memory_tier)
			regions.memory_pressure.connect(_trim_caches)
			regions.update(_player.position, Vector3.ZERO, false)
		# New profiles have no settings file. Wait until runtime furniture
		# and doors are installed before indexing their final mesh names.
		get_parent().ready.connect(_initial_detail, CONNECT_ONE_SHOT)
		return

	# Keep the generated nodes out of the editor's scene tree. Their existing
	# render instances can still draw the full map without per-node gizmos.
	_preview = campus
	set_notify_transform(true)
	_sync_preview()


func _process(_delta: float) -> void:
	if regions:
		var hidden := get_viewport().disable_3d
		if _grounds_released and not hidden:
			_set_grounds(true)
		regions.update(_player.position, _player.velocity, hidden)


func _trim_caches() -> void:
	var book := get_node_or_null("../Career")
	if book and book.is_node_ready():
		book.trim_caches()


func release_hidden_scenery() -> void:
	if regions:
		regions.trim()
		if Index.experimental() and get_viewport().disable_3d and not _grounds_released:
			_set_grounds(false)


## The book and stadium never sample the two campus ground maps.
## Keep the shared track materials. Reload the maps before drawing campus
## again, including after a failed venue load or a field workout.
func _set_grounds(resident: bool) -> void:
	var bindings: Dictionary = get_child(0).get_meta("surface_materials")
	for key in ["site_grounds", "site_verges"]:
		var texture := load(Index.surface_path(key)) as Texture2D if resident else null
		if resident and not texture:
			push_error("Unable to restore campus surface " + key)
		for material: ShaderMaterial in bindings[key]:
			material.set_shader_parameter(key, texture)
	_grounds_released = not resident


func _initial_detail() -> void:
	if _tier < 0:
		_apply_detail(Settings.Quality.HIGH)


func apply_quality(settings: Settings) -> void:
	_settings = settings
	if not get_viewport().size_changed.is_connected(_resize):
		get_viewport().size_changed.connect(_resize)
	$"../Bounce".cycle.apply_quality(settings.quality, settings.lighting, settings.shadows)
	$"../Mirrors".set_quality(settings.mirrors)
	if _tier != settings.quality:
		_apply_detail(settings.quality)


func _apply_detail(tier: int) -> void:
	_tier = tier
	if _detail.is_empty():
		_index_detail()
	for part in _small:
		part.visibility_range_end = [144., 92., 56.][_tier]
		part.visibility_range_end_margin = [18., 12., 8.][_tier]
		part.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	# Only decorative meshes get a range limit. Doors, interactables,
	# architecture and tree silhouettes remain available at every distance.
	for part in _detail:
		var original := _detail[part]
		part.lod_bias = original.x * [1., .92, .76][_tier]
		var end := original.y
		if _tier != Settings.Quality.HIGH and original.z > 0.:
			var limit := original.z * (1.4 if _tier == Settings.Quality.BALANCED else 1.)
			end = minf(end, limit) if end > 0. else limit
		part.visibility_range_end = end


func _resize() -> void:
	_settings.resize_viewport(get_viewport())


func _index_detail() -> void:
	for part in get_child(0).get_children():
		if not part is MeshInstance3D or not part.mesh:
			continue
		var key: String = part.mesh.resource_name
		var label := key.get_basename()
		if part.visibility_range_end == 0. and (label in CLUTTER or label.ends_with("/  Satchel")):
			var box: AABB = part.global_transform * part.get_aabb()
			if box.get_longest_axis_size() <= 1. and not part.get_child_count():
				_small.append(part)
				continue
		var limit := 0.
		if key.begins_with("Hedge • clipped box"):
			limit = 92.
		elif key.begins_with("Iris border"):
			limit = 58.
		elif key.begins_with("Paper and brushes") or key.begins_with("Stacks   /   catalogue markers") or key.begins_with("Armrest   /   insert and pivot"):
			limit = 32.
		elif not key.begins_with("Zelkova") and not key.begins_with("Pocket woodland"):
			continue
		_detail[part as MeshInstance3D] = Vector3(part.lod_bias, part.visibility_range_end, limit)


# All transparent surfaces share a single ShaderMaterial. Look up the pool
# by name because the row can move when Blender materials are added.
func _bind_water(campus: Node) -> void:
	var names: PackedStringArray = campus.get_meta("material_names")
	var pool := names.find(POOL)
	if pool < 0:
		push_error("Missing pool water in the campus material table.")
		return
	for child in campus.get_children():
		if child is MeshInstance3D and child.mesh:
			var mesh: Mesh = child.mesh
			for surface in mesh.get_surface_count():
				var material := mesh.surface_get_material(surface) as ShaderMaterial
				if material and material.shader == GLASS:
					material.set_shader_parameter("pool_row", pool)
					return
	push_error("The campus has no transparent material.")


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED or what == NOTIFICATION_VISIBILITY_CHANGED:
		if _preview and is_inside_tree():
			_sync_preview()


func _sync_preview() -> void:
	var scenario := get_world_3d().scenario
	var origin := global_transform * _preview.transform
	var shown := is_visible_in_tree()
	# The packer places all meshes, lights and the occluder directly under Campus.
	for child in _preview.get_children():
		if child is VisualInstance3D:
			var handle: RID = child.get_instance()
			RenderingServer.instance_set_transform(handle, origin * child.transform)
			RenderingServer.instance_set_scenario(handle, scenario)
			RenderingServer.instance_set_visible(handle, shown and child.visible)


func _exit_tree() -> void:
	if regions:
		regions.close()
		regions = null
	if _preview:
		# The detached preview owns the render instances, including on tab changes.
		_preview.free()
		_preview = null
		request_ready()
