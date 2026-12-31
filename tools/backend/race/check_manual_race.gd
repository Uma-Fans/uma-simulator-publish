extends SceneTree

const I18n := preload("res://game/main/i18n/i18n.gd")

# Drive the live panel, including a right-hand turn, without touching career saves.
const Limits := preload("res://game/main/apis/race/RaceConstants.gd")
const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const Runner := preload("res://game/main/apis/race/models/RunnerSnapshot.gd")
const RaceExit := preload("res://game/main/apis/race_exit.gd")
const Season := preload("res://game/main/career/state/season.gd")
const RacePanel := preload("res://game/main/racing/race_panel.gd")
const Camera := preload("res://game/main/racing/race_camera.gd")
const COURSE := 10106

var season := Season.new()
var race := RacePanel.new()
var problem := ""
var previous := -1
var slow := 0.0
var pace_cost := 0.0
var ease_cost := 0.0
var push_cost := 0.0
var sample_hp := 0.0
var sample_at := 0.0
var free_travel := 0.0
var mouse_angle := 0.0
var sprint := 0.0
var run := 0.0
var launch := 0.0
var opening_metres := 0.0
var eased := 0.0
var idle_at := -1.0
var stopped_at := -1.0
var rotation := 0.0
var steering := 0.0
var start_lane := 0.0
var ready_shot := Vector3.ZERO
var launch_shift := 0.0
var free_heading := 0.0
var last_heading := 0.0
var lateral_seq := -1
var lateral_tick := -1
var acknowledged := -1
var warm_at := -1
var grid_delay := -1
var cached_grid := false
var release_speed := 0.0
var release_at := 0.0
var coast := 0.0
var side_speed := 0.0
var brake_speed := 0.0
var brake_drop := 0.0
var brake_peak := 0.0
var rail_speed := 0.0
var rail_delta := INF
var rail_seq := -1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(season)
	season.save_root = "user://manual-race-" + season.client.random_id()
	if not await season.connect_local() or not await season.start(112001) or not await season.enter(COURSE,"FrontRunner"):
		await _finish(season.last_error)
		return
	var view := season.snapshot.view
	var attempt := view.race
	var path := await season.course_path(COURSE,attempt.pathVersion)
	if not path:
		await _finish(season.last_error)
		return
	root.add_child(race)
	race.setup(path,season.catalog.courses[COURSE],season.catalog.profiles,attempt.field,view.trainee,
			attempt.weather,season.catalog.info.skillNames)
	race.stream.expect_field(attempt)
	race.updated.connect(_record)
	race.closed.connect(func(reason: RaceExit) -> void:
		if reason.kind != RaceExit.Kind.COMPLETED:
			problem = "Race closed. " + reason.message)
	var mode := Input.mouse_mode
	Input.action_press("walk_forward")
	race.enter(season.client,view.careerId,attempt.attemptId,attempt.pathVersion)
	var deadline := Time.get_ticks_msec()+115000
	while problem.is_empty() and (not race.hud.frame or not race.hud.frame.finished):
		await process_frame
		var camera := race.world.camera
		if race._warming:
			if warm_at < 0:
				warm_at = Time.get_ticks_msec()
			cached_grid = cached_grid or race._grid != null
			if race.hud.countdown != "1" or race._live or race.stream._sequence != 0 or race.hud.frame:
				problem = "Preconnect released the grid before green"
		if race.hud.countdown == I18n.t("race.connecting") and warm_at >= 0 and Time.get_ticks_msec() - warm_at < 600:
			problem = "Connection notice flashed during a short handshake"
		if race.hud.countdown == "1" and not race.hud.frame:
			if camera.phase not in [Camera.Phase.FOLLOW_READY, Camera.Phase.WAITING_FOR_GRID] or not race.hud._forward \
					or race.world.gate.to_local(camera.global_position).z < 0:
				problem = "Follow view or pre-held W was not ready at one"
			ready_shot = camera.position
		if Time.get_ticks_msec() > deadline:
			problem = "Timed out"
	if problem.is_empty():
		if Input.mouse_mode != mode or race.world.gate.visible:
			problem = "Mouse mode or gate did not reset"
		elif not await season.resume(view.careerId) or season.snapshot.view.turn != 2:
			problem = "Settlement"
		elif launch <= 0 or idle_at <= 0 or sprint < run+1 or eased > sprint-1 or eased < run-1:
			problem = "Start, acceleration or return to cruising speed"
		elif rotation < 0.8 or steering < 0.5 or acknowledged < 1 or race.hud.runner.finishTime == null:
			problem = "Speed, orientation, lane or finish"
		elif slow <= 0 or free_travel <= 0 or ease_cost <= 0 or ease_cost >= pace_cost or pace_cost >= push_cost:
			problem = "Expected HP per metre to rise from LMB to pace to RMB, with a valid mouse steering sample"
		elif coast <= 0 or side_speed < 12 or brake_drop < 3 or rail_delta >= .02:
			problem = "Missing coasting, evasive sidestep, braking or rail comparison"
	print("Launch %.2f m/s, camera shift %.6f m, run %.2f m/s, push %.2f m/s, eased %.2f m/s, stopped at %.2f m, lateral %.2f m, ack %d ticks, bend %.2f rad, tick %d" %
			[launch,launch_shift,run,sprint,eased,stopped_at,steering,acknowledged,rotation,previous])
	print("Free mouse cut %.3f m, LMB %.3f m/s, HP/m left %.3f, neutral %.3f, right %.3f" %
			[free_travel, slow, ease_cost, pace_cost, push_cost])
	print("Preconnect to grid %d ms (cached %s), coast %.3f m, evasive speed %.3f m/s, S drop %.3f m/s, rail %.3f m/s, W delta %.6f m/s" %
			[grid_delay, cached_grid, coast, side_speed, brake_drop, rail_speed, rail_delta])
	await _finish(problem)


func _record(frame: RaceSnapshot) -> void:
	var t := frame.tick
	var r := race.hud.runner
	var camera := race.world.camera
	if previous < 0:
		grid_delay = Time.get_ticks_msec() - warm_at
		if warm_at < 0 or race._warming:
			problem = "Manual grid did not wait for a preconnected green light"
		launch_shift = camera.position.distance_to(ready_shot)
		if camera.phase != Camera.Phase.RACING or camera.track_relative \
				or launch_shift > .001 or not race.world.gate.visible:
			problem = "The start changed the view or skipped the gate"
		if t != 0 or not race.hud._forward or race.stream._sequence != 1 \
				or not race._last.is_equal_approx(Vector3(1,0,0)):
			problem = "Held W was not sent with the grid"
		start_lane = r.lane
		for i in frame.field.size():
			var id := season.snapshot.view.race.field[i].runnerId
			if frame.field[i].speed != 0 or absf(race.world._seen[id].y - (1.52+i*1.12)) > 0.001:
				problem = "Starting grid mismatch"
	if t > 0 and t <= 18:
		if frame.accepted < 0 or r.metres < opening_metres or absf(r.lane - start_lane) > .001:
			problem = "Late or backward launch"
		opening_metres = r.metres
	if previous < Limits.TICK_RATE and t >= Limits.TICK_RATE:
		launch = r.speed
		if launch < 5 or launch > 11 or frame.field[0].metres - r.metres > 1.5:
			problem = "Uneven first second"
	if previous < 18 and t >= 18:
		release_speed = r.speed
		release_at = r.metres
		Input.action_release("walk_forward")
		_key(KEY_W, false)
		if race._last != Vector3.ZERO:
			problem = "Direction release missed its input frame"
		_button(true)
	if previous == 18 and t <= 20:
		var drag := (release_speed - r.speed) * Limits.TICK_RATE / (t - previous)
		if r.speed <= 0 or drag < 14.9 or drag > 26.1 or r.metres <= release_at:
			problem = "A brief key release lost longitudinal inertia"
	if t >= 34 and t < 40:
		if idle_at < 0:
			idle_at = r.metres
			coast = idle_at - release_at
		if r.metres != idle_at or r.speed != 0:
			problem = "Movement without WASD"
	if previous < 26 and t >= 26:
		var from := camera.yaw
		_mouse(.15)
		if camera.track_relative or not is_equal_approx(angle_difference(from, camera.yaw), -.15):
			problem = "Free direction ignored the mouse"
		_mouse(-.15)
		free_heading = camera.yaw
	if previous < 40 and t >= 40:
		_button(false)
		Input.action_press("walk_forward")
	if previous < 55 and t >= 55:
		if camera.track_relative or absf(angle_difference(camera.yaw, free_heading)) > .001:
			problem = "Free direction changed world heading"
	if previous < 77 and t >= 77:
		# W alone on a straight. Turn the view 15 degrees into free space.
		start_lane = r.lane
		mouse_angle = deg_to_rad(15) * (1.0 if start_lane > 6 else -1.0)
		_mouse(mouse_angle)
		if absf(race._controls().y - sin(mouse_angle)) > .00001:
			problem = "Mouse rotation did not produce a continuous W steering axis"
	if previous < 82 and t >= 82:
		free_travel = (start_lane - r.lane) * signf(mouse_angle)
		if free_travel < .8 or free_travel > 2.4:
			problem = "Mouse steering failed to cut onto a new line"
		_mouse(-mouse_angle)
		_key(KEY_C, true)
	# Compare settled samples from the same live runner, excluding transitions.
	if previous < 118 and t >= 118:
		sample_hp = r.hp
		sample_at = r.metres
	if t >= 120 and t < 130:
		run = maxf(run, r.speed)
	if previous < 130 and t >= 130:
		pace_cost = (sample_hp - r.hp) / maxf(.01, r.metres - sample_at)
		_button(true, MOUSE_BUTTON_LEFT)
	if previous < 143 and t >= 143:
		sample_hp = r.hp
		sample_at = r.metres
	if previous < 150 and t >= 150:
		slow = r.speed
		ease_cost = (sample_hp - r.hp) / maxf(.01, r.metres - sample_at)
		if not race._last.is_equal_approx(Vector3(.8, 0, 0)) or slow >= run - 2 \
				or race.hud.mode_name() != I18n.t("race.mode.ease") or race.world.cues.pushing:
			problem = "LMB did not ease below the current tactical pace"
		_button(true)
	if previous < 158 and t >= 158:
		if race._last != Vector3.RIGHT or race.hud._effort or race.world.cues.pushing \
				or r.speed <= slow + .9 or race.hud.mode_name() != I18n.t("race.mode.style_cruise"):
			problem = "Holding both buttons should return to neutral pace"
		_button(false)
	if previous < 161 and t >= 161:
		if not race._last.is_equal_approx(Vector3(.8, 0, 0)):
			problem = "Releasing RMB should leave LMB active"
		_button(false, MOUSE_BUTTON_LEFT)
		_button(true)
	if previous < 166 and t >= 166:
		if not race._last.is_equal_approx(Vector3(1, 0, 1)) or not race.hud._effort \
				or not race.world.cues.pushing or race.hud.mode_name() != I18n.t("race.mode.push"):
			problem = "RMB did not accelerate"
	if previous < 177 and t >= 177:
		sample_hp = r.hp
		sample_at = r.metres
	if t >= 177 and t < 190:
		sprint = maxf(sprint,r.speed)
	if previous < 190 and t >= 190:
		push_cost = (sample_hp - r.hp) / maxf(.01, r.metres - sample_at)
		_button(false)
	if t >= 209 and t < 218:
		eased = r.speed
	if t >= 218 and previous < 266:
		_brake(t, r)
	if previous < 266 and t >= 266:
		start_lane = r.lane
		Input.action_press("walk_right" if start_lane > 6 else "walk_left")
		var sequence := race.stream._sequence
		_key(KEY_D if start_lane > 6 else KEY_A, true)
		if race.stream._sequence != sequence + 1 or absf(race._last.y) != 1:
			problem = "Lateral edge was not sent immediately"
		lateral_tick = t
		lateral_seq = sequence
	if acknowledged < 0 and lateral_seq >= 0 and frame.accepted >= lateral_seq:
		acknowledged = t - lateral_tick
	if t >= 266 and t <= 278 and absf(r.metres - stopped_at) > .00001:
		problem = "Sideways motion from rest generated forward travel"
	if previous < 278 and t >= 278:
		steering = absf(r.lane-start_lane)
		Input.action_release("walk_right")
		Input.action_release("walk_left")
		Input.action_press("walk_forward")
		_button(true)
		last_heading = camera.yaw
	if previous < 286 and t >= 286:
		_key(KEY_ALT, true)
		_mouse(1.2)
		if not camera.looking or absf(race.world.course_bearing()) < 1:
			problem = "Free look did not move the camera"
	if previous < 298 and t >= 298:
		_key(KEY_ALT, false)
	if t >= 278 and r.finishTime == null:
		if not camera.track_relative or race.world.track_axes(Vector2.UP) != Vector2.RIGHT:
			problem = "Bend or orbit biased held W"
		rotation += absf(angle_difference(last_heading, camera.yaw))
		last_heading = camera.yaw
		if t >= 350 and rail_delta == INF:
			_rail(frame, r)
		if previous < 325 and t >= 325:
			# Finish coasting back to cruise before the rail comparison.
			_button(false)
	previous = t


func _brake(t: int, r: Runner) -> void:
	if previous < 218:
		release_at = r.metres
		start_lane = r.lane
		Input.action_release("walk_forward")
		Input.action_press("walk_right" if start_lane > 6 else "walk_left")
		_key(KEY_D if start_lane > 6 else KEY_A, true)
	elif previous < 220 and t >= 220:
		side_speed = r.speed
		if r.metres <= release_at or absf(r.lane - start_lane) < .01:
			problem = "No moving sidestep"
		Input.action_release("walk_right")
		Input.action_release("walk_left")
		Input.action_press("walk_forward")
		_key(KEY_W, true)
	elif previous < 224 and t >= 224:
		# Let the lateral velocity settle first. Snapshot speed is the
		# magnitude, so the next difference now measures braking alone.
		Input.action_release("walk_forward")
		Input.action_press("walk_back")
		_key(KEY_S, true)
		brake_speed = r.speed
		brake_peak = r.metres
	elif t > 224 and t < 253:
		if brake_drop == 0 and r.speed < brake_speed:
			if r.metres <= brake_peak or r.speed <= 0:
				problem = "S reversed without braking first"
		brake_drop = maxf(brake_drop, brake_speed - r.speed)
		brake_peak = maxf(brake_peak, r.metres)
	if previous < 253 and t >= 253:
		if r.metres >= brake_peak - 1:
			problem = "S never reversed after braking"
		Input.action_release("walk_back")
		_key(KEY_S, false)
	if t >= 264:
		if stopped_at < 0:
			stopped_at = r.metres
		if r.speed != 0 or r.metres != stopped_at:
			problem = "No rest after braking and reversing"


func _rail(frame: RaceSnapshot, r: Runner) -> void:
	# On this right-handed course D cuts inward. Compare adjacent commands
	# inside the same pace section, after sustained contact on the bend.
	if previous < 350:
		Input.action_press("walk_right")
		_key(KEY_D, true)
	if rail_seq < 0:
		var section := fmod(r.metres, race.hud.length / 24.0)
		if frame.tick >= 430 and section > 10 and section < 24:
			if absf(r.lane - .43) > .001 or r.speed < 18 or race._last.y <= 0:
				problem = "Inward diagonal y=%.6f v=%.4f held=%s" % [r.lane, r.speed, race._last]
			rail_speed = r.speed
			rail_seq = race.stream._sequence
			Input.action_release("walk_right")
			_key(KEY_D, false)
	elif frame.accepted >= rail_seq:
		rail_delta = absf(r.speed - rail_speed)
		if absf(r.lane - .43) > .001 or rail_delta >= .02:
			problem = "Release rail y=%.6f v=%.4f delta=%.6f" % [r.lane, r.speed, rail_delta]


func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	race._input(event)


func _mouse(radians: float) -> void:
	var event := InputEventMouseMotion.new()
	event.screen_relative = Vector2(radians / race.world.settings.radians_per_pixel(), 0)
	race._input(event)
	race._flush_look()


func _button(down: bool, button := MOUSE_BUTTON_RIGHT) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	var mask := MOUSE_BUTTON_MASK_RIGHT if button == MOUSE_BUTTON_RIGHT else MOUSE_BUTTON_MASK_LEFT
	event.button_mask = Input.get_mouse_button_mask() | mask if down else Input.get_mouse_button_mask() & ~mask
	Input.parse_input_event(event)


func _finish(detail: String) -> void:
	for action in ["walk_left","walk_right","walk_back","walk_forward"]:
		Input.action_release(action)
	_button(false)
	_button(false, MOUSE_BUTTON_LEFT)
	race.stream.disconnect_race()
	race.queue_free()
	var pid := season.local.child_pid
	season.local.stop()
	var deadline := Time.get_ticks_msec()+8000
	while pid > 0 and OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(0.1).timeout
	if pid <= 0 or not OS.is_process_running(pid):
		var folder := ProjectSettings.globalize_path(season.save_root)
		for file in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
	if not detail.is_empty():
		push_error(detail)
	quit(0 if detail.is_empty() else 1)
