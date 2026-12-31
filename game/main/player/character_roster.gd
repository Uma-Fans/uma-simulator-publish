extends RefCounted

const Assets := preload("res://game/main/player/character_assets.gd")
const CharacterMaterials := preload("res://game/main/rendering/character_materials.gd")
const EyeSocket := preload("res://game/main/animation/eye_socket.gd")
const DripTips := preload("res://game/main/rendering/weather/runners/drip_tips.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")

const I18n := preload("res://game/main/i18n/i18n.gd")


static func discover() -> PackedStringArray:
	var roster := PackedStringArray()
	var shared := Assets.shared_directory()
	if not shared.is_empty() and DirAccess.dir_exists_absolute(shared):
		for name in DirAccess.get_files_at(shared):
			if name.ends_with(".glb") and Assets.is_glb(shared.path_join(name)):
				roster.append(name.get_basename())
	if DirAccess.dir_exists_absolute(Assets.LOCAL):
		for name in ResourceLoader.list_directory(Assets.LOCAL):
			if name.ends_with(".glb") and not roster.has(name.get_basename()):
				roster.append(name.get_basename())
	roster.sort()
	if roster.has("special-week"):
		roster.remove_at(roster.find("special-week"))
		roster.insert(0, "special-week")
	return roster


# The portrait studio has its own neutral light and uses the original materials.
static func instantiate_in_world(slug: String, prepared: SharedRig = null) -> Node3D:
	var model := prepared.instantiate() if prepared else instantiate(slug, true)
	if model:
		CharacterMaterials.apply(model)
	return model


static func _valid_slug(slug: String) -> bool:
	return not slug.is_empty() and slug == slug.get_file() and slug.is_valid_filename()


static func shared_rig(slug: String) -> SharedRig:
	if not _valid_slug(slug):
		return null
	var shared := Assets.shared_directory()
	var path := shared.path_join(slug + ".glb")
	if not shared.is_empty() and Assets.is_glb(path):
		return SharedRig.new(slug, path)
	# A fresh setup places the same GLB inside the project. The editor's
	# PackedScene no longer exposes the source vertices for drip anchors.
	if OS.has_feature("editor"):
		var local := ProjectSettings.globalize_path(Assets.LOCAL + slug + ".glb")
		if Assets.is_glb(local):
			return SharedRig.new(slug, local)
	return null


static func instantiate(slug: String, in_world := false) -> Node3D:
	var rig := shared_rig(slug)
	if rig:
		rig.decode(in_world)
		return rig.instantiate()
	if not _valid_slug(slug):
		return null
	var path := Assets.LOCAL + slug + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	return scene.instantiate() if scene else null


# A race, a portrait and the player's campus body can use the same GLB.
# Capture the neutral scene before applying any instance lighting or poses.
# No template owns a live node, and the registry owns only weak references.
class RigTemplate:
	var scene := PackedScene.new()
	var modified: int
	var points: Array[DripTips.Tip] = []

	func create() -> Node3D:
		var model := scene.instantiate() as Node3D
		if not model:
			return null
		# Each copy binds its own skeleton, including the wet hair anchors.
		var tips := DripTips.new()
		for point in points:
			var tip := DripTips.Tip.new()
			tip.part = point.part
			tip.bones = point.bones
			tip.points = point.points
			tip.weights = point.weights
			tips.tips.append(tip)
		tips.attach(model)
		model.set_meta(&"_rig_template", self)
		return model


# A single use document. Only decode() runs on a worker for approaching
# classmates. Scene generation, shading and skeleton binding stay on the main thread.
class SharedRig:
	static var _resident: Dictionary[String, WeakRef] = {}
	var slug: String
	var _path: String
	var _template: RigTemplate
	var _key := ""
	var _modified := 0
	var _document := GLTFDocument.new()
	var _state := GLTFState.new()
	var _fitted := false
	var _tips := DripTips.new()

	func _init(key: String, path: String) -> void:
		slug = key
		_path = path
		if Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL:
			# Two roster variants may point at one outfit file, but eye
			# fitting and animation selection also depend on the roster slug.
			_key = path + "|" + slug
			_modified = FileAccess.get_modified_time(path)
			var active: WeakRef = _resident.get(_key)
			if active:
				var existing: RigTemplate = active.get_ref()
				if existing and existing.modified == _modified:
					_template = existing

	func decode(in_world := true) -> void:
		if not in_world:
			_modified = 0
			_template = null
		if _template:
			return
		_state.handle_binary_image = GLTFState.HANDLE_BINARY_IMAGE_MODE_EMBED_AS_UNCOMPRESSED
		var error := _document.append_from_file(_path, _state)
		if error != OK:
			push_error("Cannot load %s: %s" % [_path, error_string(error)])
			_state = null
		elif in_world:
			_fitted = EyeSocket.fit_import(_state, slug)
			_tips.collect(_state)

	func instantiate() -> Node3D:
		if _template:
			return _template.create()
		if not _state:
			return null
		var model := _document.generate_scene(_state) as Node3D
		if model:
			model.name = slug
			if _fitted:
				model.set_meta(&"fitted_eyes", slug)
			if _modified:
				var source := RigTemplate.new()
				if source.scene.pack(model) == OK:
					source.modified = _modified
					source.points.assign(_tips.tips)
					_resident[_key] = weakref(source)
					model.set_meta(&"_rig_template", source)
			_tips.attach(model)
		return model


static func display_name(slug: String) -> String:
	var base := I18n.character(slug)
	for variant in ["halloween", "mummy"]:
		if slug.ends_with("-" + variant):
			return I18n.t("variant." + variant, [base])
	return base


# Controls may sit between anatomical joints. Require ancestry and a usable rest
# vector, not a particular bone index or an immediate parent in one exporter.
static func compatible(rig: Skeleton3D) -> bool:
	var chains := [["Hip", "Waist", "Spine", "Chest", "Neck", "Head"]]
	for side: String in ["_L", "_R"]:
		chains.append(["Hip", "Thigh" + side, "Knee" + side, "Ankle" + side, "Toe" + side])
		chains.append(["Chest", "Shoulder" + side, "Arm" + side, "Elbow" + side, "Wrist" + side, "Hand_Attach" + side])
	for chain: Array in chains:
		var ancestor := -1
		for name: String in chain:
			var joint := rig.find_bone(name)
			if joint < 0 or rig.get_bone_parent(joint) < 0:
				return false
			var rest := rig.get_bone_global_rest(joint)
			if not rest.is_finite() or is_zero_approx(rest.basis.determinant()):
				return false
			if ancestor >= 0:
				var parent := rig.get_bone_parent(joint)
				while parent >= 0 and parent != ancestor:
					parent = rig.get_bone_parent(parent)
				if parent != ancestor:
					return false
				if rest.origin.distance_to(rig.get_bone_global_rest(ancestor).origin) < .0001:
					return false
			ancestor = joint
	return true
