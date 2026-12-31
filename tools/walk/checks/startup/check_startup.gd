## Cold path. Deliberately do not preload any classroom, HUD, race or player scripts.
## Use a real renderer for byte counts. Run -- --missing in a copy without maps.
extends SceneTree

const HEAVY := [
	"res://art/academy.scn", "res://art/regions/base.scn", "res://art/regions/race.res",
	"res://art/academy-summer/daylight.hdr", "res://art/academy-summer/grounds.res",
	"res://art/academy-summer/albedo.res", "res://art/ui/campus-minimap.png",
	"res://art/regions/minimap-low.res", "res://art/regions/minimap-tiny.res",
	"res://game/main/academy.tscn", "res://art/regions/base_tiny.scn", "res://art/regions/race_tiny.res",
	"res://art/regions/sky_tiny.res", "res://art/regions/window_tiny.res", "res://art/academy-summer/indirect.res",
	"res://art/regions/site_albedo_bc7.res", "res://art/regions/site_grounds_bc7.res",
	"res://art/regions/window_faces.res", "res://art/regions/window_low.res",
]
var failed := false
var launch_error := OK
var peak := 0
var frames := 0
var started := Time.get_ticks_usec()
var longest := 0
var _prior := 0
var intervals := PackedFloat64Array()


func _initialize() -> void:
	_run.call_deferred()


func _sample() -> void:
	var device := RenderingServer.get_rendering_device()
	var now := Time.get_ticks_usec()
	if _prior:
		longest = maxi(longest, now - _prior)
		intervals.append((now - _prior) * .001)
	_prior = now
	if device:
		peak = maxi(peak, device.get_memory_usage(RenderingDevice.MEMORY_TOTAL))
	frames += 1


func _mark(stage: String) -> void:
	var report := {"stage":stage, "frames":frames, "elapsed_ms":(Time.get_ticks_usec() - started) * .001,
			"max_frame_ms": longest * .001, "godot_heap_bytes":OS.get_static_memory_usage()}
	if not intervals.is_empty():
		intervals.sort()
		for p in [50, 95, 99]:
			report["p%d_ms" % p] = intervals[ceili(p * .01 * intervals.size()) - 1]
		intervals.clear()
	var device := RenderingServer.get_rendering_device()
	if device:
		report.total = device.get_memory_usage(RenderingDevice.MEMORY_TOTAL)
		report.buffers = device.get_memory_usage(RenderingDevice.MEMORY_BUFFERS)
		report.textures = device.get_memory_usage(RenderingDevice.MEMORY_TEXTURES)
		peak = maxi(peak, report.total)
		report.peak = peak
	print("Startup ", JSON.stringify(report))
	longest = 0


func _check(ok: bool, description: String) -> void:
	if not ok:
		failed = true
		push_error(description)


func _light() -> void:
	for path: String in HEAVY:
		_check(not ResourceLoader.has_cached(path), "Loaded before entry: " + path)


func _key(code: Key) -> void:
	for state in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.pressed = state
		root.push_input(event)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var tier := args.find("--tier")
	var path := "user://startup-test-%d.cfg" % OS.get_process_id()
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var launcher := scene.instantiate()
	launcher.set("settings_file", path)
	if DisplayServer.get_name() == "headless":
		root.size = Vector2i(1280, 720)
	if tier >= 0:
		if tier + 1 >= args.size() or args[tier + 1] not in ["0", "1", "2"]:
			push_error("Expected --tier 0, 1 or 2")
			quit(1)
			return
		var config := ConfigFile.new()
		config.set_value("graphics", "memory_tier", int(args[tier+1]))
		# A saved profile otherwise replaces --resolution with the default 720p.
		config.set_value("display", "window_size", root.size)
		if "--fullscreen" in args:
			config.set_value("display", "window_mode", Window.MODE_EXCLUSIVE_FULLSCREEN)
		_check(config.save(path) == OK, "Write isolated profile")
	process_frame.connect(_sample)
	print("Device ", RenderingServer.get_video_adapter_name(), " ", RenderingServer.get_current_rendering_driver_name(),
			" ", RenderingServer.get_current_rendering_method(), " ", root.size, " ", Engine.get_version_info().string)
	_mark("before title")
	root.add_child(launcher)
	current_scene = launcher
	await process_frame
	await process_frame
	_mark("title")
	_check(launcher.get("title") != null and launcher.title.visible, "No title")
	_light()
	_key(KEY_O)
	await process_frame
	_check(launcher.settings_page != null, "O opens Settings")
	_light()
	_key(KEY_ESCAPE)
	await process_frame
	_key(KEY_B)
	await process_frame
	_check(launcher.career != null and launcher.career.visible, "B opens sign-in")
	_light()
	_mark("sign in")
	_key(KEY_ESCAPE)
	await process_frame
	launcher.entry_failed.connect(func(error: Error) -> void: launch_error = error)
	_mark("entry requested")
	var title_taa := root.use_taa
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	var deadline := Time.get_ticks_msec() + 60000
	while current_scene == launcher and not launch_error and Time.get_ticks_msec() < deadline:
		await process_frame
	if "--missing" in args:
		_check(launch_error != OK and current_scene == launcher, "Missing map must fail at entry only")
		_check(root.use_taa == title_taa, "Recover the original AA state after a failed launch")
		_key(KEY_ESCAPE)
		await process_frame
		_check(launcher.title.visible, "Back from failure")
		_light()
	elif launch_error or current_scene == launcher:
		_check(false, "Entry timed out or failed: " + error_string(launch_error))
	else:
		_mark("entered")
		var academy := current_scene
		var campus := academy.get_node("Campus")
		_check(academy.get_node("Player").can_process(), "Player must accept input")
		_check(campus.regions != null and not ResourceLoader.has_cached(HEAVY[0]), "Full map loaded")
		var profile: int = academy.get_node("Player/Orbit").settings.requested_memory_tier
		if tier >= 0:
			_check(profile == int(args[tier+1]), "Profile was lost")
		if profile != 0:
			_check(not ResourceLoader.has_cached(HEAVY[6]), "Full minimap on low")
			_check(not ResourceLoader.has_cached("res://art/regions/window_faces.res"), "Full windows on low")
		var world := academy.get_node("Daylight") as WorldEnvironment
		if profile == 2:
			for asset: String in [HEAVY[1], HEAVY[3], "res://art/academy-summer/indirect.res",
					"res://art/regions/window_low.res", "res://game/main/rendering/summer_daylight.tres"]:
				_check(not ResourceLoader.has_cached(asset), "Oversized experimental dependency: " + asset)
			var material := world.environment.sky.sky_material as ShaderMaterial
			_check(material.get_shader_parameter("panorama").get_width() == 1024, "Compact sky")
			_check(world.environment.sky.radiance_size == Sky.RADIANCE_SIZE_64
					and not world.environment.ssao_enabled and not world.environment.ssr_enabled,
					"Experimental lighting uses the smaller sky and skips screen-space passes")
			var limit := clampf(sqrt(518400.0 / (root.size.x * root.size.y)), .1, .75)
			_check(not root.use_taa and root.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA
					and is_equal_approx(root.scaling_3d_scale, limit) and root.positional_shadow_atlas_size <= 1024,
					"Experimental viewport limits are active before the first draw")
		else:
			_check(world.environment.sky.radiance_size == Sky.RADIANCE_SIZE_128
					and world.environment.ssao_enabled and root.use_taa and is_equal_approx(root.scaling_3d_scale, 1.),
					"Standard lighting and temporal AA stay active at default quality")
		for surface in ["albedo", "relief", "grounds"]:
			_check(ResourceLoader.has_cached("res://art/regions/site_%s_bc7.res" % surface) == (profile == 2),
					"Wrong compressed surface set: " + surface)
			_check(ResourceLoader.has_cached("res://art/academy-summer/%s.res" % surface) == (profile != 2),
					"Wrong original surface set: " + surface)
		for frame in 330:
			await process_frame
			if frame == 0:
				_mark("first frame")
		_mark("courtyard")
		if campus.regions:
			var stream = campus.regions
			print("Tier ", profile, " detail bytes ", stream.reserved_bytes, " assets ", stream.active_ids().size())
			_check((stream.loads > 0 or stream.pressure_events > 0) and stream.failures == 0, "Detail did not arrive")
		# Preserve the stationary frame-330 comparison before exercising WASD.
		var player := academy.get_node("Player") as CharacterBody3D
		var origin := player.position
		Input.action_press("walk_forward")
		for tick in 60:
			await physics_frame
			if player.position.distance_to(origin) > .05:
				break
		Input.action_release("walk_forward")
		_check(player.position.distance_to(origin) > .05, "Player did not move")
		_mark("movement")
		if DisplayServer.get_name() == "headless":
			for pixels: Vector2i in [Vector2i(1920, 1080), Vector2i(3840, 2160), Vector2i(1280, 720)]:
				root.size = pixels
				await process_frame
				_check(is_equal_approx(root.scaling_3d_scale, 960.0 / pixels.x if profile == 2 else 1.0),
						"Resize campus viewport at " + str(pixels))
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	print("Cold start ", "failed" if failed else "passed")
	quit(int(failed))
