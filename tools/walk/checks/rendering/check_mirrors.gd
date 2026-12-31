# Graphics regression test. The magenta ball is behind the real camera.
extends SceneTree

var failures := 0


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Run with Forward+ to check reflected pixels. On macOS use tools/walk/godot_offscreen.sh.")
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960, 540)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var game := (load("res://game/main/academy.tscn") as PackedScene).instantiate()
	game.get_node("Player").hide()
	game.get_node("HUD").hide()
	viewport.add_child(game)
	var mirrors := game.get_node("Mirrors")
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.make_current()
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	ball.scale = Vector3.ONE * 0.42
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color.MAGENTA
	ball.material_override = material
	viewport.add_child(ball)
	_expect(mirrors._walls.size() == 16, "sixteen mirror groups")
	# Verify selection for every group, including each floor and both wings.
	for wall: MeshInstance3D in mirrors._walls:
		camera.global_position = wall.to_global(Vector3(0, 0, -1.5))
		camera.look_at(wall.global_position)
		mirrors._process(0.0)
		_expect(mirrors._active == wall, "mirror at %s" % wall.global_position)

	var lighting: Environment = mirrors._reflection.environment
	_expect(lighting != game.get_node("Daylight").environment and lighting.tonemap_exposure == 1.
			and lighting.tonemap_mode == Environment.TONE_MAPPER_LINEAR, "linear reflection pass")
	var clock := game.get_node("Clock")
	clock.set_physics_process(false)
	for i in 3:
		clock.set_time([840., 1080., 1320.][i])
		camera.position = Vector3(-31.5 - 1.25 * i, 1.64, -174)
		camera.look_at(Vector3(-31.5, 1.45, -178.2365))
		ball.position = Vector3(-32.1 + 1.22 * i, 1.38 + 0.31 * i, -171.5)
		await _settle()
		var scene: Environment = game.get_node("Daylight").environment
		_expect(lighting.sky == scene.sky and lighting.ambient_light_color == scene.ambient_light_color
				and lighting.fog_light_color == scene.fog_light_color and not lighting.glow_enabled,
				"reflected room follows campus light at minute %d" % clock.minutes)
		var reflected := ball.position
		reflected.z = 2.0 * -178.2365 - ball.position.z
		var expected := Vector2i(camera.unproject_position(reflected))
		var image := viewport.get_texture().get_image()
		if image == null or image.is_empty() or not Rect2i(Vector2i.ZERO, viewport.size).has_point(expected):
			_expect(false, "missing mirror image")
			continue
		var color := image.get_pixelv(expected)
		_expect(color.r > color.g + 0.28 and color.b > color.g + 0.28,
				"reflected marker at %s, got %s" % [expected, color])
	camera.rotation = Vector3(0.0, PI, 0.0)
	await _settle()
	_expect(mirrors._active == null and mirrors._target.render_target_update_mode == SubViewport.UPDATE_DISABLED,
			"turning away stops the reflection viewport")
	print("Mirror checks: %d groups, 3 reflected positions, %d failures" % [mirrors._walls.size(), failures])
	quit(1 if failures else 0)


func _settle() -> void:
	for frame in 4:
		await process_frame
		RenderingServer.force_draw(false)


func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", message)
