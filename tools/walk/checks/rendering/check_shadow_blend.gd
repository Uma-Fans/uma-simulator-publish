# Follow the same one-metre strip of pavement from baked to live sunlight.
extends SceneTree


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("The shadow check needs a rendering device.")
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.use_taa = root.use_taa
	viewport.mesh_lod_threshold = root.mesh_lod_threshold
	viewport.use_occlusion_culling = root.use_occlusion_culling
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var game := (load("res://game/main/academy.tscn") as PackedScene).instantiate()
	game.get_node("Player").hide()
	game.get_node("HUD").hide()
	viewport.add_child(game)
	var eye := Camera3D.new()
	eye.fov = 58.
	eye.rotation.x = deg_to_rad(-9.)
	viewport.add_child(eye)
	eye.make_current()
	# Lock exposure so entering shelter cannot compensate for a bright seam.
	game.get_node("Bounce").set_process(false)
	var failed := false
	for patch in [Vector3(-2., .04, -22.5), Vector3(19., .04, -93.5)]:
		var values: Array[float] = []
		for depth in [17.5, 14.5, 11.5]:
			eye.position = patch + Vector3(0., 1.49, depth)
			for frame in 16:
				await process_frame
				RenderingServer.force_draw(false)
			var image := viewport.get_texture().get_image()
			var total := 0.
			var width := 1.7 if patch.x < 0. else .85
			for x in range(-32, 33):
				for z in range(-5, 5):
					var point: Vector3 = patch + Vector3(width * x / 32., 0., -.1 * z)
					var pixel := Vector2i(eye.unproject_position(point).round())
					total += image.get_pixelv(pixel).get_luminance()
			values.append(total * 255. / 650.)
		print(patch, " baked, overlap, live brightness ", values)
		# Allow small changes from perspective, filtering and wind.
		if (values[0] < 30. or values[0] > 200.
				or values[1] > maxf(values[0], values[2]) + 10.
				or values[1] < minf(values[0], values[2]) - 10.):
			printerr("Unexpected shadow transition at ", patch)
			failed = true
	quit(1 if failed else 0)
