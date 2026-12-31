# Exercise the packed light field through the actual gameplay and roster.
extends SceneTree

const CharacterMaterials := preload("res://game/main/rendering/character_materials.gd")

var failures := 0
var checks := 0


func _initialize() -> void:
	_check.call_deferred()


func _expect(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", note)


func _check_materials(part: MeshInstance3D, slug: String) -> void:
	for index in part.mesh.get_surface_count():
		var source := part.mesh.surface_get_material(index) as StandardMaterial3D
		var active := part.get_surface_override_material(index) as ShaderMaterial
		var label := "%s / %s / %d" % [slug, part.name, index]
		_expect(source != null and active != null, label + " keeps the original mesh material")
		if not source or not active:
			continue
		_expect(active.get_shader_parameter("atlas") == source.albedo_texture
				and active.get_shader_parameter("tint") == source.albedo_color, label + " uses the original colour")
		var slot := source.resource_name
		if "_face" in slot or "_eye" in slot or "_hair" in slot:
			_expect(active.get_shader_parameter("facial") == ("_hair" not in slot), label + " facial fill")
		var expected := CharacterMaterials.OPAQUE
		if source.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			expected = CharacterMaterials.ALPHA
		elif source.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
			expected = CharacterMaterials.ALPHA_PREPASS
		_expect(active.shader == expected, label + " keeps the original transparency mode")


func _check() -> void:
	var game := (load("res://game/main/academy.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	var bounce := game.get_node("Bounce")
	var player := game.get_node("Player")
	var view: Environment = game.get_node("Daylight").environment
	var outdoors := Vector3(10., 1.5, 10.)
	var indoors := Vector3(18., 1.5, -125.4)
	var open: Color = bounce.sample(outdoors)
	var room: Color = bounce.sample(indoors)
	_expect(open.a > .55 and room.a < .09, "sunlit gate and sheltered classroom")
	_expect(room.r > 0. and room.g > 0. and room.b > 0., "indirect light reaches classroom")
	_expect(bounce.sample(Vector3(-260, 2, -350)) == bounce.OUTDOORS, "outside the volume")
	for x in [-192., 0., 192.]:
		for y in [0., 24.]:
			for z in [-272., -80., 112.]:
				var p := Vector3(x, y, z)
				var c: Color = bounce.sample(p)
				_expect(c.r >= 0. and c.g >= 0. and c.b >= 0. and c.a >= 0. and c.a <= 1., "field boundary " + str(p))
	for lamp: DirectionalLight3D in [bounce.sky, bounce.ground]:
		_expect(lamp.light_cull_mask == bounce.CHARACTER and not lamp.shadow_enabled
				and lamp.light_specular == 0., "diffuse fill on character layer only")
	for mesh: MeshInstance3D in game.get_node("Campus").find_children("*", "MeshInstance3D", true, false):
		if mesh.layers & bounce.CHARACTER:
			_expect(false, "unexpected fill on " + str(mesh.get_path()))
			break
	_expect(not player.roster.is_empty(), "existing character roster")
	for index in player.roster.size():
		player.select_character(index)
		var parts := player.model.find_children("*", "MeshInstance3D", true, false) as Array
		var lit := not parts.is_empty()
		for part: MeshInstance3D in parts:
			lit = lit and (part.layers & bounce.CHARACTER) != 0 and (part.layers & 1) == 1
			_check_materials(part, player.roster[index])
		_expect(lit, player.roster[index] + " receives bounce and remains in the main pass")
		await process_frame
	bounce._adapt(outdoors, 1./60.)
	var base := view.tonemap_exposure
	bounce._adapt(indoors, 1./60.)
	var inside := view.tonemap_exposure
	_expect(inside > base and inside <= base * 1.441, "bounded indoor exposure on cut")
	bounce.last_eye = outdoors
	bounce._adapt(outdoors, 1./60.)
	_expect(view.tonemap_exposure > base and view.tonemap_exposure < inside, "smooth change on foot")
	print("Daylight: %d/%d checks passed, %d models" % [checks-failures, checks, player.roster.size()])
	quit(1 if failures else 0)
