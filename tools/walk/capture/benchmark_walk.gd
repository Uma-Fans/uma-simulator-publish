# Measure rendered, moving gameplay without relying on window focus or a fixed FPS.
# Run with a graphics driver and --disable-vsync.
extends SceneTree

const GameSettings := preload("res://game/main/settings/game_settings.gd")

const ROUTES := {
	# Start, yaw, action, running, optional viewing pitch in degrees.
	"avenue": [Vector3(0, 0.1, -7), 0., "walk_forward", true],
	"court": [Vector3(-2.1, 0.07, -65), 0., "walk_forward", false],
	"arcade": [Vector3(19, 0.14, -80.5), 0., "walk_forward", false],
	"classroom": [Vector3(14.9, 0.13, -127.55), PI / 2.0, "walk_forward", false],
	"mirror": [Vector3(-35, 0.15, -174), 0., "walk_right", false],
	"track": [Vector3(78, 0.1, -213), 0., "walk_forward", true],
	"gate": [Vector3(0, 0.12, 3), 0., "walk_forward", true],
	"bridge": [Vector3(44.33, 0.14, -18.15), 0., "walk_forward", false],
	"entrance": [Vector3(0, 0.11, -100), 0., "walk_forward", false],
	"dorms": [Vector3(-29.71, 0.16, 29), PI, "walk_forward", false],
	"street": [Vector3(-84.9, 0.23, 164.06), -2.32, "walk_forward", false],
	"market": [Vector3(258.28, 0.23, -10.72), -1.53, "walk_forward", false],
	"canopy": [Vector3(0, .11, -15), 0., "walk_forward", true, 17.],
	"fountain": [Vector3(6.8, .11, -84), PI / 2., "walk_right", false, -12.],
	"pool": [Vector3(152.65, 1.74, -54), PI / 2., "walk_right", false, -16.],
	"roses": [Vector3(87.35, .097, 91.88), -PI/2., "walk_forward", false],
	"library": [Vector3(-.35, .15, -138.30), 0., "walk_forward", false],
	"lunch": [Vector3(-55.2, .15, -70.), 0., "walk_forward", false],
	"gallery": [Vector3(33., 4.73, -118.32), PI/2., "walk_forward", false],
	"orchard": [Vector3(-46., .18, -23.06), -PI/2., "walk_forward", false],
	"cafe": [Vector3(284.03, .19, 25.79), -PI/2., "walk_forward", false],
	"to_gate": [Vector3(0., .08, -42.), PI, "walk_forward", true],
	"shade": [Vector3(-5.16, .06, -13.75), 0., "walk_forward", true, 13.],
}

# Optional side views and short walks. Keep the 23-route default stable for
# before/after timings. The garden and dorm room have under six metres of floor.
const EXTRA_ROUTES := {
	"garden": [Vector3(-152.05, .09, 99.536), .81, "walk_forward", false],
	"dormroom": [Vector3(-.834, 4., 53.145), PI, "walk_forward", false],
	"shore": [Vector3(54., .13, -20.25), 0., "walk_left", false, -13.],
	"straight": [Vector3(70., .14, -228.), PI/2., "walk_forward", true],
}

var viewport: Viewport
var game: Node
var player: CharacterBody3D
var default_pitch: float
var failed := false
var present := false
var framebuffer := Vector2i(1280, 720)
var render_percent := 100
var start_hour := -1.0
var quality := "high"
var weather := "clear"
var weather_phase := ""
var upscaler := "bilinear"
var shadows := ""


func _initialize() -> void:
	_run.call_deferred()


func _arguments() -> PackedStringArray:
	return OS.get_cmdline_user_args()


func _option(arg: String) -> bool:
	if arg.begins_with("--weather-phase="):
		weather_phase = arg.trim_prefix("--weather-phase=")
		return weather_phase in ["shower", "storm", "clearing", "powder", "thaw"]
	if arg.begins_with("--weather="):
		weather = arg.trim_prefix("--weather=").to_lower()
		return weather.to_upper() in GameSettings.CampusWeather
	if arg.begins_with("--quality="):
		quality = arg.trim_prefix("--quality=").to_lower()
		return quality.capitalize() in GameSettings.PRESETS
	if arg.begins_with("--shadows="):
		shadows = arg.trim_prefix("--shadows=").to_lower()
		return shadows.capitalize() in GameSettings.PRESETS
	if arg.begins_with("--upscaler="):
		upscaler = arg.trim_prefix("--upscaler=").to_lower()
		return upscaler in ["bilinear", "fsr2"]
	if arg == "--present":
		present = true
		return true
	if arg.begins_with("--size="):
		var pixels := arg.trim_prefix("--size=").split("x")
		if pixels.size() != 2 or not pixels[0].is_valid_int() or not pixels[1].is_valid_int():
			return false
		framebuffer = Vector2i(pixels[0].to_int(), pixels[1].to_int())
		return framebuffer.x >= 2 and framebuffer.y >= 2
	if arg.begins_with("--scale="):
		var percent := arg.trim_prefix("--scale=")
		render_percent = percent.to_int()
		return percent.is_valid_int() and render_percent >= 50 and render_percent <= 100
	if arg.begins_with("--hour="):
		var hour := arg.trim_prefix("--hour=")
		start_hour = hour.to_float()
		return hour.is_valid_float() and start_hour >= 0.0 and start_hour < 24.0
	return false


func _run() -> void:
	var args := _arguments()
	while not args.is_empty() and args[0].begins_with("--"):
		if not _option(args[0]):
			printerr("Invalid option ", args[0], ". Use --weather=auto|clear|cloudy|rain|snow, --weather-phase=shower|storm|clearing|powder|thaw, --present, --size=WIDTHxHEIGHT, --scale=50..100 --hour=0..23, --quality/--shadows=high|balanced|performance or --upscaler=bilinear|fsr2.")
			quit(1)
			return
		args = args.slice(1)
	if args.is_empty() or DisplayServer.get_name() == "headless":
		printerr("Pass output directory, optional seconds per route and route names, using a graphics renderer.")
		quit(1)
		return
	var output := args[0]
	var seconds := args[1].to_float() if args.size() > 1 else 3.0
	if seconds <= 0 or not is_finite(seconds) or DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	if present:
		if root.mode == Window.MODE_MINIMIZED or root.size != framebuffer or _recording():
			printerr("Presentation timing needs a visible ", framebuffer, " game window. Got ", root.size)
			quit(1)
			return
		viewport = root
	else:
		# The embedded driver can advance the real render loop without a
		# desktop window. Repeated force_draw() can leave the engine frame
		# counter stalled and prevent occlusion culling from settling.
		# Keep the real render clock for particle motion in captures too.
		RenderingServer.render_loop_enabled = DisplayServer.get_name() == "embedded"
		var target := SubViewport.new()
		target.size = framebuffer
		# Match the main window's canvas_items / expand HUD layout.
		var ratios := Vector2(framebuffer) / Vector2(root.content_scale_size)
		target.size_2d_override = Vector2i((Vector2(framebuffer) / minf(ratios.x, ratios.y)).round())
		target.size_2d_override_stretch = true
		target.msaa_3d = root.msaa_3d
		target.use_taa = root.use_taa
		target.screen_space_aa = root.screen_space_aa
		target.use_occlusion_culling = root.use_occlusion_culling
		target.mesh_lod_threshold = GameSettings.mesh_threshold(framebuffer.y)
		target.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(target)
		viewport = target
	var settings := GameSettings.new()
	settings.set_preset(GameSettings.PRESETS.find(quality.capitalize()) as GameSettings.Quality)
	if not shadows.is_empty():
		settings.shadows = GameSettings.PRESETS.find(shadows.capitalize()) as GameSettings.Quality
	shadows = GameSettings.PRESETS[settings.shadows].to_lower()
	settings.scaling = GameSettings.Scaling.FSR2 if upscaler == "fsr2" else GameSettings.Scaling.BILINEAR
	settings.render_percent = render_percent
	if upscaler == "fsr2" and not settings.use_fsr2():
		printerr("FSR2 requires Forward+ and --scale below 100.")
		quit(1)
		return
	if weather_phase:
		weather = "snow" if weather_phase in ["powder", "thaw"] else "rain"
	settings.campus_weather = GameSettings.CampusWeather[weather.to_upper()]
	settings.apply_viewport(viewport)
	game = load("res://game/main/academy.tscn").instantiate()
	viewport.add_child(game)
	var clock := game.get_node("Clock")
	if start_hour >= 0.0:
		clock.set_time(start_hour * 60.0)
	else:
		start_hour = clock.minutes / 60.0
	player = game.get_node("Player")
	player.orbit.settings = settings
	settings.apply_campus(viewport)
	game.get_node("Weather").state.start_campus(settings.campus_weather)
	player.orbit.capture(false)
	default_pitch = player.orbit.rotation.x
	print("Gameplay at ", framebuffer, ", presented ", present, ", start hour ", start_hour,
			", 3D scale ", viewport.scaling_3d_scale, ", ", RenderingServer.get_video_adapter_name(),
			", MSAA ", viewport.msaa_3d, ", TAA ", viewport.use_taa, ", FXAA ", viewport.screen_space_aa,
			", LOD ", viewport.mesh_lod_threshold, ", preset ", quality, ", shadows ", shadows,
			", mode ", viewport.scaling_3d_mode, ", atlas ", settings.shadow_size())
	var results := {}
	var routes := Array(args.slice(2)) if args.size() > 2 else ROUTES.keys()
	for key in routes:
		if not ROUTES.has(key) and not EXTRA_ROUTES.has(key):
			printerr("Unknown route: ", key)
			quit(1)
			return
		if weather_phase:
			_stage_weather()
		results[key] = await _route(key, output, seconds)
	if not _recording():
		var report := FileAccess.open(output.path_join("timing.json"), FileAccess.WRITE)
		if not report:
			printerr("Cannot write timing.json to ", output)
			quit(1)
			return
		report.store_string(JSON.stringify(results, "\t"))
		report.close()
	RenderingServer.render_loop_enabled = true
	quit(1 if failed else 0)


# Test fixtures only. The regular campus menu never exposes a storm switch.
func _stage_weather() -> void:
	var control := game.get_node("Weather")
	control.reset_history()
	control.state = control.WeatherState.new()
	control.state.campus_seed = 11 if weather_phase == "storm" else 0
	control.state.start_campus(player.orbit.settings.campus_weather)
	if weather_phase == "storm":
		# Seed 11 starts a gust at 8 s and discharges at 24 s. Leave
		# room for _settle's 42 frames before the camera starts moving.
		control.state.advance_campus(22.5, 1., true)
	elif weather_phase in ["clearing", "thaw"]:
		control.state.mode = GameSettings.CampusWeather.CLEAR
		control.state.advance_campus(22. if weather_phase == "thaw" else 2., 1., true)


func _recording() -> bool:
	return false


func _key(code: Key, pressed: bool) -> void:
	if Input.is_key_pressed(code) == pressed:
		return
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _move(route: Array) -> void:
	_key(KEY_SHIFT, route[3])
	Input.action_press(route[2])


func _settle(route: Array) -> Image:
	for action in ["walk_right", "walk_left", "walk_forward", "walk_back"]:
		Input.action_release(action)
	_key(KEY_SHIFT, false)
	player.reset_position()
	player.position = route[0]
	player.orbit.rotation.y = route[1]
	player.orbit.rotation.x = deg_to_rad(route[4]) if route.size() > 4 else default_pitch
	player.facing.rotation.y = PI + float(route[1])
	player.reset_physics_interpolation()
	var fixed := true
	var image: Image
	for i in 42:
		await process_frame
		if RenderingServer.render_loop_enabled:
			await RenderingServer.frame_post_draw
		else:
			RenderingServer.force_draw(false, root.get_process_delta_time())
		if i == 29 and not _recording():
			# Reading a frame stalls Metal's queue. Refill it during the
			# rest of the stationary warm-up, before pressing any keys.
			image = viewport.get_texture().get_image()
		if i > 1 and not is_equal_approx(root.get_process_delta_time(), 1./60.):
			fixed = false
	if fixed and not _recording():
		printerr("Remove --fixed-fps for a real-time benchmark.")
		failed = true
	return image


func _route(key: String, output: String, seconds: float) -> Dictionary:
	var route: Array = ROUTES.get(key, EXTRA_ROUTES.get(key))
	var image := await _settle(route)
	var start := player.position
	_move(route)
	var frame_us: Array[int] = []
	var draws := 0
	var primitives := 0
	var shadow := 0
	var visible := 0
	var reflections := 0
	var shadow_draws := 0
	var models = game.get_node("CampusLife").models
	var mirrors = game.get_node("Mirrors")
	var updates: int = mirrors.update_count
	var deferred: int = models.deferred_count
	var attaches: int = models.attach_count
	var attach_us: int = models.attach_usec
	var previous: int = attach_us
	var events := []
	var surfaces := Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)
	var specializations := Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)
	var stamp := Time.get_ticks_usec()
	var last := stamp
	while last - stamp < seconds * 1e6:
		_move(route)
		await process_frame
		if RenderingServer.render_loop_enabled:
			await RenderingServer.frame_post_draw
		else:
			RenderingServer.force_draw(false, root.get_process_delta_time())
		var now := Time.get_ticks_usec()
		frame_us.append(now - last)
		last = now
		draws += viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		primitives += viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		shadow += viewport.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
		shadow_draws += viewport.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		if previous != models.attach_usec:
			events.append([frame_us.size() - 1, models.attach_usec - previous])
			previous = models.attach_usec
		visible += int(player.facing.is_visible_in_tree())
		reflections += int(mirrors._active != null)
	# Include the final GPU fence in throughput. Percentiles use all
	# submitted frame intervals, including the first motion frame.
	var end_image := viewport.get_texture().get_image()
	var elapsed := Time.get_ticks_usec() - stamp
	Input.action_release(route[2])
	_key(KEY_SHIFT, false)
	var travel := player.position.distance_to(start)
	var n := frame_us.size()
	var times := frame_us.duplicate()
	times.sort()
	var slow := times.slice(-ceili(n * 0.01))
	var fps := 1e6 * n / elapsed
	var low: float = 1e6 * slow.size() / slow.reduce(func(a, b): return a + b)
	var late := 0
	var spikes := 0
	for us in frame_us:
		late += int(us > 16666)
		spikes += int(us > 33000)
	var target := (6. if route[3] else 2.) * elapsed * 1e-6
	if (not image or not end_image or image.get_size() != framebuffer or end_image.get_size() != framebuffer
			or not is_equal_approx(viewport.scaling_3d_scale, render_percent / 100.0) or image.get_data() == end_image.get_data()
			or not player.model or not player.model.is_visible_in_tree() or not game.get_node("HUD").visible
			or visible < n * .95 or absf(travel - target) > maxf(.5, target*.08)
			or (key == "mirror" and reflections < .95 * n)):
		printerr("Invalid gameplay sample: ", key, " visible ", visible, "/", n, " mirror ", reflections)
		failed = true
	if (not image or not end_image or image.save_png(output.path_join(key + "-start.png")) != OK
			or end_image.save_png(output.path_join(key + "-end.png")) != OK):
		printerr("Cannot save gameplay evidence for ", key)
		failed = true
	print("%s: %.1f fps (%.1f low), %.2f ms mean, %.2f ms p95, %.1f M prim, %.1f M shadow, %d calls, %d frames, %.2f m from %s to %s, %d reflections" % [
			key, fps, low, 0.001 * elapsed / n, 0.001 * times[ceili(0.95 * n) - 1], primitives / (1e6 * n), shadow / (1e6 * n),
			roundi(float(draws) / n), n, travel, start, player.position, reflections])
	print("  p99 %.2f ms max %.2f ms late %d spikes %d shadow calls %d NPC %d" % [
			.001 * times[ceili(.99 * n) - 1], .001 * times[-1], late, spikes, roundi(float(shadow_draws) / n), models.attach_count - attaches])
	return {"weather": weather, "weather_phase": weather_phase, "quality": quality, "shadow_quality": shadows, "upscaler": upscaler,
			"scaling_mode": viewport.scaling_3d_mode, "taa": viewport.use_taa, "screen_aa": viewport.screen_space_aa,
			"shadow_draws": float(shadow_draws) / n, "mirror_updates": mirrors.update_count - updates,
			"npc_attaches": models.attach_count - attaches, "npc_attach_us": models.attach_usec - attach_us,
			"npc_deferred": models.deferred_count - deferred, "npc_events": events,
			"surface_compiles": Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE) - surfaces,
			"specializations": Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION) - specializations,
			"p99_ms": .001 * times[ceili(.99 * n) - 1], "peak_ms": .001 * times[-1],
			"over_16_67_ms": late, "over_33_ms": spikes, "presented": present, "framebuffer": [framebuffer.x, framebuffer.y],
			"render_loop": RenderingServer.render_loop_enabled, "mesh_lod_threshold": viewport.mesh_lod_threshold,
			"render_percent": render_percent, "start_hour": start_hour,
			"fps": fps, "low_1pct": low, "mean_ms": 0.001 * elapsed / n,
			"p95_ms": 0.001 * times[ceili(0.95 * n) - 1], "frame_us": frame_us, "distance_m": travel,
			"elapsed_us": elapsed, "fence_us": elapsed - (last - stamp),
			"visible_frames": visible, "mirror_frames": reflections, "shadows": float(shadow) / n, "primitives": float(primitives) / n, "draws": float(draws) / n}
