extends SceneTree

const I18n := preload("res://game/main/i18n/i18n.gd")

const RacePanel := preload("res://game/main/racing/race_panel.gd")
const Camera := preload("res://game/main/racing/race_camera.gd")
const Feedback := preload("res://game/main/racing/skills/race_skill_feedback.gd")
const Line := preload("res://game/main/racing/course/course_line.gd")
const PracticeRig := preload("res://game/main/player/practice_rig.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const CatalogIndex := preload("res://game/main/career/state/catalog_index.gd")
const Wire := preload("res://game/main/apis/wire.gd")
const ProfileList := preload("res://game/main/apis/catalog/types/ProfileList.gd")
const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const RaceEntry := preload("res://game/main/apis/race/models/RaceEntry.gd")
const RunnerSnapshot := RaceSnapshot.RunnerSnapshot
const Phase := RunnerSnapshot.RacePhase
const Weather := Wire.Weather
const Limits := Wire.Limits
const RaceExit := preload("res://game/main/apis/race_exit.gd")
# Two real inputs to the same storm scheduler used for saved races.
const STORM_ID := "0a1ea781-3942-4edc-9c8d-ecfaa05bb000"
const CALM_ID := "0a1ea781-3942-4edc-9c8d-ecfaa05bb9a5"


# Headless Godot skips GPU atlas changes. Verify the calls at the settings boundary.
class QualityProbe extends Settings:
	var shadow_calls := 0
	var restored: Viewport

	func apply_shadows() -> void:
		shadow_calls += 1
		super.apply_shadows()

	func apply_campus(view: Viewport) -> void:
		restored = view
		super.apply_campus(view)


# Real panel, HUD, control sampler and actor graph, no network.
class RecordedInput extends RacePanel.StreamClient:
	var controls: Array[Vector3] = []

	func control(pace: float, steering: float, effort: float) -> int:
		controls.append(Vector3(pace, steering, effort))
		_sequence += 1
		return _sequence - 1


class FailedStart extends RacePanel.StreamClient:
	func control(_pace: float, _steering: float, _effort: float) -> int:
		_fail("Lost connection on first input")
		return -1


var max_speed_error := 0.0
var bend_yaw := 0.0
var _screen: Viewport
var _output := "res://backend/target"
var _capture_failed := false
var _attempt := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var language := I18n.DEFAULT
	var weather := Weather.Value.SUNNY
	var condition := "Firm"
	var timing := ""
	for arg in OS.get_cmdline_user_args():
		if arg == "--rain":
			weather = Weather.Value.RAINY
		elif arg in ["--storm", "--calm-rain"]:
			weather = Weather.Value.RAINY
			_attempt = STORM_ID if arg == "--storm" else CALM_ID
		elif arg == "--snow":
			weather = Weather.Value.SNOWY
		elif arg == "--heavy":
			condition = "Heavy"
		elif arg.begins_with("--timing="):
			timing = arg.trim_prefix("--timing=").capitalize()
			if timing not in Settings.PRESETS or DisplayServer.get_name() == "headless":
				printerr("Race timing needs a graphics driver and high, balanced or performance.")
				quit(1)
				return
		elif arg.begins_with("--output="):
			_output = arg.trim_prefix("--output=")
		elif arg.begins_with("--locale="):
			language = arg.trim_prefix("--locale=")
	I18n.set_language(language)
	var profiles: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://backend/target/profile-list.json"))
	var initial: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://backend/target/fixture/field.json"))
	if not Wire.accepts("ProfileList", profiles) or not Wire.accepts("RaceSnapshot", initial):
		push_error("Expected the Scala catalog and race frame fixtures")
		quit(1)
		return
	var catalog := CatalogIndex.new(ProfileList.new(profiles))
	var frame := RaceSnapshot.new(initial)
	if frame.field.size() != Limits.MAX_RUNNERS:
		push_error("Expected a full starting grid")
		quit(1)
		return
	if not _feedback(frame.field[0]):
		push_error("Repeated, resumed or instantaneous skill cues")
		quit(1)
		return
	if not _camera_response():
		push_error("Race camera axes or field of view lost their speed layers")
		quit(1)
		return
	if not _all_starts(catalog):
		push_error("Starting projection or world heading diverged from a packaged course")
		quit(1)
		return
	var team: Array[int] = [100101,100201,112001,101301,105802,106601,109701,112701,100301]
	var controlled := frame.field[4].runnerId
	var model: Node3D
	var settings := QualityProbe.new()
	if DisplayServer.get_name() == "headless":
		# Two athletes share a slug. Only the controlled ID may receive this local rig.
		team[5] = team[4]
		model = PracticeRig.new().build(controlled)
		model.name = "WardrobeProbe"
		settings.set_preset(Settings.Quality.PERFORMANCE)
	var grid: Array[RaceEntry] = []
	for i in frame.field.size():
		var profile := catalog.profiles[team[i]]
		grid.append(RaceEntry.new({
			"runnerId": frame.field[i].runnerId, "profileId": profile.profileId,
			"style": Wire.Contracts.TYPES.Style[0], "skills": [],
			"stats": profile.stats.to_wire(), "aptitudes": profile.aptitudes.to_wire(),
		}))
	var dirt := "--dirt" in OS.get_cmdline_user_args()
	var course_id := 10106 if dirt else 10606
	var course := catalog.courses[course_id]
	if model and not _failed_start(catalog, course_id, grid, controlled, frame):
		model.free()
		push_error("A failed first control must close once without publishing a later update")
		quit(1)
		return
	_screen = root
	if DisplayServer.get_name() == "embedded":
		# The embedded driver has no drawable desktop window. Composite
		# both the actual race viewport and the HUD into this texture.
		var screen := SubViewport.new()
		screen.size = Vector2i(1280, 720)
		screen.use_taa = root.use_taa
		screen.mesh_lod_threshold = root.mesh_lod_threshold
		screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(screen)
		_screen = screen
	var panel := RacePanel.new()
	panel.stream.free()
	panel.stream = RecordedInput.new()
	_screen.add_child(panel)
	settings.sensitivity = 30
	settings.invert_y = true
	settings.zoom_speed = 75
	if timing:
		settings.set_preset(Settings.PRESETS.find(timing) as Settings.Quality)
	settings.render_percent = 100 if timing else 80
	panel.world.settings = settings
	var setup_start := Time.get_ticks_usec()
	panel.setup(catalog.installed(course_id), course, catalog.profiles, grid, controlled, weather,
			catalog.info.skillNames, false, model, condition)
	if _attempt:
		panel.world.weather_system.start_attempt(_attempt)
	if timing:
		print("Race panel setup: %.1f ms" % ((Time.get_ticks_usec() - setup_start) * .001))
	var viewport := panel.world.get_viewport()
	if viewport != panel.race_view or viewport.size != root.size or not is_equal_approx(viewport.scaling_3d_scale, settings.render_percent / 100.):
		push_error("Race does not use the selected window and 3D resolution")
		quit(1)
		return
	var threshold := settings.lod_threshold(root.size.y)
	if viewport.use_taa != (settings.aa == Settings.AA.TAA) or settings.shadow_calls != 1 \
			or not is_equal_approx(viewport.mesh_lod_threshold, threshold) \
			or (settings.aa == Settings.AA.FXAA and viewport.screen_space_aa != Viewport.SCREEN_SPACE_AA_FXAA):
		push_error("Race viewport diverged from the academy quality settings")
		quit(1)
		return
	if _screen != root:
		viewport.size = _screen.size
		viewport.mesh_lod_threshold = settings.lod_threshold(_screen.size.y)
	if model and model.get_parent() != panel.world.actors[controlled]:
		push_error("The controlled athlete did not adopt its independent model")
		quit(1)
		return
	for i in grid.size():
		var id := grid[i].runnerId
		if model and panel.world.actors[id].has_node("WardrobeProbe") != (id == controlled):
			push_error("The wardrobe model must belong only to the controlled athlete")
			quit(1)
			return
		if absf(panel.world._seen[id].y - frame.field[i].lane) > 0.001:
			push_error("Countdown order differs from the starting lanes")
			quit(1)
			return
	if timing:
		await _time_pack(panel, frame, dirt)
		return
	if not _race_cues(panel.world, grid, frame):
		push_error("Race cues, fatigue estimate or shared rival particle limit diverged")
		quit(1)
		return
	panel.hud.countdown = "3"
	panel.world.countdown(3, RacePanel.COUNT_SECONDS)
	for i in 8:
		await process_frame
	if DisplayServer.get_name() != "headless":
		await _capture("grid-dirt.png" if dirt else "grid.png")
		panel.world.camera.position = panel.world.gate.transform * Vector3(4,1.2,-5.8)
		panel.world.camera.look_at(panel.world.gate.position + Vector3.UP*1.62)
		panel.world.set_process(false)
		await process_frame
		await _capture("gate-detail-dirt.png" if dirt else "gate-detail.png")
		panel.world.set_process(true)
	if not await _launch(panel, frame, dirt):
		push_error("Gate shot, pre-held input or first live heading")
		quit(1)
		return
	await create_timer(0.22).timeout
	if panel.world.actors[controlled].motion._launch != 0:
		push_error("The launch animation advanced during the server's grid wait")
		quit(1)
		return
	if not panel.world.gate.visible or absf(panel.world.gate._leaves[0].rotation.y) < 1.5:
		push_error("Start did not release the stalls")
		quit(1)
		return
	if not dirt and DisplayServer.get_name() != "headless":
		await _capture("gate-open.png")
	Input.action_release("walk_forward")
	if not await _controls(panel):
		push_error("Race control mapping")
		quit(1)
		return
	if not _held(panel, frame):
		push_error("The panel lost pre-held diagonal steering or broke its display budget after ACK")
		quit(1)
		return
	if not _pose_lod(panel.world, frame):
		push_error("Invalid skeletal detail rates or skipped root motion")
		quit(1)
		return
	if not _intermediate(panel, frame):
		push_error("An intermediate stream sample disappeared or triggered an extra HUD update")
		quit(1)
		return
	if not _jitter(panel.world, frame):
		push_error("Jitter interrupted motion or broke the two-tick display budget")
		quit(1)
		return
	frame = RaceSnapshot.new(frame.to_wire())
	# Let the opening banner finish before jumping to a distant sector.
	panel.hud.feedback.advance(3.0)
	frame.tick = (17 if dirt else 110) * Limits.TICK_RATE
	for i in frame.field.size():
		var r := frame.field[i]
		r.metres = (375 if dirt else 2310) - i * 1.52
		r.speed = 20.1
		r.phase = Phase.Value.MIDDLE if dirt else Phase.Value.FINAL
		r.hp = r.maxHp * (0.7 if dirt else 0.18)
		r.spurt = not dirt
		if i == 4:
			if dirt:
				r.active = [200332]
			else:
				r.active = [100671, 200512]
	# Snap to the distant test location without simulating a multi-kilometre camera move.
	panel.world._last_tick = -1
	panel.world._targets.clear()
	panel.world.apply_frame(frame)
	panel.hud.apply_frame(frame)
	var lane := frame.field[4].lane
	if frame.field[4].spurt and panel.hud.mode_name() != I18n.t("race.mode.sprint"):
		push_error("An authoritative sprint did not override the local mouse pedals")
		quit(1)
		return
	if not _preview(panel, frame):
		push_error("Invalid visual steering correction")
		quit(1)
		return
	await _advance_pack(panel, frame)
	if max_speed_error > .05:
		push_error("Steady %d Hz motion pulsed by %.3f m/s at 60 FPS" % [Limits.TICK_RATE, max_speed_error])
		quit(1)
		return
	if (dirt and bend_yaw < .04) or not panel.world.track_axes(Vector2.UP).is_equal_approx(Vector2.RIGHT) \
			or absf(panel.world.course_bearing()) > 0.12:
		push_error("Following the bend caused spurious steering")
		quit(1)
		return
	if panel.world.marks.multimesh.visible_instance_count < grid.size():
		push_error("Moving feet left no marks")
		quit(1)
		return
	if DisplayServer.get_name() != "headless":
		await _capture("bend.png" if dirt else "stadium.png")
	if panel.world.gate.visible or panel.world.arena._boards[0].text != ("0:17.0" if dirt else "1:50.0"):
		push_error("Gate or course clock out of sync")
		quit(1)
		return
	if _attempt and DisplayServer.get_name() != "headless":
		# Use the same bearing for both attempts, independent of track yaw.
		panel.world.set_process(false)
		var weather_view := panel.world.weather_system
		var orientation := panel.world.camera.global_basis
		var bearing := Vector2.RIGHT.rotated(TAU * (STORM_ID.hash() % 997) / 997.)
		panel.world.camera.look_at(panel.world.camera.global_position + Vector3(bearing.x, .31, bearing.y))
		for seconds in [23.9, 24.2, 25.1]:
			weather_view.display_race(seconds * Limits.TICK_RATE)
			weather_view.present(1./60., 1.)
			if seconds == 24.2 and (weather_view.state.storm.flash > .9) != (_attempt == STORM_ID):
				push_error("Storm fixture lost its scheduled discharge")
				_capture_failed = true
			await _capture("sky-%.1f.png" % seconds)
		panel.world.camera.global_basis = orientation
		weather_view.display_race(frame.tick)
		panel.world.set_process(true)
	var turn := RaceSnapshot.new(frame.to_wire())
	turn.tick += 1
	turn.field[4].lane += 0.2
	turn.field[4].metres += 1.3
	panel.world.apply_frame(turn)
	panel.world._process(0.1)
	var heading := panel.world.actors[controlled].basis.z
	var right := panel.world.line.sample(turn.field[4].metres, lane).basis.x
	if heading.dot(right) * panel.world.line.outside < 0.05:
		push_error("Runner did not turn with lane movement")
		quit(1)
		return
	if panel.world.actors.size() != Limits.MAX_RUNNERS or panel.hud.runner.runnerId != controlled:
		quit(1)
		return
	if not dirt and DisplayServer.get_name() != "headless":
		var finish := RaceSnapshot.new(frame.to_wire())
		finish.tick += 58
		for i in finish.field.size():
			finish.field[i].metres = panel.world.line.length - 11.0 - i*0.91
		await _advance_pack(panel, finish)
		await _capture("finish.png")
	if DisplayServer.get_name() != "headless":
		await _capture_straight(panel, dirt)
	var exits: Array[RaceExit] = []
	panel.closed.connect(func(reason: RaceExit) -> void: exits.append(reason))
	panel._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	if panel._captured or not panel._leaving:
		push_error("Lost focus without pausing the manual controls")
		quit(1)
		return
	if exits.size() != 1 or exits[0].kind != RaceExit.Kind.CANCELLED or settings.restored != _screen \
			or settings.shadow_calls != 2 or not is_equal_approx(_screen.mesh_lod_threshold, settings.lod_threshold(_screen.size.y)):
		push_error("Leaving a manual race must cancel once and restore campus graphics")
		quit(1)
		return
	if _capture_failed:
		quit(1)
		return
	panel.queue_free()
	await process_frame
	if is_instance_valid(model):
		push_error("The race retained its local wardrobe model on exit")
		quit(1)
		return
	if DisplayServer.get_name() != "headless":
		await create_timer(.25).timeout
	print("Race world and HUD passed. Peak steady speed error %.3f m/s." % max_speed_error)
	quit(0)


# Measure the full moving field and HUD using the same synthetic snapshots
# as the visual check. Deliver at the server tick rate with a real render clock.
func _time_pack(panel: RacePanel, first: RaceSnapshot, dirt: bool) -> void:
	if "--fixed-fps" in OS.get_cmdline_args():
		printerr("Remove --fixed-fps for race timing.")
		quit(1)
		return
	panel.hud.countdown = ""
	# Compile the stage, HUD and particle pipelines before starting the clock.
	for i in 45:
		await process_frame
		await RenderingServer.frame_post_draw
	print("Race viewport ", panel.race_view.size, " scale ", panel.race_view.scaling_3d_scale)
	var samples: Array[Dictionary] = []
	for i in 3:
		panel.world._last_tick = -1
		panel.world._targets.clear()
		panel.world._turns.clear()
		panel.world.weather_system.reset_history()
		var sample := await _sample_pack(panel, first, dirt)
		if sample.is_empty():
			_capture_failed = true
			break
		samples.append(sample)
	if not _capture_failed:
		await _capture("pack.png")
		var output := FileAccess.open(_output.path_join("timing.json"), FileAccess.WRITE)
		if output:
			output.store_string(JSON.stringify(samples))
			output.close()
		else:
			_capture_failed = true
	panel.queue_free()
	# Let the mixer retire the last contacts before terminating the test.
	await create_timer(.25).timeout
	quit(int(_capture_failed))


func _sample_pack(panel: RacePanel, first: RaceSnapshot, dirt: bool) -> Dictionary:
	var start := Time.get_ticks_usec()
	var tick := -1
	var last := start
	var times: Array[int] = []
	var origin := 0.
	while last - start < 4500000:
		var target := floori((last - start) * 1e-6 * Limits.TICK_RATE)
		while tick < target:
			tick += 1
			var frame := RaceSnapshot.new(first.to_wire())
			frame.tick = (22 if _attempt else 15) * Limits.TICK_RATE + tick
			for i in frame.field.size():
				var runner := frame.field[i]
				runner.speed = 20.1
				runner.metres = (340. if dirt else 2200.) + tick * runner.speed / Limits.TICK_RATE - i * 1.5
				runner.phase = Phase.Value.MIDDLE
			panel.world.apply_frame(frame)
			panel.hud.apply_frame(frame)
		await process_frame
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if last - start >= 1500000:
			if times.is_empty():
				origin = panel.world._seen[panel.world.controlled].x
			times.append(now - last)
		last = now
	var travel: float = panel.world._seen[panel.world.controlled].x - origin
	await process_frame
	if times.size() < 2 or travel < 50. or not panel.hud.visible:
		printerr("Insufficient race motion, ", times.size(), " frames, ", travel, " m, HUD ", panel.hud.visible)
		return {}
	var ordered: Array[int] = times.duplicate()
	ordered.sort()
	var elapsed := 0
	var slow := 0
	var tail := ceili(times.size() * .01)
	for i in ordered.size():
		elapsed += ordered[i]
		if i >= ordered.size() - tail:
			slow += ordered[i]
	var fps := 1e6 * times.size() / elapsed
	var low := 1e6 * tail / slow
	var p95 := ordered[ceili(times.size() * .95) - 1] * .001
	print("Race timing: %.1f fps, %.1f low, %.2f ms p95, %d frames, %.1f m, %d runners" % [
			fps, low, p95, times.size(), travel, first.field.size()])
	return {"frame_us": times, "elapsed_us": elapsed, "distance_m": travel,
			"fps": fps, "low_1pct": low, "p95_ms": p95}


func _failed_start(catalog: CatalogIndex, course_id: int, grid: Array[RaceEntry], controlled: int,
		frame: RaceSnapshot) -> bool:
	var panel := RacePanel.new()
	panel.stream.free()
	panel.stream = FailedStart.new()
	var settings := QualityProbe.new()
	panel.world.settings = settings
	root.add_child(panel)
	panel.setup(catalog.installed(course_id), catalog.courses[course_id], catalog.profiles, grid, controlled,
			Weather.Value.RAINY, catalog.info.skillNames)
	var exits: Array[RaceExit] = []
	var updates: Array[RaceSnapshot] = []
	panel.closed.connect(func(reason: RaceExit) -> void: exits.append(reason))
	panel.updated.connect(func(value: RaceSnapshot) -> void: updates.append(value))
	panel.stream._publish(frame)
	var reason := panel.stream.exit_reason
	panel.free()
	return exits == [reason] and reason.kind == RaceExit.Kind.TRANSPORT_FAILED and updates.is_empty() \
			and settings.restored == root and settings.shadow_calls == 2


func _capture_straight(panel: RacePanel, dirt: bool) -> void:
	# Use the same camera and distance to the finish for both track types.
	var world := panel.world
	panel.hud.hide()
	world.set_process(false)
	world.marks.hide()
	for actor in world.actors.values():
		actor.hide()
	var line := world.line
	var base := line.sample(line.length - 125.0, line.width * 0.5)
	world.get_viewport().scaling_3d_scale = 1.0
	world.camera.fov = 60.0
	world.camera.global_position = base * Vector3(0, 2.3, 1)
	world.camera.look_at(base * Vector3(9 * line.outside, 2.5, -14))
	world.camera.reset_physics_interpolation()
	for i in 12:
		await process_frame
		if _screen != root:
			RenderingServer.force_draw(false)
	await _capture("home-dirt.png" if dirt else "home-turf.png")


func _capture(filename: String) -> void:
	if _screen == root:
		await RenderingServer.frame_post_draw
	else:
		# Let the nested texture and the overlay both see the latest camera.
		for i in 3:
			RenderingServer.force_draw(false)
	var image := _screen.get_texture().get_image()
	var path := _output.path_join(filename)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_output))
	if image == null or image.is_empty() or image.save_png(path) != OK:
		push_error("Could not capture " + path)
		_capture_failed = true


func _advance_pack(panel: RacePanel, target: RaceSnapshot) -> void:
	var world := panel.world
	world.set_process(false)
	world.marks.set_process(false)
	world._last_tick = -1
	world._targets.clear()
	world._turns.clear()
	var first_yaw := 0.0
	# Simulate the 60 Hz display independently of elapsed render time.
	for t in range(12,-1,-1):
		var step := RaceSnapshot.new(target.to_wire())
		step.tick -= t
		for r in step.field:
			r.metres -= t * r.speed / Limits.TICK_RATE
		world.apply_frame(step)
		if t == 12:
			first_yaw = world.camera.yaw
		panel.hud.apply_frame(step)
		for i in roundi(60.0 / Limits.TICK_RATE):
			var before: Vector2 = world._seen[world.controlled]
			world._process(1.0/60)
			# Allow the initial three 60 Hz frames used to prime playback.
			if t < 11 or (t == 11 and i == 3):
				var after: Vector2 = world._seen[world.controlled]
				var error := absf((after.x - before.x) * 60 - panel.hud.runner.speed)
				max_speed_error = maxf(max_speed_error, error)
			world.marks._process(1.0/60)
		await process_frame
	world.marks.set_process(true)
	world.set_process(true)
	bend_yaw = absf(angle_difference(first_yaw, world.camera.yaw))


func _race_cues(world: RacePanel.World, grid: Array[RaceEntry], base: RaceSnapshot) -> bool:
	var owned: Array[RaceEntry] = []
	for entry in grid:
		var copy := RaceEntry.new(entry.to_wire())
		copy.skills = [200432]
		owned.append(copy)
	var idle := RaceSnapshot.new(base.to_wire())
	idle.tick = 9
	for r in idle.field:
		r.active = []
		r.speed = 20.0
		r.metres = 100.0
	var event := RaceSnapshot.new(idle.to_wire())
	event.tick = 10
	for r in event.field:
		r.active = [200432]
		r.metres += 1.0
	var hero := event.field[4]
	hero.blocked = true
	hero.hp = hero.maxHp - .91 * hero.metres - 230.0
	event.field[3].metres = hero.metres + 1.75
	event.field[3].lane = hero.lane
	var eye := Camera3D.new()
	world.add_child(eye)
	var centre := world.actors[world.controlled].position + Vector3.UP
	eye.position = centre + Vector3(0, 10, 15)
	eye.look_at(centre)
	for quality: Settings.Quality in [Settings.Quality.HIGH, Settings.Quality.BALANCED, Settings.Quality.PERFORMANCE]:
		var cues := Camera.RaceCues.new()
		cues.setup(world, owned, world.controlled, quality)
		cues.driving = true
		cues.observe(idle, 1600)
		cues.observe(event, 1600)
		# Mile premium is .84 times .25 initially, 1.30 at high debt, and
		# capped at 1.55 under sustained load. A 1200 m sprint now has a .68 base price.
		if cues.hp_per_second != -1 or not is_equal_approx(cues.efficiency, .5) \
				or not is_equal_approx(cues.push_cost, .92 * 60 * .84 * 1.30) \
				or cues.draft != 1.0 or cues.blocked or not is_equal_approx(Camera.RaceCues.surcharge(3200), .525) \
				or not is_equal_approx(Camera.RaceCues.campus_surcharge(1600, 0), .504) \
				or not is_equal_approx(Camera.RaceCues.campus_surcharge(1600, 230, 10), 1.302) \
				or not is_equal_approx(Camera.RaceCues.campus_surcharge(1200, 230, 10), 1.054):
			return false
		var jam := RaceSnapshot.new(event.to_wire())
		jam.tick += 1
		jam.field[4].speed = 15
		jam.field[4].hp -= 1
		jam.field[4].metres += 1
		cues.observe(jam, 1600)
		if not cues.blocked or cues.draft > 0 or not is_equal_approx(cues.hp_per_second, 15):
			return false
		cues.animate(.01, eye, world.actors)
		var cap: int = [3, 2, 0][quality]
		if cap == 0:
			if cues.rivals:
				return false
			continue
		var batch := cues.rivals.multimesh
		if batch.visible_instance_count != 8 * cap or batch.instance_count != 8 * cap \
				or cues.rivals.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return false
		cues.animate(1, eye, world.actors)
		eye.rotate_y(PI)
		var reset := RaceSnapshot.new(idle.to_wire())
		reset.tick = 12
		cues.observe(reset, 1600)
		if cues.hp_per_second != -1:
			return false
		var unseen := RaceSnapshot.new(event.to_wire())
		unseen.tick = 13
		cues.observe(unseen, 1600)
		cues.animate(.01, eye, world.actors)
		eye.look_at(centre)
		unseen.tick += 1
		cues.observe(unseen, 1600)
		cues.animate(.01, eye, world.actors)
		if batch.visible_instance_count != 0:
			return false
		cues.rivals.free()
	eye.free()
	print("Rivals High/Balanced/Performance 3/2/0 in 1/1/0 batches, offscreen replay 0, drive 50%, wake 4%")
	return true


func _camera_response() -> bool:
	var camera := Camera.new()
	var dt := 1.0 / 60
	var anchor := Vector3(.5, .25, -1.0)
	camera._stabilize(Vector3.ZERO, Basis.IDENTITY, dt, true)
	var eye := camera._stabilize(anchor, Basis.IDENTITY, dt, false)
	var stable := eye.z == anchor.z and eye.x > 0 and eye.x < .1 and eye.y > 0 and eye.y < .05
	for i in 40:
		eye = camera._stabilize(anchor, Basis.IDENTITY, dt, false)
	var cues := Camera.RaceCues.new()
	var slow := camera._aperture(16, 20)
	var cruise := camera._aperture(20, 20)
	var fast := camera._aperture(23, 20)
	var closed := camera._aperture(0, 20)
	cues.pushing = true
	var pushing := camera._aperture(20, 20, cues)
	cues.spurt = true
	var sprint := camera._aperture(20, 20, cues)
	cues.draft = 1.0
	var draft := camera._aperture(20, 20, cues)
	cues.pulse = 1.0
	var burst := camera._aperture(35, 20, cues)
	cues.blocked = true
	var blocked := camera._aperture(35, 20, cues)
	camera.free()
	print("Camera FOV deltas %.1f/%.1f/%.1f/%.1f/%.1f, blocked %.1f degrees" % [
			cruise, pushing, sprint, draft, burst, blocked])
	return stable and eye.distance_to(anchor) < .001 and closed == 0 and slow == 0 and fast == Camera.SPEED_FOV \
			and is_equal_approx(cruise, Camera.SPEED_FOV * smoothstep(16, 23, 20)) and pushing > cruise \
			and sprint > pushing and draft > sprint and burst > draft and burst <= 4.5 and blocked < burst


func _all_starts(catalog: CatalogIndex) -> bool:
	var camera := Camera.new()
	var checked := 0
	var error := 0.0
	var grid_error := 0.0
	var metric_error := 0.0
	var yaw_error := 0.0
	var segments := 0
	for course in catalog.info.courses:
		var path := catalog.installed(course.courseId)
		if not path:
			camera.free()
			return false
		var line := Line.new(path, course.direction)
		# Compare a 15 degree logical stride to a central difference of the
		# rendered map. Its derivative and the HP distance metric can differ.
		for i in range(path.points.size() - 1):
			var point := path.points[i]
			var mid := .5 * (point.metres + path.points[i + 1].metres)
			var at := Vector2(mid, line.width * .75)
			var cut := deg_to_rad(15.0) * (1.0 if i % 2 else -1.0)
			var stride := line.stride(at, cut)
			var metric := 1.0 + absf(point.curvature) * at.y
			var distance := Vector2(stride.x * metric, stride.y).length()
			metric_error = maxf(metric_error, absf(distance - 1))
			var basis := line.sample(mid, at.y).basis
			var left := at - .20 * stride
			var right := at + .20 * stride
			var delta := line.sample(right.x, right.y).origin - line.sample(left.x, left.y).origin
			var angle := atan2(delta.dot(basis.x) * line.outside, delta.dot(-basis.z))
			yaw_error = maxf(yaw_error, absf(angle_difference(cut, angle)))
			segments += 1
		for stall in Limits.MAX_RUNNERS:
			var lane := line.width * .5 + (stall - (Limits.MAX_RUNNERS - 1) * .5) * Camera.Gate.PITCH
			var grid := line.sample(0, lane).basis
			var heading := Camera.track_yaw(grid)
			camera.release(heading)
			# Compare the physical world heading and the actual controller axes.
			var facing := Vector3.FORWARD.rotated(Vector3.UP, camera.yaw)
			grid_error = maxf(grid_error, facing.distance_to(-grid.z))
			grid_error = maxf(grid_error, camera.project_input(Vector2.UP, heading).distance_to(Vector2.RIGHT))
			camera.look(Vector2(.27, 0), false)
			var move := Vector3.FORWARD.rotated(Vector3.UP, camera.yaw)
			for axes: Basis in [grid, line.sample(line.length * .51, lane).basis]:
				var expected := Vector2(-move.dot(axes.z), move.dot(axes.x))
				var input := camera.project_input(Vector2.UP, Camera.track_yaw(axes))
				error = maxf(error, input.distance_to(expected))
			camera.switch_direction(heading)
			camera.look(Vector2(.31, 0), false)
			error = maxf(error, camera.project_input(Vector2.UP, heading).distance_to(Vector2.RIGHT))
			camera.switch_direction(heading)
			checked += 1
	camera.free()
	print("Track/free projections %d starts, grid error %.9f, peak axis error %.7f" % [checked, grid_error, error])
	print("Path Jacobian %d segments, peak yaw %.7f rad, metric error %.9f" % [segments, yaw_error, metric_error])
	return checked == 138 * Limits.MAX_RUNNERS and grid_error < .000001 and error < .00001 \
			and segments > 0 and metric_error < .000001 and yaw_error < .001


func _cue(template: RunnerSnapshot, active: Array[int], hp: float) -> RunnerSnapshot:
	var runner := RunnerSnapshot.new(template.to_wire())
	runner.active = active
	runner.hp = hp
	return runner


func _feedback(template: RunnerSnapshot) -> bool:
	var grid := Feedback.new()
	grid.observe(0, _cue(template, [200332], 100), 2000)
	if grid.visible_count() != 1 or grid.remaining_ticks(200332) != 72:
		return false
	var race := Feedback.new()
	race.observe(75, _cue(template, [200432], 90), 2000)
	if race.visible_count() != 0 or race.last_recovery != 0:
		return false
	race.observe(76, _cue(template, [200432, 200332, 200332], 89), 2000)
	race.observe(79, _cue(template, [200432, 200332], 88), 2000)
	if race.visible_count() != 1 or race.remaining_ticks(200332) != 69:
		return false
	race.observe(80, _cue(template, [200432, 200332], 96), 2000)
	if race.visible_count() != 2 or race.last_recovery != 8:
		return false
	race.observe(81, _cue(template, [], 95), 2000)
	race.advance(3)
	if race.visible_count() != 0:
		return false
	race.set_owned([200332])
	race.observe(82, _cue(template, [200881], 93), 2000)
	race.observe(82, _cue(template, [200332], 102), 2000)
	return race.visible_count() == 1 and race.notices[0].incoming and race.last_recovery == 0


func _launch(panel: RacePanel, frame: RaceSnapshot, dirt: bool) -> bool:
	var world := panel.world
	var camera := world.camera
	world.countdown(3, RacePanel.COUNT_SECONDS)
	if world.gate.to_local(camera.global_position).z >= 0:
		return false
	world.countdown(2, RacePanel.COUNT_SECONDS)
	world._follow(RacePanel.COUNT_SECONDS * .5, false)
	if world.gate.to_local(camera.global_position).y < 3.8:
		return false
	world._follow(RacePanel.COUNT_SECONDS * .5, false)
	var rear := camera.position
	Input.action_press("walk_forward")
	panel.hud.countdown = "1"
	world.countdown(1, RacePanel.COUNT_SECONDS)
	panel._process(.01)
	var ready := camera.phase == Camera.Phase.FOLLOW_READY and panel.hud._forward \
			and world.gate.to_local(camera.global_position).z > 0 and camera.position.distance_to(rear) < .001
	if DisplayServer.get_name() != "headless":
		await process_frame
		await _capture("ready-dirt.png" if dirt else "ready.png")
	world.wait_for_grid(false)
	ready = ready and camera.phase == Camera.Phase.WAITING_FOR_GRID and panel._last == Vector3.ZERO
	var launch := RaceSnapshot.new(frame.to_wire())
	launch.field[4].active = [200432]
	panel.stream._publish(launch)
	if panel.hud.feedback.visible_count() != 1 or not world.actors[world.controlled].has_node("SkillFX"):
		push_error("The GO overlay suppressed the start skill")
		return false
	var error := absf(angle_difference(camera.yaw, world._track_yaw()))
	print("Launch yaw error %.6f rad, rear shot shift %.6f m" % [error, camera.position.distance_to(rear)])
	return ready and camera.phase == Camera.Phase.RACING and camera.position.distance_to(rear) < .001 \
			and not camera.track_relative and error < .000001 and panel._last == Vector3.RIGHT \
			and world.gate.visible and world.gate.released


# Press through a stationary grid and supply a full ACK every step. A race
# does not require a fresh key edge (or heartbeat) for each steering tick.
func _held(panel: RacePanel, frame: RaceSnapshot) -> bool:
	var world := panel.world
	var id := world.controlled
	var lane := frame.field[4].lane
	var direction := world.line.outside
	Input.action_press("walk_forward")
	Input.action_press("walk_right")
	panel._poll_controls(true)
	if not world._preview.active() or not world._preview.offset.is_zero_approx():
		return false
	var max_shift := 0.0
	var moving := 0
	for tick in range(1, 21):
		var next := RaceSnapshot.new(frame.to_wire())
		next.tick = tick
		next.accepted = panel.stream._sequence - 1
		var hero := next.field[4]
		hero.speed = 2.7
		hero.metres = .18 * (mini(tick, 8) + maxi(0, tick - 8) / sqrt(2.0))
		if tick > 8:
			lane += direction * .18 / sqrt(2.0)
		hero.lane = lane
		panel.stream._publish(next)
		if not world._preview._pending.is_empty() or not world._preview.active():
			return false
		for i in 4:
			var before := world._seen[id].y
			world._process(1.0 / 60.0)
			var shown := world._seen[id].y
			var lead := world._preview.offset.y * direction
			if tick < 8 and absf(lead) > .00001:
				return false
			if tick > 8:
				if (shown - before) * direction > .00001:
					moving += 1
				if world._heading[id] <= 0 or absf(lead) > .35001:
					return false
				max_shift = maxf(max_shift, lead)
	Input.action_release("walk_right")
	Input.action_release("walk_forward")
	panel._poll_controls()
	# On a 45-degree cut only cos(45) of the stride advances up the slope.
	var slope := (world.line.sample(3.6, lane).origin.y - world.line.sample(0, lane).origin.y) / (3.6 * sqrt(2.0))
	var grade := world.actors[id].gait._state.grade
	print("Held steering %d/48 moving frames through 12 ACKs, lead %.4f m, gait %.4f on %.4f" % [
			moving, max_shift, grade, slope])
	return moving == 48 and world._preview.held_intent.is_zero_approx() and world.actors[id].motion._launch > .6 \
			and absf(grade - slope) < .003


# Keep the player and a nearby rival at display rate. The distant and
# behind-camera rivals retain smooth transforms between skeleton solves.
func _pose_lod(world: RacePanel.World, frame: RaceSnapshot) -> bool:
	var start := RaceSnapshot.new(frame.to_wire())
	start.tick = 71
	for i in frame.field.size():
		start.field[i].metres = 100 + [40, 24, 9, 3, 0, -4, -11, -16, -25][i]
		start.field[i].speed = 20.0
	_reset(world, start)
	var samples: Array[int] = []
	for runner in start.field:
		samples.append(world.actors[runner.runnerId].pose_samples)
	for i in 60:
		if i % 4 == 0:
			var next := RaceSnapshot.new(start.to_wire())
			next.tick += 1 + floori(i / 4.0)
			for runner in next.field:
				runner.metres += (next.tick - start.tick) * 20.0 / Limits.TICK_RATE
			world.apply_frame(next)
		world._process(1.0 / 60.0)
	for i in start.field.size():
		var runner := start.field[i]
		samples[i] = world.actors[runner.runnerId].pose_samples - samples[i]
		if absf((world._seen[runner.runnerId].x - runner.metres) - 19.0) > .01:
			return false
	print("Skeleton samples in 60 frames ", samples)
	return samples[4] == 60 and samples[3] == 60 and samples[0] == 20 and samples[8] == 15


# Deliver two snapshots together with an intermediate lateral peak. Only
# the latest can drive the HUD, but the playback path must visit both.
func _intermediate(panel: RacePanel, base: RaceSnapshot) -> bool:
	var start := RaceSnapshot.new(base.to_wire())
	start.tick = 70
	for i in start.field.size():
		start.field[i].metres = 100 - 2 * i
		start.field[i].speed = 20.0
	_reset(panel.world, start)
	var mid := RaceSnapshot.new(start.to_wire())
	var last := RaceSnapshot.new(start.to_wire())
	mid.tick += 1
	last.tick += 2
	for i in start.field.size():
		mid.field[i].metres += 1.3
		last.field[i].metres += 2.6
	var npc := mid.field[1]
	npc.lane += .15
	var previous := panel.hud.frame
	panel.stream.intermediate.emit(mid)
	if panel.hud.frame != previous or panel.world._last_tick != start.tick:
		return false
	panel.stream._publish(last)
	for i in 7:
		panel.world._process(1.0 / 60.0)
	var peak := panel.world._seen[npc.runnerId]
	return panel.hud.frame == last and peak.is_equal_approx(Vector2(npc.metres, npc.lane))


# At 60 Hz a 50 ms delay is exactly three display frames. Alternate it with
# zero extra delay, including the first starvation interval in the tally.
func _jitter(world: RacePanel.World, frame: RaceSnapshot) -> bool:
	var template := RaceSnapshot.new(frame.to_wire())
	template.tick = 100
	for i in template.field.size():
		template.field[i].metres = 40.0 - i
		template.field[i].speed = 20.0
	template.field[4].spurt = true
	world._last_tick = -1
	world._targets.clear()
	world.apply_frame(template)
	var stalls := 0
	var samples := 480
	var speed_error := 0.0
	var peak_delay := 0.0
	var tick := 1
	var npc := template.field[2].runnerId
	for i in samples:
		if i == 4 * (tick - 1) + (3 if tick % 2 == 0 else 0):
			var step := RaceSnapshot.new(template.to_wire())
			step.tick += tick
			for runner in step.field:
				runner.metres += tick * runner.speed / Limits.TICK_RATE
			world.apply_frame(step)
			tick += 1
		var player_before := world._seen[world.controlled].x
		var npc_before := world._seen[npc].x
		world._process(1.0 / 60.0)
		var player_speed := (world._seen[world.controlled].x - player_before) * 60
		var npc_speed := (world._seen[npc].x - npc_before) * 60
		if player_speed == 0 or npc_speed == 0:
			if i >= 3:
				push_error("Playback starved after priming on frame %d" % i)
				return false
			stalls += 1
		else:
			speed_error = maxf(speed_error, maxf(absf(player_speed - 20), absf(npc_speed - 20)))
		var delay := world._last_tick - world._playback._cursor
		if delay < 0 or delay > 2:
			return false
		peak_delay = maxf(peak_delay, delay)
	print("0/50 ms jitter %d/%d stalled (%.3f%%), moving error %.4f m/s, peak buffer %.2f ticks" % [
			stalls, samples, stalls * 100.0 / samples, speed_error, peak_delay])
	return tick == 121 and stalls < .01 * samples and speed_error < .05 \
			and world.actors[world.controlled].motion.acting.drive > .7


func _reset(world: RacePanel.World, frame: RaceSnapshot) -> void:
	world._last_tick = -1
	world._targets.clear()
	world.apply_frame(frame)


func _pedal(panel: RacePanel, down: bool, button := MOUSE_BUTTON_RIGHT, chord := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	var left := down if button == MOUSE_BUTTON_LEFT else chord
	var right := down if button == MOUSE_BUTTON_RIGHT else chord
	event.button_mask = (MOUSE_BUTTON_MASK_LEFT if left else 0) | (MOUSE_BUTTON_MASK_RIGHT if right else 0)
	panel._input(event)


func _short_taps(panel: RacePanel) -> bool:
	var stream := panel.stream as RecordedInput
	stream.controls.clear()
	for first: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		var opposite := MOUSE_BUTTON_LEFT if first == MOUSE_BUTTON_RIGHT else MOUSE_BUTTON_RIGHT
		_pedal(panel, true, first)
		_pedal(panel, true, opposite, true)
		_pedal(panel, false, first, true)
		_pedal(panel, false, opposite)
	if not stream.controls.is_empty():
		return false
	_pedal(panel, true, MOUSE_BUTTON_LEFT)
	_pedal(panel, false, MOUSE_BUTTON_LEFT)
	_pedal(panel, true)
	_pedal(panel, false)
	if stream.controls.size() != 4:
		return false
	var ease := stream.controls[0]
	var pace := stream.controls[1]
	var push := stream.controls[2]
	return is_equal_approx(ease.length(), .8) and ease.z == 0 and pace.is_equal_approx(ease / .8) \
			and push.is_equal_approx(pace + Vector3.BACK) and stream.controls[3] == pace


# Compare two display rates against the same stationary network stream. Only
# a local motion delta may be shown, even if the estimated velocity is 20 m/s.
func _preview(panel: RacePanel, frame: RaceSnapshot) -> bool:
	var world := panel.world
	var id := world.controlled
	var straight := RaceSnapshot.new(frame.to_wire())
	for i in straight.field.size():
		var runner := straight.field[i]
		runner.metres = 100 if i == 4 else 70
		runner.speed = 20
		runner.spurt = false
	var original := straight.to_wire()
	var anchor := Vector2(100, straight.field[4].lane)
	Input.action_press("walk_forward")
	_key(panel, KEY_C, true)
	if world.camera.track_relative:
		return false
	var endpoint := Vector2.ZERO
	for fps: int in [60, 120]:
		_reset(world, straight)
		var dt := 1.0 / fps
		# Exhaust the send budget. Motion must still react to raw mouse
		# and button events on this frame, before a socket write or ACK.
		panel._credit = 0
		panel._credit_time = Time.get_ticks_usec()
		var sequence := panel.stream._sequence
		var lens := world.camera.fov
		var look := InputEventMouseMotion.new()
		look.screen_relative = Vector2(deg_to_rad(15) / world.settings.radians_per_pixel(), 0)
		panel._input(look)
		# The mouse pixel sum is applied once on this frame before projection.
		panel._flush_look()
		panel._poll_controls(false, 1)
		# Skill pulse strength decays after the camera follows this frame.
		var boost := world.camera._boost(world.cues)
		world._process(dt)
		var shift := world._seen[id] - anchor
		var pace := world.actors[id].motion.speed
		var aperture := clampf(world.camera._aperture(pace, world.cues.normal) + boost, 0, Camera.MAX_APERTURE)
		var fov := lerpf(lens, Camera.BASE_FOV + aperture, 1.0 - exp(-5.4 * dt))
		if absf(fov - world.camera.fov) > .00001 or panel.stream._sequence != sequence \
				or shift.y * world.line.outside <= 0 \
				or world._heading[id] <= 0 or pace <= 20:
			push_error("Response fov %.6f expected %.6f seq %d shift %s heading %.5f pace %.4f" % [
					world.camera.fov, fov, panel.stream._sequence - sequence, shift, world._heading[id], pace])
			return false
		panel._credit = 12
		for i in range(1, roundi(float(fps) / Limits.TICK_RATE)):
			world._process(dt)
			var change := world._seen[id] - anchor
			if absf(change.x) > .15001 or absf(change.y) > .35001:
				return false
		var offset := world._seen[id] - anchor
		if offset.length() < .05 or (fps == 120 and endpoint.distance_to(offset) > .002):
			push_error("Predicted step %s, comparison %s" % [offset, endpoint])
			return false
		endpoint = offset
		print("%d Hz first frame %s, %.4f m/s, bounded delta %s" % [fps, shift, pace, offset])
		# Late packets must smoothly retire an otherwise safe preview,
		# without snapping the offset and bearing back on a single frame.
		var last := offset
		var face := world._heading[id]
		var jump := 0.0
		var yaw_jump := 0.0
		for i in fps / 2:
			world._process(dt)
			var drift := world._preview.offset
			jump = maxf(jump, drift.distance_to(last))
			yaw_jump = maxf(yaw_jump, absf(angle_difference(face, world._heading[id])))
			face = world._heading[id]
			last = drift
		print("%d Hz expiry peak %.6f m, heading %.6f rad" % [fps, jump, yaw_jump])
		if last.length() > .005 or jump > .09 or yaw_jump > .15:
			return false
		panel._poll_controls(false, 0)
	if not _two_steps(panel, straight):
		return false
	if straight.to_wire() != original or not _safe_preview(panel, straight):
		return false
	if not _closing_gap(world, straight) or not _free_bend(panel, straight):
		return false
	Input.action_release("walk_forward")
	_key(panel, KEY_C, true)
	_reset(world, frame)
	return world.camera.track_relative


func _two_steps(panel: RacePanel, base: RaceSnapshot) -> bool:
	var world := panel.world
	var preview := world._preview
	var dt := 1.0 / Limits.TICK_RATE
	_reset(world, base)
	panel._credit = 12
	if not _short_taps(panel) or preview._pending.size() != 1 or preview.held_intent.z > 0:
		push_error("Both buttons should cancel, single short taps should preserve the press and release")
		return false
	var next := RaceSnapshot.new(base.to_wire())
	next.tick += 1
	next.field[4].metres += 20.0 * dt
	world.apply_frame(next)
	world.camera.look(Vector2(PI * .25, 0), false)
	panel._poll_controls(true, 1)
	panel._poll_controls(true, 1)
	world._process(dt)
	var lateral := absf(preview.offset.y)
	if not is_equal_approx(lateral, .35) or preview._pending.size() != 2:
		push_error("Lateral response %.6f, commands %d" % [lateral, preview._pending.size()])
		return false
	Input.action_release("walk_forward")
	panel._poll_controls(true)
	world._process(dt)
	var brake := preview.offset.x
	Input.action_press("walk_forward")
	if not is_equal_approx(brake, -.15):
		push_error("Brake offset %.6f" % brake)
		return false
	var released := RaceSnapshot.new(base.to_wire())
	released.tick += 2
	released.accepted = panel.stream._sequence - 1
	released.field[4].speed = 24.0
	_reset(world, released)
	panel._poll_controls(true, 0)
	world._process(1.0 / 120)
	var speed := world.actors[world.controlled].motion.speed
	print("2-tick caps lateral %.3f m, brake %.3f m, 120 Hz release 24 to %.4f m/s" % [lateral, brake, speed])
	return speed < 24 and speed > 23.5


func _safe_preview(panel: RacePanel, base: RaceSnapshot) -> bool:
	var world := panel.world
	var id := world.controlled
	for scenario in ["latest", "display", "rail", "tape", "replay"]:
		var start := RaceSnapshot.new(base.to_wire())
		var hero := start.field[4]
		if scenario == "rail":
			hero.lane = world.line.width - .43
		if scenario == "tape":
			hero.metres = world.line.length - .01
		if scenario == "display":
			start.field[5].metres = hero.metres
			start.field[5].lane = hero.lane + .69
		world.manual = scenario != "replay"
		_reset(world, start)
		var next := RaceSnapshot.new(start.to_wire())
		next.tick += 1
		if scenario == "latest":
			next.field[5].metres = hero.metres
			next.field[5].lane = hero.lane + .69
		elif scenario == "display":
			next.field[5].metres = hero.metres - 4
		world.apply_frame(next)
		world.camera.look(Vector2(.28 * world.line.outside, 0), false)
		panel._poll_controls(true, 1)
		world._process(1.0 / 120.0)
		if not world._seen[id].is_equal_approx(Vector2(hero.metres, hero.lane)):
			push_error("Unsafe display lead in " + scenario)
			return false
	world.manual = true
	return true


# A rival approaches the forecast path by 7 cm per tick. The existing
# lead must taper before contact without snapping the body back to zero.
func _closing_gap(world: RacePanel.World, base: RaceSnapshot) -> bool:
	var start := RaceSnapshot.new(base.to_wire())
	var hero := start.field[4]
	start.field[5].metres = hero.metres
	start.field[5].lane = hero.lane + 1.4
	_reset(world, start)
	world.local_intent(Vector3(cos(.28), sin(.28), 0))
	var peak := 0.0
	var jump := 0.0
	var turn := 0.0
	for tick in 11:
		var next := RaceSnapshot.new(start.to_wire())
		next.tick += tick + 1
		next.field[5].lane -= .07 * tick
		for runner in next.field:
			runner.metres += (tick + 1) * 20.0 / Limits.TICK_RATE
		world.apply_frame(next)
		for i in 4:
			var previous := world._preview.offset.y
			var heading := world._heading[hero.runnerId]
			world._process(1.0 / 60.0)
			var shift := world._preview.offset.y
			if shift > maxf(0, next.field[5].lane - hero.lane - .75) + .00001:
				return false
			peak = maxf(peak, shift)
			if tick > 0:
				jump = maxf(jump, absf(shift - previous))
				turn = maxf(turn, absf(angle_difference(heading, world._heading[hero.runnerId])))
	print("Closing gap peak %.5f m, correction %.5f m, heading step %.5f rad" % [peak, jump, turn])
	return peak > .08 and jump < .06 and turn < .10 and world._preview.offset.is_zero_approx()


# A stationary mouse preserves the free world heading through a bend. The
# relative controls keep rotating as the packet's predicted tangent changes.
func _free_bend(panel: RacePanel, base: RaceSnapshot) -> bool:
	var world := panel.world
	var start := RaceSnapshot.new(base.to_wire())
	start.field[4].metres = 400
	_reset(world, start)
	var yaw := world.camera.yaw
	panel._credit = 12
	panel._poll_controls(true)
	var initial := panel._last
	for step in range(1, 11):
		var frame := RaceSnapshot.new(start.to_wire())
		frame.tick += step
		frame.field[4].metres += step * 1.3
		world.apply_frame(frame)
		panel._process(1.0 / Limits.TICK_RATE)
		world._process(1.0 / Limits.TICK_RATE)
	var drift := absf(angle_difference(yaw, world.camera.yaw))
	var turn := absf(panel._last.y - initial.y)
	print("Free bend, world heading drift %.9f rad, relative steering change %.5f" % [drift, turn])
	return drift < .000001 and turn > .05


func _key(panel: RacePanel, code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	panel._input(event)


func _controls(panel: RacePanel) -> bool:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_RIGHT
	button.pressed = true
	button.button_mask = MOUSE_BUTTON_MASK_RIGHT
	Input.parse_input_event(button)
	await process_frame
	var still := panel._controls()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	var distance := panel.world.camera.distance
	panel._input(wheel)
	if panel.world.camera.distance != distance \
			or not is_equal_approx(panel.world.camera._target_distance, distance - .35 * .75):
		return false
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	panel._input(wheel)
	Input.action_press("walk_forward")
	var sprint := panel._controls()
	button = button.duplicate()
	button.pressed = false
	button.button_mask = 0
	Input.parse_input_event(button)
	await process_frame
	var run := panel._controls()
	var look := InputEventMouseMotion.new()
	look.screen_relative = Vector2(100, 40)
	var camera := panel.world.camera
	var yaw := camera.yaw
	var pitch := camera.pitch
	# Default Free remains live while the stalls are visible, without clamping
	# the second motion to the observation-only Track assist range.
	if not panel.world.gate.visible or camera.track_relative:
		return false
	for i in 2:
		panel._input(look)
		panel._flush_look()
		var turn := .15 * (i + 1)
		if not is_equal_approx(angle_difference(yaw, camera.yaw), -turn) \
				or not panel._controls().is_equal_approx(Vector3(cos(turn), sin(turn), 0)):
			return false
	panel.world._follow(1.2, false)
	if absf(angle_difference(yaw, camera.yaw) + .3) > .000001 or not is_equal_approx(camera.pitch - pitch, .12):
		return false
	_key(panel, KEY_C, true)
	if not camera.track_relative or panel._last != Vector3.RIGHT:
		return false
	var drift := 0.0
	for i in range(-24, 25):
		look.screen_relative = Vector2(23 * i, .0)
		panel._input(look)
		panel._flush_look()
		drift = maxf(drift, absf(panel._controls().y))
	panel.world._follow(1.2, false)
	print("Track-assist mouse drift %.9f, retained pitch delta %.4f rad" % [drift, camera.pitch - pitch])
	if drift >= .000001 or panel._controls() != run or not is_equal_approx(camera.pitch - pitch, .12):
		return false
	look.screen_relative = Vector2((PI / 2) / panel.world.settings.radians_per_pixel(), -12)
	_key(panel, KEY_ALT, true)
	panel._input(look)
	panel._flush_look()
	if panel._controls() != run or not is_equal_approx(panel.world.course_bearing(), -PI/2):
		return false
	_key(panel, KEY_ALT, false)
	panel.world._follow(1.2, false)
	if absf(panel.world.course_bearing()) > .001:
		return false
	_key(panel, KEY_C, true)
	if camera.track_relative:
		return false
	panel._input(look)
	panel._flush_look()
	var right := panel._controls()
	var bearing := panel.world.course_bearing()
	_key(panel, KEY_ALT, true)
	panel._input(look)
	panel._flush_look()
	if not panel._controls().is_equal_approx(right):
		return false
	_key(panel, KEY_ALT, false)
	Input.action_release("walk_forward")
	Input.action_press("walk_left")
	var left := panel._controls()
	Input.action_release("walk_left")
	_key(panel, KEY_C, true)
	camera.pitch = pitch
	panel.world._follow(1.2, false)
	Input.action_press("walk_back")
	var reverse := panel._controls()
	Input.action_release("walk_back")
	Input.action_press("walk_forward")
	_key(panel, KEY_SHIFT, true)
	if panel._controls() != Vector3.RIGHT:
		return false
	_key(panel, KEY_SHIFT, false)
	for left_down in [true, false]:
		for right_down in [true, false]:
			var pedal := RacePanel._pedal(left_down, right_down)
			var axes := panel._controls(pedal)
			if left_down == right_down and axes != Vector3.RIGHT:
				return false
			if left_down and not right_down and not axes.is_equal_approx(Vector3(.8, 0, 0)):
				return false
			if right_down and not left_down and not axes.is_equal_approx(Vector3(1, 0, 1)):
				return false
	Input.action_release("walk_forward")
	print("LMB ease 0.80, RMB push 1.00, both neutral, Shift inert")
	return camera.track_relative and is_equal_approx(bearing,-PI/2) and still == Vector3.ZERO \
			and sprint.is_equal_approx(Vector3(1,0,1)) and run.is_equal_approx(Vector3(1,0,0)) \
			and right.is_equal_approx(Vector3(0,1,0)) and left.is_equal_approx(Vector3(1,0,0)) \
			and reverse.is_equal_approx(Vector3(-1,0,0)) and panel._controls() == Vector3.ZERO
