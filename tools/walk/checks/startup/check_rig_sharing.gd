## Experimental mode can reuse a GLB across a campus body, portrait and
## race. A shared mesh must not imply shared controls, poses or weather.
extends SceneTree

const Roster := preload("res://game/main/player/character_roster.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const Wardrobe := preload("res://game/main/player/wardrobe.gd")
const Drips := preload("res://game/main/rendering/weather/runners/drip_tips.gd")
const Materials := preload("res://game/main/rendering/character_materials.gd")

var _checks := 0
var _failed := 0
var _files := 0
var _wardrobe := Wardrobe.new()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		push_error(message)


func _run() -> void:
	Settings.memory_tier = Settings.MemoryTier.EXPERIMENTAL
	for slug in Roster.discover():
		if Roster.shared_rig(slug):
			_pair(slug, "")
		for style in _wardrobe.catalogue(slug):
			_pair(slug, style)
	if not _files:
		print("No local GLBs available for the sharing check.")
	else:
		print("Rig sharing: %d character/outfit combinations, %d/%d passed" % [_files, _checks - _failed, _checks])
	quit(int(_failed > 0))


func _pair(slug: String, style: String) -> void:
	_files += 1
	var label := slug + "/" + style
	var campus := _wardrobe.instantiate(slug, style)
	var race := _wardrobe.instantiate(slug, style)
	var portrait := _wardrobe.instantiate(slug, style, false)
	if not campus or not race or not portrait:
		_check(false, "Cannot load " + label)
		for model in [campus, race, portrait]:
			if model:
				model.free()
		return
	_check(campus.name == race.name and campus.get_meta(&"fitted_eyes", "") == race.get_meta(&"fitted_eyes", ""),
			"Identity and eye fit " + label)
	root.add_child(campus)
	root.add_child(race)
	root.add_child(portrait)
	_check(campus.get_meta(&"wardrobe_style", "") == style and race.get_meta(&"wardrobe_style", "") == style,
			"Unexpected outfit fallback " + label)
	var template := weakref(campus.get_meta(&"_rig_template")) as WeakRef
	_check(template.get_ref() == race.get_meta(&"_rig_template"), "Did not reuse " + label)
	_surfaces(campus, race, portrait, label)
	_poses(campus, race, label)
	_weather(campus, race, label)
	campus.free()
	portrait.free()
	_check(template.get_ref() != null, "Last copy still owns the rig " + label)
	race.free()
	_check(template.get_ref() == null, "Rig retained after last copy " + label)


func _surfaces(campus: Node3D, race: Node3D, portrait: Node3D, label: String) -> void:
	var body := campus.find_children("*", "MeshInstance3D", true, false)
	var track := race.find_children("*", "MeshInstance3D", true, false)
	var neutral := portrait.find_children("*", "MeshInstance3D", true, false)
	_check(not body.is_empty() and body.size() == track.size() and body.size() == neutral.size(), "Geometry " + label)
	for i in mini(mini(body.size(), track.size()), neutral.size()):
		var a: MeshInstance3D = body[i]
		var b: MeshInstance3D = track[i]
		_check(a != b and a.mesh == b.mesh and a.mesh == neutral[i].mesh, "Shared geometry " + label)
		for surface in a.mesh.get_surface_count():
			var shader := a.get_active_material(surface) as ShaderMaterial
			if shader:
				var other := b.get_active_material(surface) as ShaderMaterial
				_check(other and other != shader and other.get_shader_parameter("atlas") == shader.get_shader_parameter("atlas"),
						"Separate shaders, same texture " + label)
				_check(neutral[i].get_active_material(surface) is StandardMaterial3D, "Neutral portrait " + label)
		if a.get_blend_shape_count():
			a.set_blend_shape_value(0, .72)
			_check(not is_equal_approx(b.get_blend_shape_value(0), .72), "Independent expression " + label)


func _poses(campus: Node3D, race: Node3D, label: String) -> void:
	var a := campus.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var b := race.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_check(a != b and a.get_bone_count() == b.get_bone_count(), "Separate skeletons " + label)
	for i in mini(a.get_bone_count(), b.get_bone_count()):
		_check(a.get_bone_name(i) == b.get_bone_name(i) and a.get_bone_rest(i).is_equal_approx(b.get_bone_rest(i)),
				"Different rest transform " + label)
	var head := a.find_bone("Head")
	var prior := b.get_bone_pose_rotation(head)
	a.set_bone_pose_rotation(head, Quaternion(Vector3.UP, .21) * prior)
	_check(b.get_bone_pose_rotation(head).is_equal_approx(prior), "Independent pose " + label)


func _weather(campus: Node3D, race: Node3D, label: String) -> void:
	Materials.set_weather(campus, Vector2(.1, .2), Vector2(.3, .4))
	Materials.set_lighting(campus, Vector4.ONE)
	_check(not race.has_meta(Materials.MOISTURE) and not race.has_meta(&"_runner_light"), "Weather and lighting " + label)
	if not campus.has_meta(Drips.META):
		return
	var a := campus.get_meta(Drips.META) as Drips
	var b := race.get_meta(Drips.META) as Drips
	_check(a != b and a.rig != b.rig and a.tips.size() == b.tips.size(), "Separate rain anchors " + label)
	for i in mini(a.tips.size(), b.tips.size()):
		_check(a.tips[i] != b.tips[i] and a.tips[i].indices == b.tips[i].indices, "Rain anchor binding " + label)
