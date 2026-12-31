## Reproducible script-side load. Run with --headless --fixed-fps 60 after
## producing the Scala field and profile fixtures. No network or GPU work.
extends SceneTree

const RacePanel := preload("res://game/main/racing/race_panel.gd")
const RaceSnapshot := RacePanel.RaceSnapshot
const RaceEntry := RacePanel.RaceEntry
const ProfileList := preload("res://game/main/apis/catalog/types/ProfileList.gd")
const CatalogIndex := preload("res://game/main/career/state/catalog_index.gd")
const Wire := preload("res://game/main/apis/wire.gd")
const COURSE := 10301
const TEAM := [100101, 100201, 112001, 101301, 105802, 106601, 109701, 112701, 100301]
const SPACING := [38, 24, 8, 3, 0, -3, -9, -18, -36]
const WARMUP := 120
const FRAMES := 960
const HZ := 60
const EVENTS := 17
const STRIDE := 20.0 / Wire.Limits.TICK_RATE


class RecordedInput extends RacePanel.StreamClient:
	func control(_pace: float, _steering: float, _effort: float) -> int:
		_sequence += 1
		return _sequence - 1


class IntentProbe extends RacePanel.World.MotionPreview:
	var updates := 0

	func hold(intent: Vector3) -> void:
		updates += 1
		super.hold(intent)


var _draws := 0


func _initialize() -> void:
	_run.call_deferred()


func _frames(base: RaceSnapshot) -> Array[RaceSnapshot]:
	var result: Array[RaceSnapshot] = []
	# Keep fixture construction and scalar -> object conversion outside measurement.
	for tick in 1 + (WARMUP + FRAMES) / 4:
		var snap := RaceSnapshot.new(base.to_wire())
		snap.tick = tick + 75
		for i in TEAM.size():
			var runner := snap.field[i]
			runner.metres = 100.0 + tick * STRIDE + SPACING[i]
			runner.speed = 20.0
			runner.hp = runner.maxHp - runner.metres
			runner.phase = RaceSnapshot.RunnerSnapshot.RacePhase.Value.MIDDLE
		result.append(snap)
	return result


func _report(label: String, times: PackedInt64Array) -> void:
	times.sort()
	print("%s us  p50=%d  p95=%d  p99=%d  max=%d" % [label, times[FRAMES * 50 / 100 - 1],
			times[FRAMES * 95 / 100 - 1], times[FRAMES * 99 / 100 - 1], times[-1]])


func _run() -> void:
	var profiles: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://backend/target/profile-list.json"))
	var initial: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://backend/target/fixture/field.json"))
	if not Wire.accepts("ProfileList", profiles) or not Wire.accepts("RaceSnapshot", initial):
		push_error("Expected generated race and catalog fixtures")
		quit(1)
		return
	var catalog := CatalogIndex.new(ProfileList.new(profiles))
	var frames := _frames(RaceSnapshot.new(initial))
	var grid: Array[RaceEntry] = []
	for i in TEAM.size():
		var profile := catalog.profiles[TEAM[i]]
		grid.append(RaceEntry.new({
			"runnerId": frames[0].field[i].runnerId, "profileId": profile.profileId,
			"style": Wire.Contracts.TYPES.Style[0], "skills": [],
			"stats": profile.stats.to_wire(), "aptitudes": profile.aptitudes.to_wire(),
		}))
	var hero := frames[0].field[4].runnerId
	var panel := RacePanel.new()
	panel.stream.free()
	panel.stream = RecordedInput.new()
	root.add_child(panel)
	var probe := IntentProbe.new()
	var world := panel.world
	world._preview = probe
	panel.setup(catalog.installed(COURSE), catalog.courses[COURSE], catalog.profiles, grid, hero,
			RacePanel.Weather.Value.SUNNY, catalog.info.skillNames)
	var models := 0
	for actor in world.actors.values():
		if not actor.has_node("PracticeRig"):
			models += 1
	panel.hud.draw.connect(func() -> void: _draws += 1)
	# Explicitly time the same process work on both versions. The engine
	# still flushes the skeletons and deferred canvas redraws each frame.
	panel.set_process(false)
	world.set_process(false)
	Input.action_press("walk_forward")
	panel.stream._publish(frames[0])
	for i in 4:
		await process_frame
	var input_us := PackedInt64Array()
	var scene_us := PackedInt64Array()
	var frame_us := PackedInt64Array()
	var look := InputEventMouseMotion.new()
	var tick := 1
	var stalls := 0
	var near_stalls := 0
	var npc := frames[0].field[3].runnerId
	var max_along := 0.0
	var max_across := 0.0
	var max_face := 0.0
	var max_yaw_error := 0.0
	var styles := 0
	for i in WARMUP + FRAMES:
		if i == WARMUP:
			_draws = 0
			probe.updates = 0
			styles = panel.hud.style_count()
		# One 50 ms late arrival every 4 s. A clock that eagerly consumes
		# the reserve during stable arrivals will starve repeatedly.
		var due := 4 * (tick - 1) + (3 if tick % 60 == 43 else 0)
		var before := world._seen[hero]
		var front := world._seen[npc].x
		var heading := world._heading[hero]
		var yaw := world.camera.yaw
		var turn := .011 if (i + 15) % 60 < 30 else -.011
		look.screen_relative = Vector2(turn / (world.settings.radians_per_pixel() * EVENTS), 0)
		var start := Time.get_ticks_usec()
		if i == due:
			frames[tick].accepted = panel.stream._sequence - 1
			panel.stream._publish(frames[tick])
			tick += 1
		var sample := Time.get_ticks_usec()
		for j in EVENTS:
			panel._input(look)
		panel._process(1.0 / HZ)
		var pose := Time.get_ticks_usec()
		world._process(1.0 / HZ)
		var end := Time.get_ticks_usec()
		await process_frame
		if i < WARMUP:
			continue
		frame_us.append(Time.get_ticks_usec() - start)
		input_us.append(pose - sample)
		scene_us.append(end - pose)
		var travel := world._seen[hero] - before
		if world._seen[npc].x <= front:
			stalls += 1
		if travel.x < .1:
			near_stalls += 1
		max_along = maxf(max_along, travel.x)
		max_across = maxf(max_across, absf(travel.y))
		max_face = maxf(max_face, absf(angle_difference(heading, world._heading[hero])))
		max_yaw_error = maxf(max_yaw_error, absf(angle_difference(yaw, world.camera.yaw) + turn))
	var created := panel.hud.style_count() - styles
	print("%d/%d local models, %d frames, %d mouse events, %d intent updates, %d HUD redraws, %d new HUD styles" % [
			models, TEAM.size(), FRAMES, EVENTS * FRAMES, probe.updates, _draws, created])
	print("NPC stalls %d, player <0.1 m steps %d, peak travel (%.6f, %.6f) m, peak heading step %.6f rad, camera error %.9f rad" % [
			stalls, near_stalls, max_along, max_across, max_face, max_yaw_error])
	_report("Input", input_us)
	_report("World", scene_us)
	_report("Full headless frame", frame_us)
	Input.action_release("walk_forward")
	panel.queue_free()
	await process_frame
	# Scheduling noise affects machine timings. Only regression-test work
	# counts and geometry, not this machine's wall-clock result.
	var ok := probe.updates == FRAMES and _draws == FRAMES / 4 and created == 0 and stalls == 0 and near_stalls == 0 \
			and max_along < .4 and max_across < .1 and max_face < .08 and max_yaw_error < .00001
	if not ok:
		push_error("Race presentation lost its frame or redraw bounds")
	quit(0 if ok else 1)
