# Fixed-step motion review using the same controller and viewport as the
# real-time test. Image readbacks here must never enter a timing report.
extends "res://tools/walk/capture/benchmark_walk.gd"

var scenery := false


func _arguments() -> PackedStringArray:
	var args := super._arguments()
	scenery = not args.is_empty() and args[0] == "--scenery"
	return args.slice(1) if scenery else args


func _recording() -> bool:
	return true


func _route(key: String, output: String, seconds: float) -> Dictionary:
	# Keep the spring arm, collisions and real input path for scenery previews.
	if scenery:
		game.get_node("HUD").hide()
		game.get_node("Clock").set_physics_process(false)
		game.get_node("CampusLife").set_physics_process(false)
		game.get_node("CampusLife").hide()
		if player.model:
			player.model.hide()
	var route: Array = ROUTES.get(key, EXTRA_ROUTES.get(key))
	await _settle(route)
	if not is_equal_approx(root.get_process_delta_time(), 1./60.):
		printerr("Use --fixed-fps 60 for motion review.")
		failed = true
		return {}
	var start := player.position
	var frames := roundi(60 * seconds)
	for i in frames:
		_move(route)
		await process_frame
		if RenderingServer.render_loop_enabled:
			await RenderingServer.frame_post_draw
		else:
			RenderingServer.force_draw(false, 1. / 60.)
		var image := viewport.get_texture().get_image()
		var path := output.path_join("%s-%04d.jpg" % [key, i])
		if image == null or image.is_empty() or image.save_jpg(path, .95) != OK:
			printerr("Could not write ", path)
			failed = true
			break
	Input.action_release(route[2])
	_key(KEY_SHIFT, false)
	print(key, " captured ", frames, " frames, from ", start, " to ", player.position)
	return {}
