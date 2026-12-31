## Exercise actual gate, world interpolation and actor nodes without a live race.
extends SceneTree

const World := preload("res://game/main/racing/race_world.gd")
const RacePanel := preload("res://game/main/racing/race_panel.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const I18n := preload("res://game/main/i18n/i18n.gd")
const Line := preload("res://game/main/racing/course/course_line.gd")
const PathData := preload("res://game/main/apis/catalog/models/CoursePath.gd")
const CourseSummary := preload("res://game/main/apis/catalog/models/CourseSummary.gd")
const RaceEntry := preload("res://game/main/apis/race/models/RaceEntry.gd")
const StartingProfile := preload("res://game/main/apis/catalog/models/StartingProfile.gd")
const Weather := preload("res://game/main/apis/race/models/Weather.gd")
const WeatherState := preload("res://game/main/rendering/weather/weather_state.gd")
const RacePhase := preload("res://game/main/apis/race/models/RacePhase.gd")
const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const RunnerSnapshot := preload("res://game/main/apis/race/models/RunnerSnapshot.gd")
const RaceConstants := preload("res://game/main/apis/race/RaceConstants.gd")
const Acting := preload("res://game/main/racing/runners/race_acting.gd")
const Pose := preload("res://game/main/animation/pose.gd")
var checks := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(detail)


func _run() -> void:
	_rivals()
	var reference := _manual_trace(Weather.Value.SUNNY, false)
	for event in [Weather.Value.CLOUDY, Weather.Value.RAINY, Weather.Value.SNOWY, Weather.Value.SUNNY]:
		_check(_manual_trace(event, true) == reference,
				"Same inputs and packets give identical motion in %s" % Weather.Value.find_key(event))
	for fps in [30, 60, 120]:
		for event in [Weather.Value.SUNNY, Weather.Value.RAINY, Weather.Value.SNOWY]:
			_play(fps, fps != 60, event)
	print("Race motion ", checks - failed, "/", checks, " passed")
	quit(1 if failed else 0)


static func _profile(id: int, slug: String, title: String) -> StartingProfile:
	const STATS := {"speed": 100, "power": 100, "stamina": 100, "guts": 100, "wit": 100}
	const GRADES := {"turf": "A", "dirt": "A", "sprint": "A", "mile": "A", "medium": "A", "long": "A",
			"frontRunner": "A", "paceChaser": "A", "lateSurger": "A", "endCloser": "A"}
	return StartingProfile.new({"characterId": id, "profileId": id, "slug": slug, "name": title,
			"stats": STATS, "growth": STATS, "aptitudes": GRADES, "offers": [], "uniqueVersions": [], "authored": false})


static func _entry(id: int, profile: StartingProfile) -> RaceEntry:
	return RaceEntry.new({"runnerId": id, "profileId": profile.profileId, "style": "FrontRunner",
			"stats": profile.stats.to_wire(), "aptitudes": profile.aptitudes.to_wire(), "skills": []})


static func _runner(id: int, lane: float, metres: float, rank: int, speed := 22.0, finish: Variant = null) -> RunnerSnapshot:
	var phase := RacePhase.Value.FINAL if metres >= 700 else RacePhase.Value.MIDDLE if metres >= 200 else RacePhase.Value.EARLY
	return RunnerSnapshot.new({"runnerId": id, "lane": lane, "metres": metres, "speed": speed, "rank": rank,
			"phase": RacePhase.label(phase), "hp": 100, "maxHp": 100, "spurt": false, "blocked": false,
			"active": [], "finishTime": finish})


static func _frame(tick: int, metres: float, speed: float, finished := false) -> RaceSnapshot:
	var first := _runner(7, 6.44, metres, 2 if finished else 1, speed, 36.825 if finished else null)
	var second := _runner(2, 7.56, metres, 1 if finished else 2, speed, 36.815 if finished else null)
	var field := [second.to_wire(), first.to_wire()] if finished else [first.to_wire(), second.to_wire()]
	return RaceSnapshot.new({"attemptId": "motion", "tick": tick, "accepted": 0, "field": field, "finished": finished})


func _make_world(event: Weather.Value, condition: String, campus_model: Node3D = null, panel: RacePanel = null) -> World:
	var course := CourseSummary.new({"venue": "Training", "courseId": 10606, "surface": "Turf",
			"direction": "Left", "distance": "Sprint", "length": 800, "pathVersion": "local"})
	var points := []
	for m in range(0, course.length + 1, 5):
		points.append({"metres": m, "x": 0, "y": 0, "z": -m, "yaw": 0, "curvature": 0.0, "surface": course.surface})
	var path := PathData.new({"courseId": course.courseId, "width": 14.0, "period": 0,
			"version": course.pathVersion, "points": points})
	var world := panel.world if panel else World.new()
	root.add_child(panel if panel else world)
	world.set_process(false)
	var profiles: Dictionary[int, StartingProfile] = {
		1: _profile(1, "special-week", "Left"), 2: _profile(2, "grass-wonder", "Right")}
	var grid: Array[RaceEntry] = [_entry(7, profiles[1]), _entry(2, profiles[2])]
	if panel:
		panel.setup(path, course, profiles, grid, 7, event, {}, false, campus_model, condition)
	else:
		world.build(Line.new(path, course.direction), course, grid, profiles, 7, event, campus_model, condition)
	return world


func _manual_trace(event: Weather.Value, enable_weather: bool) -> Array:
	var panel := RacePanel.new()
	# Deliberately conflict with the event to catch accidental campus overrides.
	var campus_mode := WeatherState.Mode.RAIN if event == Weather.Value.SNOWY else WeatherState.Mode.SNOW
	panel.world.settings.campus_weather = campus_mode
	var world := _make_world(event, "Firm", null, panel)
	if not enable_weather and DisplayServer.get_name() == "headless":
		# Exercise the real resize signal synchronously, without drawing a frame
		# or loading a second set of venue assets during the profile checks.
		var original := root.size
		var active := Settings.memory_tier
		for tier: int in Settings.MemoryTier.values():
			Settings.memory_tier = tier
			for pixels: Vector2i in [Vector2i(1920, 1080), Vector2i(3840, 2160), Vector2i(1280, 720)]:
				root.size = pixels
				var scale := 960.0 / pixels.x if tier == Settings.MemoryTier.EXPERIMENTAL else 1.0
				_check(panel.race_view.size == pixels and is_equal_approx(panel.race_view.scaling_3d_scale, scale),
						"Race viewport and internal scale at %s on tier %d" % [pixels, tier])
		Settings.memory_tier = active
		root.size = original
	var expected := WeatherState.new()
	expected.start_race(event, "Firm")
	for season in RaceConstants.SEASONS:
		panel.hud.set_conditions(event, season, "Firm")
		var label := panel.hud.race_subtitle()
		_check(label.contains(I18n.term("season", season)) and label.contains(I18n.term("weather", event))
				and label.contains(I18n.term("condition", "Firm"))
				and _weather_values(world.weather_system.state) == _weather_values(expected),
				"Season appears in the HUD without overriding the saved race weather")
	if not enable_weather:
		world.weather_system.free()
		world.weather_system = null
	world.apply_frame(_frame(100, 300., 18.))
	var trace := []
	var steered := false
	var intact := true
	for step in 18:
		var stick := Vector3(.93, .28 if step < 8 else -.28, .8 if step < 6 else .0)
		world.local_intent(stick if step < 15 else Vector3.ZERO)
		world.mark_sent(step + 1)
		var packet := _frame(101 + step, 300. + (step + 1) * 18. / RaceConstants.TICK_RATE, 18.)
		packet.accepted = maxi(0, step - 1)
		var original := packet.to_wire().duplicate(true)
		world.apply_frame(packet)
		for i in range(60 / RaceConstants.TICK_RATE):
			world._process(1. / 60.)
			var actor := world.actors[7]
			steered = steered or absf(world._preview.offset.y) > .001
			trace.append([actor.transform, actor.motion.speed, actor.gait.phase, world.actors[2].transform,
					world._seen[7], world._preview.offset, world.camera.transform])
		intact = intact and packet.to_wire() == original
	_check(steered and intact, "Manual prediction steers without modifying a packet")
	var settings := world.settings
	panel.free()
	_check(settings.campus_weather == campus_mode, "Closing the race preserves campus weather")
	return trace


static func _weather_values(state: WeatherState) -> Array:
	return [Vector4(state.wetness, state.pools, state.cover, state.shade_cover),
			Vector4(state.rain, state.snow, state.cloud, state.mud), state.wind]


func _play(fps: int, resume: bool, event: Weather.Value) -> void:
	var campus_model: Node3D
	if not resume:
		campus_model = Node3D.new()
		root.add_child(campus_model)
	var condition := "Heavy" if event == Weather.Value.RAINY else "Firm"
	var world := _make_world(event, condition, campus_model)
	var weather := world.weather_system
	var expected := WeatherState.new()
	expected.start_race(event, condition)
	_check(_weather_values(weather.state) == _weather_values(expected) and world.marks.multimesh.visible_instance_count == 0,
			"Fresh event starts at tick zero with no ground traces")
	var daylight := load("res://game/main/rendering/summer_daylight.tres") as Environment
	_check(world.weather_environment.sky.sky_material != daylight.sky.sky_material,
			"Race sky is isolated from the shared daylight resource")
	_check((weather.rain > 0.) == (event == Weather.Value.RAINY) and
			(weather.snow > 0.) == (event == Weather.Value.SNOWY), "Use the saved weather")
	_check((weather.mud > .9) == (condition == "Heavy"), "Use the saved ground condition")
	var hero := world.actors[7]
	if campus_model:
		_check(campus_model.get_parent() == root and hero.gait != null, "Leave campus nodes in place and use the default rig")
		campus_model.free()
	var dt := 1.0 / fps
	_check(world.gate.visible and hero.motion.waiting and hero.gait.pose.motion == Pose.Motion.SET
			and hero.gait.pose.shift.y < -.11, "Set posture in countdown")
	var left := .0
	var right := .0
	for i in fps:
		world._process(dt)
		left = maxf(left, absf(hero.motion.acting.shift))
		right = maxf(right, absf(hero.motion.acting.shift - world.actors[2].motion.acting.shift))
	_check(left > .95 and right > .28, "individual set timing")
	_check(hero.motion.acting.phase != world.actors[2].motion.acting.phase, "independent clocks")
	var tick := 60 if resume else 1
	var metres := 790.0 if resume else 0.0
	world.apply_frame(_frame(tick, metres, 22.0 if resume else 0.0))
	world._process(dt)
	expected.sample_race(float(tick) / RaceConstants.TICK_RATE)
	_check(_weather_values(weather.state) == _weather_values(expected), "Resume at the displayed tick")
	_check(not hero.motion.waiting and (world.gate.released or resume), "Release signal")
	_check((hero.gait.pose.motion == Pose.Motion.GROUND) == resume, "Do not replay a launch on reconnect")
	var track := world.arena.get_node("Track") as MeshInstance3D
	var material := track.get_active_material(0) as ShaderMaterial
	var interpolated := false
	var in_sync := true
	for step in 42:
		tick += 1
		var pace := 22.0 if resume else minf(22, step * 8.5 / RaceConstants.TICK_RATE)
		metres = 799.12 if step == 41 else minf(798, metres + pace / RaceConstants.TICK_RATE)
		world.apply_frame(_frame(tick, metres, pace))
		for i in range(fps / RaceConstants.TICK_RATE):
			world._process(dt)
			var clock := world._playback
			if clock.weight > 0. and clock.weight < 1.:
				interpolated = true
				var shown := lerpf(clock.previous.tick, clock.current.tick, clock.weight)
				expected.sample_race(shown / RaceConstants.TICK_RATE)
				var sample := _weather_values(expected)
				in_sync = in_sync and _weather_values(weather.state) == sample
				if material:
					in_sync = in_sync and [material.get_shader_parameter("weather_ground"),
							material.get_shader_parameter("weather_air"),
							material.get_shader_parameter("weather_wind")] == sample
	_check(interpolated and in_sync, "Weather follows the fractional display clock at %d FPS" % fps)
	_check(not world.gate.visible and hero.gait.pose.motion == Pose.Motion.GROUND, "Clear the gate")
	var finish := _frame(tick + 1, 800.0, 0.0, true)
	var untouched := finish.to_wire().duplicate(true)
	world.apply_frame(finish)
	_check(world.finish_hold() > 3.9, "Hold through last finisher's coast")
	var last := hero.position
	var speed := hero.motion.speed
	var peak := 0.0
	var continuous := true
	var dip := .0
	var smile := .0
	var cheer := .0
	var held := false
	var released := false
	var profile := INF
	var quarter := INF
	var front := INF
	var frozen := true
	expected.sample_race(float(finish.tick) / RaceConstants.TICK_RATE)
	for i in range(5 * fps):
		world._process(dt)
		frozen = frozen and finish.to_wire() == untouched
		if i >= fps:
			frozen = frozen and _weather_values(weather.state) == _weather_values(expected)
		# Measure the actual moving shot in the runner's frame. A photo
		# second should still be looking at the winner coming into view.
		var t := world.camera._portrait
		if t >= 0. and t < world.camera.PORTRAIT_TIME:
			var arm := hero.to_local(world.camera.position)
			var bearing := rad_to_deg(atan2(absf(arm.x), arm.z))
			var pose := hero.gait.pose
			if bearing <= 90:
				profile = minf(profile, t)
			if bearing <= 60:
				quarter = minf(quarter, t)
			if bearing <= 20:
				front = minf(front, t)
			if bearing >= 45. and bearing <= 65.:
				held = held or (pose.gaze.x < -.25 and pose.jaw < .18 and pose.joy < .03)
			if bearing < 10.:
				released = released or (absf(pose.gaze.x) < .14 and pose.jaw > .41 and pose.joy > .29)
		dip = maxf(dip, hero.motion.acting.dip)
		cheer = maxf(cheer, world.actors[2].motion.acting.cheer)
		smile = maxf(smile, hero.gait.pose.joy)
		var visual := (last.z - hero.position.z) * fps
		peak = maxf(peak, visual)
		if visual < -.002 or absf(visual - speed) > .21 or hero.motion.speed > speed + .001:
			continuous = false
		speed = hero.motion.speed
		last = hero.position
	_check(profile < quarter and quarter < front and front < .68, "rear follow to profile and front")
	_check(held and released, "photo second holds on the winner then acknowledges at the front")
	print("Portrait profile / 60 / 20 degrees at %.3f / %.3f / %.3f s" % [profile, quarter, front])
	_check(dip > .98 and hero.motion.acting.dip == 0.0, "peak and recover at fractional tape")
	_check(cheer > .96 and world.actors[2].motion.acting.place == 1 and hero.motion.acting.place == 2
			and smile > .64 and smile < .85, "official ranks select celebration and relief")
	_check(continuous and peak < 22.02, "Smooth tape crossing at %d FPS (peak %.3f)" % [fps, peak])
	_check(is_zero_approx(speed) and absf(hero.motion.runout - 22.0 * 22.0 / 11.2) < .0001, "Exact stopping distance")
	_check(frozen and world._last_tick == finish.tick and world._targets[2] == finish.field[0]
			and world._targets[7] == finish.field[1]
			and world._seen[7].is_equal_approx(Vector2(800.0, 6.44)), "Official data unchanged")
	_check(world.actors[2].position.x > hero.position.x and is_equal_approx(world.finish_hold(), 1.4),
			"Lanes and end of presentation")
	var camera := world.camera
	var frame := hero.to_local(camera.position)
	_check(frame.z > 1.5 and absf(frame.x) < .4 and camera.fov == 42.0, "celebration in frame, inside lane")
	world.manual = true
	var orbit := camera.yaw
	camera.zoom(.1, world.player_finished())
	world._process(dt)
	_check(camera._review_orbit and camera.yaw == orbit and camera.fov > 42.0, "manual review takes precedence")
	_check(world.marks.multimesh.visible_instance_count > 0, "Running produced footfalls")
	weather.display_race(0.)
	expected.sample_race(0.)
	_check(world.marks.multimesh.visible_instance_count == 0 and _weather_values(weather.state) == _weather_values(expected),
			"Rewind clears future contacts and restores the saved event")
	print(fps, " FPS, peak ", peak, " m/s, runout ", hero.motion.runout, " m")
	world.free()

# Packet order and changes of neighbour must never flip an ongoing glance.
func _rivals() -> void:
	var runner := _runner(7, 6.4, 350., 1)
	var far := _runner(1, 7.52, 352.1, 2)
	var ahead := _runner(2, 6.46, 350.5, 3)
	var finished := _runner(3, 5.28, 350.1, 4, 0.0, 28.0)
	var field: Array[RunnerSnapshot] = [far, runner, ahead, finished]
	const DT := 1.0 / 60
	var solo := Acting.new(7, 0)
	solo.observe(runner, field, 800, 1)
	for frame in 60:
		solo.advance(DT, 350 + 22 * frame * DT, 22, false, 0, false, 0, 0)
	_check(solo.drive == 0 and solo.glance == 0 and solo.place == 0, "ignore distant, same-lane and finished runners")
	solo.advance(DT, 514, 22, false, 0, false, 0, 0)
	var start := solo.drive
	solo.advance(DT, 670, 22, false, 0, false, 0, 0)
	var halfway := solo.drive
	solo.advance(DT, 785, 22, false, 0, false, 0, 0)
	_check(start == 0 and halfway > start and solo.drive > halfway and solo.dip == 0, "progressive solo commitment before dip")
	var outside := _runner(4, 7.52, 350.1, 2)
	var inside := _runner(5, 5.28, 351.4, 3)
	var together: Array[RunnerSnapshot] = [inside, runner, outside]
	var remaining: Array[RunnerSnapshot] = [runner, inside]
	for sense in [-1.0, 1.0]:
		var cue := Acting.new(7, 0)
		var excursion := .0
		var flipped := false
		for frame in 120:
			if frame % (60 / RaceConstants.TICK_RATE) == 0:
				cue.observe(runner, together if frame < 8 else remaining, 800, sense)
			cue.advance(DT, 350 + 22 * frame * DT, 22, false, 0, false, 0, 0)
			excursion = maxf(excursion, -sense * cue.glance)
			flipped = flipped or sense * cue.glance > .001
		_check(excursion > .96 and not flipped and cue.glance == 0, "look at nearest rival once per pass on either bend")
		var pass_by := Acting.new(7, 0)
		for gap: float in [-.44, -.03, .09, -.08]:
			pass_by.observe(runner, [runner, _runner(4, 7.52, 350. - gap, 2)], 800, sense)
		pass_by.observe(runner, [runner, _runner(5, 5.28, 349.6, 2)], 800, sense)
		pass_by.observe(runner, [runner, inside], 800, sense)
		_check(is_inf(pass_by._exchange_age), "ignore jitter, target switches and skipped packets")
		var tape := Acting.new(7, 0)
		tape.observe(runner, [runner, outside], 800, sense)
		for frame in 45:
			tape.advance(DT, 778 + 22 * frame * DT, 22, false, 0, false, 0, 0)
		_check(tape.glance == 0 and tape.drive > .98 and tape.dip > .45, "hold focus through the tape")
