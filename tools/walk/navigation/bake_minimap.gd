## tools/walk/godot_offscreen.sh --script res://tools/walk/navigation/bake_minimap.gd
## The only input scene is the shipped campus. No player, sky, daylight or LOD.
extends SceneTree

const Map := preload("res://game/main/ui/navigation/campus_map.gd")
const Practice := preload("res://game/main/activities/practice.gd")
const Pool: Dictionary = preload("res://game/main/career/workouts/venue_data.gd").CURRENT.pool
const SIZE := 4096
const TARGET := "res://art/ui/campus-minimap.png"


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Use tools/walk/godot_offscreen.sh for the two GPU passes.")
		quit(1)
		return
	var source: Node3D = load("res://art/academy.scn").instantiate()
	var names: PackedStringArray = source.get_meta("material_names")
	var palette := Image.create(1024, 1, false, Image.FORMAT_RGBA8)
	for i in names.size():
		palette.set_pixel(i, 0, _ink(names[i].to_lower().strip_edges()))
	var top := SubViewport.new()
	top.size = Vector2i(SIZE, SIZE)
	top.use_hdr_2d = true
	top.world_3d = World3D.new()
	top.world_3d.environment = Environment.new()
	top.world_3d.environment.background_mode = Environment.BG_COLOR
	top.world_3d.environment.background_color = Color.BLACK
	top.use_occlusion_culling = false
	top.mesh_lod_threshold = 0.0
	top.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(top)
	var camera := Camera3D.new()
	camera.position = Vector3(Map.CENTER.x, 180, Map.CENTER.y)
	camera.rotation.x = -PI / 2
	camera.set_orthogonal(Map.SPAN, 0.1, 400)
	top.add_child(camera)
	var survey := ShaderMaterial.new()
	survey.shader = preload("res://tools/walk/navigation/minimap_survey.gdshader")
	var bounds: Dictionary = Pool.bounds
	survey.set_shader_parameter("pool_min", Vector2(bounds.minX, bounds.minZ) - Vector2(2, 2))
	survey.set_shader_parameter("pool_max", Vector2(bounds.maxX, bounds.maxZ) + Vector2(2, 2))
	# Sub-pixel chalk and the shelter use common finishes elsewhere on campus.
	# Tag their actual triangles so only these features get extra contrast.
	var chalk := survey.duplicate() as ShaderMaterial
	var shelter := survey.duplicate() as ShaderMaterial
	chalk.set_shader_parameter("row_override", 1022.0)
	shelter.set_shader_parameter("row_override", 1023.0)
	palette.set_pixel(1022, 0, Color("fffef5"))
	palette.set_pixel(1023, 0, Color("5d9cc5", 0.8))
	for node in source.get_children():
		if node is MeshInstance3D and node.mesh:
			var mesh := MeshInstance3D.new()
			mesh.mesh = node.mesh
			mesh.transform = node.transform
			var label: String = node.get_meta("source_name", "")
			if label.begins_with("Cycle shelter"):
				mesh.material_override = shelter
			elif label.begins_with("Practice field") and "painted" in label:
				mesh.material_override = chalk
				# The 11.6 cm chalk is narrower than a map pixel. Sample the
				# same geometry at quarter-pixel offsets before outlining it.
				for corner in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
					var stroke := MeshInstance3D.new()
					stroke.mesh = node.mesh
					var offset: Vector2 = corner * (Map.SPAN / SIZE * .25)
					stroke.transform = node.transform.translated(Vector3(offset.x, 0, offset.y))
					stroke.material_override = chalk
					stroke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					top.add_child(stroke)
			else:
				mesh.material_override = survey
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			top.add_child(mesh)
	source.free()
	var heights := await _render(top)
	if not heights or heights.get_format() not in [Image.FORMAT_RGBH, Image.FORMAT_RGBAH]:
		printerr("Expected a linear half-float survey.")
		quit(1)
		return
	top.free()
	var page := SubViewport.new()
	page.size = Vector2i(SIZE, SIZE)
	page.disable_3d = true
	page.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(page)
	var paper := ColorRect.new()
	paper.size = page.size
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://tools/walk/navigation/minimap_ink.gdshader")
	paint.set_shader_parameter("survey", ImageTexture.create_from_image(heights))
	paint.set_shader_parameter("inks", ImageTexture.create_from_image(palette))
	paint.set_shader_parameter("center", Map.CENTER)
	paint.set_shader_parameter("span", Map.SPAN)
	# Practice markings are installed at runtime, outside the packed scene.
	paint.set_shader_parameter("lane", Vector4(Practice.START.x, Practice.START.z,
			Practice.LENGTH, Practice.HALF_WIDTH))
	paper.material = paint
	page.add_child(paper)
	var chart := await _render(page)
	page.free()
	if not chart or not _valid(chart):
		printerr("Empty or misaligned campus minimap. Kept the last good bake.")
		quit(1)
		return
	chart.convert(Image.FORMAT_RGB8)
	var err := chart.save_png(TARGET)
	print(TARGET, "  ", chart.get_size(), "  center ", Map.CENTER, "  span ", Map.SPAN,
			" m  ", error_string(err))
	quit(0 if err == OK else 1)


func _render(view: SubViewport) -> Image:
	await process_frame
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	RenderingServer.force_draw(false)
	for frame in 5:
		await process_frame
	return view.get_texture().get_image()


func _valid(chart: Image) -> bool:
	var water := chart.get_pixelv(Vector2i(Map.world_to_uv(Vector2(145, -57)) * SIZE))
	var track := chart.get_pixelv(Vector2i(Map.world_to_uv(Vector2(-35, -246)) * SIZE))
	return water.b > water.r and track.r > track.b


# Alpha selects a cartographic surface treatment, independent of material indices.
func _ink(label: String) -> Color:
	if "pool  /  sky" in label or "ripple glass" in label or "pond • deep" in label:
		return Color("41c8ed", 0.2)
	if "zelkova" in label or "alley maple" in label or "garden leaf" in label or "city greens" in label:
		return Color("65b66b", 0.4)
	if "hedge" in label or "garden •" in label or "azalea" in label or "clover" in label:
		return Color("81c962")
	if "football turf" in label:
		return Color("82d887" if "north" in label else "61c784", 0.7)
	if "lawn" in label or "grass" in label or "rye" in label:
		return Color("b9e587" if label.ends_with("0") or label.ends_with("2") else "a8dd7e", 0.6)
	if "cinder" in label or "harrowed" in label or "clay border" in label:
		return Color("ebaa76")
	if "chalk white" in label or "swim lane" in label:
		return Color("fffdf4")
	if "malachite" in label:
		return Color("6ed5be")
	if "zinc" in label or "roof" in label or "copper" in label:
		return Color("85abc8" if "slab" not in label else "a0bfd4", 0.8)
	if "asphalt" in label or "slate flags" in label:
		return Color("c2c7bc")
	if "terracotta" in label or "brick" in label or "clay" in label:
		return Color("ebac85")
	if "font  |" in label:
		return Color("fff1ce" if "stone" in label else "69ceea")
	if "stone" in label or "slab" in label or "sett " in label or "porcelain" in label:
		return Color("fff2d6")
	if "bark" in label or "oak" in label or "bench" in label or "wood" in label:
		return Color("be9465")
	return Color("f4e2bd", 0.0)
