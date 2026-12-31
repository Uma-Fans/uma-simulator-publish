# Run with a graphics renderer. Each PNG uses the gameplay scene, light and visibility rules.
extends SceneTree

const DEFAULT_VIEWS := [
	"court", "avenue", "classroom", "desk", "notes", "lesson", "silver", "turf",
	"campus", "dorms", "hall-single", "pier", "roof", "gate", "figures", "aerial",
	"stairs", "stacks", "armillary", "lunch", "coachseats", "marketlane", "glasshouse",
]


func _initialize() -> void:
	_capture.call_deferred()


func _capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or DisplayServer.get_name() == "headless":
		printerr("Use a graphics renderer and pass -- views.json output_directory [court avenue ...]")
		quit(1)
		return
	var views: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not views is Dictionary:
		printerr("Missing or invalid camera list: ", args[0])
		quit(1)
		return
	# Additional ground-level and mirror views outside the Blender timeline.
	views["shade"] = _detail_view(Vector3(5.05, 1.50, -10.), Vector3(6.10, .50, -14.9), .042)
	views["water-pool"] = _detail_view(Vector3(136.3, 3.21, -45.33), Vector3(139.2, 1.52, -48.5), .033)
	views["water-pond"] = _detail_view(Vector3(50.08, 1.56, -22.5), Vector3(47.1, .17, -25.8), .033)
	views["water-fountain"] = _detail_view(Vector3(-1.6, 1.57, -82.52), Vector3(0., .29, -84.46), .033)
	views["reeds"] = _detail_view(Vector3(54.35, .75, -26.18), Vector3(56.52, .45, -25.65), .035)
	views["nursery"] = _detail_view(Vector3(-48.03, 1.71, -23.43), Vector3(-47.33, 1.32, -22.35), .032)
	views["trellis"] = _detail_view(Vector3(92.76, 1.48, 91.42), Vector3(94.17, 1.78, 90.1), .029)
	views["mirror"] = _mirror_view(Vector3(-31.5, 1.65, -174.0))
	views["dance"] = _mirror_view(Vector3(-33, 10.1, -176.0))
	views["team"] = _mirror_view(Vector3(92, 1.62, -53.9), true)
	views["tailor"] = _mirror_view(Vector3(47.5, 1.45, -144.453), true)
	var names := args.slice(2) if args.size() > 2 else PackedStringArray(DEFAULT_VIEWS)
	for key in names:
		if not views.has(key):
			printerr("Unknown camera: ", key)
			quit(1)
			return
	if DirAccess.make_dir_recursive_absolute(args[1]) != OK:
		printerr("Cannot create ", args[1])
		quit(1)
		return

	var viewport := SubViewport.new()
	viewport.size = Vector2i(1600, 800)
	viewport.msaa_3d = root.msaa_3d
	viewport.screen_space_aa = root.screen_space_aa
	viewport.use_taa = root.use_taa
	viewport.mesh_lod_threshold = root.mesh_lod_threshold
	viewport.use_occlusion_culling = root.use_occlusion_culling
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var scene := load("res://game/main/academy.tscn") as PackedScene
	if not scene:
		printerr("Cannot load main scene. Check that art/academy-regions.pck has been built.")
		quit(1)
		return
	var game := scene.instantiate()
	game.get_node("Player").hide()
	game.get_node("HUD").hide()
	viewport.add_child(game)
	game.get_node("Clock").set_physics_process(false)
	game.get_node("CampusLife").set_physics_process(false)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.make_current()
	var campus := game.get_node("Campus")
	# Survey views can be hundreds of metres from the hidden player.
	campus.set_process(false)
	for key in names:
		_place(camera, views[key])
		# Advance wind and animated water by the same amount in the reference
		# and regional captures, even if all details are already cached.
		var deadline := Time.get_ticks_msec() + 30000
		var ticks := 0
		while ticks < 60 or (campus.regions and not campus.regions.settled()):
			if campus.regions:
				campus.regions.update(camera.global_position, Vector3.ZERO, false)
				if Time.get_ticks_msec() > deadline or campus.regions.failures:
					printerr("Failed to load scenery around ", key)
					quit(1)
					return
			await process_frame
			ticks += 1
		if ticks > 60:
			print("Extra streaming frames before ", key, ": ", ticks - 60)
		# Allow the screen-space lighting history to settle after each camera cut.
		for frame in 14:
			await process_frame
			RenderingServer.force_draw(false)
		var image := viewport.get_texture().get_image()
		var output := args[1].path_join(key + ".png")
		if image == null or image.is_empty() or image.save_png(output) != OK:
			printerr("Could not capture ", output)
			quit(1)
			return
		print(output)
	quit()


func _detail_view(at: Vector3, target: Vector3, height: float) -> Dictionary:
	var basis := Basis.looking_at(target - at)
	return {
		"position": at, "axes": [basis.x, basis.y, basis.z], "ortho": false,
		"near": .05, "far": 3000., "height": height, "offset": [0, 0],
	}


func _mirror_view(at: Vector3, west := false) -> Dictionary:
	return {
		"position": [at.x, at.y, at.z],
		"axes": [[0,0,-1], [0,1,0], [1,0,0]] if west else [[1,0,0], [0,1,0], [0,0,1]],
		"ortho": false, "near": 0.05, "far": 3500.0, "height": 0.05, "offset": [0,0],
	}


func _place(camera: Camera3D, view: Dictionary) -> void:
	var axes: Array = view.axes
	camera.transform = Transform3D(_vec(axes[0]), _vec(axes[1]), _vec(axes[2]), _vec(view.position))
	if view.ortho:
		camera.set_orthogonal(view.height, view.near, view.far)
	else:
		var offset := Vector2(view.offset[0], view.offset[1])
		camera.set_frustum(view.height, offset, view.near, view.far)


func _vec(v: Variant) -> Vector3:
	return Vector3(v[0], v[1], v[2])
