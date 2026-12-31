extends Control

signal closed(reason: RaceExit)
signal updated(frame: RaceSnapshot)
signal starting(course: CourseSummary, attempt: String, countdown_seconds: float)

const World := preload("res://game/main/racing/race_world.gd")
const Signs := preload("res://game/main/i18n/race_signs.gd")
const Overlay := preload("res://game/main/racing/race_hud.gd")
const Line := preload("res://game/main/racing/course/course_line.gd")
const StreamClient := preload("res://game/main/apis/race_stream.gd")
const Transport := preload("res://game/main/apis/transport.gd")
const RaceExit := StreamClient.RaceExit
const RaceSnapshot := StreamClient.RaceSnapshot
const PathData := preload("res://game/main/apis/catalog/models/CoursePath.gd")
const CourseSummary := preload("res://game/main/apis/catalog/models/CourseSummary.gd")
const RaceEntry := preload("res://game/main/apis/race/models/RaceEntry.gd")
const StartingProfile := preload("res://game/main/apis/catalog/models/StartingProfile.gd")
const Weather := preload("res://game/main/apis/race/models/Weather.gd")
const COUNT_SECONDS := 0.73
const PRECONNECT_SECONDS := 0.125
const CONNECT_NOTICE_MS := 600
const READ_BUTTONS := 2
const STEER_INTERVAL := 1.0 / 45.0

var race_view: SubViewport
var world := World.new()
var hud := Overlay.new()
var stream := StreamClient.new()
var _course: CourseSummary
var _elapsed := 0.0
var _last := Vector3.ZERO
var _buttons := Vector3.ZERO
var _mouse_delta := Vector2.ZERO
var _pending_press := 0
var _credit := 12.0
var _credit_time := 0
var _captured := false
var _capture_frame := -1
var _previous_mouse := Input.MOUSE_MODE_VISIBLE
var _leaving := false
var _live := false
var _adjust := 1.0
var _warming := false
var _grid: RaceSnapshot
var _latest: RaceSnapshot
var _notice_at := -1


func setup(path: PathData, course: CourseSummary, profiles: Dictionary[int, StartingProfile],
		field: Array[RaceEntry], controlled: int, weather: Weather.Value, _skill_names: Dictionary[int, String],
		replay := false, visual_model: Node3D = null, condition := "Firm") -> void:
	_course = course
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Use physical window pixels. A stretched SubViewportContainer would keep
	# the race at the UI's logical size even in a higher-resolution window.
	var surface := TextureRect.new()
	surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(surface)
	race_view = SubViewport.new()
	race_view.own_world_3d = true
	race_view.audio_listener_enable_3d = true
	surface.add_child(race_view)
	surface.texture = race_view.get_texture()
	_resize_surface()
	world.settings.apply_viewport(race_view)
	world.settings.apply_shadows()
	get_window().size_changed.connect(_resize_surface)
	race_view.add_child(world)
	var line := Line.new(path, course.direction)
	world.build(line, course, field, profiles, controlled, weather, visual_model, condition)
	_adjust = line.outside
	world.manual = not replay
	Signs.attach(world.arena, ceili(line.length / float(line.period)) - 1 if line.period > 0 else 0)
	Signs.attach(world.gate, 0)
	hud.controlled = controlled
	hud.cues = world.cues
	hud.replay = replay
	hud.length = course.length
	hud.feedback.triggered.connect(world.skill_feedback)
	hud.course = course
	# The gate is built in entry order. Live snapshots are in running order.
	for i in field.size():
		var id := field[i].runnerId
		hud.gates[id] = i + 1
		hud.slugs[id] = profiles[field[i].profileId].slug
		if id == controlled:
			hud.feedback.set_owned(field[i].skills)
	hud.countdown = "race.ready"
	add_child(hud)
	add_child(stream)
	stream.snapshot.connect(_on_snapshot)
	stream.intermediate.connect(world.buffer_frame)
	stream.interrupted.connect(_leave)


func _resize_surface() -> void:
	race_view.size = get_window().size.max(Vector2i(2, 2))
	world.settings.resize_viewport(race_view)


func enter(client: Transport, career: String, attempt: String, path_version: String, resume_tick := 0) -> void:
	var warm := resume_tick <= 0 and not hud.replay
	starting.emit(_course, attempt, 3.0 * COUNT_SECONDS if resume_tick <= 0 else 0.0)
	if resume_tick <= 0:
		for count in [3, 2, 1]:
			world.countdown(count, COUNT_SECONDS)
			hud.countdown = str(count)
			hud.queue_redraw()
			var advance := PRECONNECT_SECONDS if warm and count == 1 else 0.0
			await get_tree().create_timer(COUNT_SECONDS - advance).timeout
			if _leaving:
				return
	if warm:
		# Only fresh manual races have the server's 400 ms grid hold. Do
		# not start that clock during the presentation or send before green.
		_warming = true
		stream.connect_race(client, career, attempt, path_version, false, true)
		if _leaving:
			return
		await get_tree().create_timer(PRECONNECT_SECONDS, true, false, true).timeout
		if _leaving:
			return
		_warming = false
	world.wait_for_grid(resume_tick > 0)
	_notice_at = Time.get_ticks_msec() + CONNECT_NOTICE_MS
	if not warm:
		stream.connect_race(client, career, attempt, path_version, hud.replay, true)
	elif _grid:
		_on_snapshot(_grid)
		_grid = null
		if _latest:
			_on_snapshot(_latest)
			_latest = null


func _on_snapshot(frame: RaceSnapshot) -> void:
	if _leaving:
		return
	if _warming:
		if not _grid:
			_grid = frame
		else:
			_latest = frame
		return
	_notice_at = -1
	var first_live: bool = hud.frame == null and not hud.replay and not frame.finished
	if first_live:
		_previous_mouse = Input.mouse_mode
		_captured = true
		_capture_frame = Engine.get_process_frames()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	world.show()
	world.apply_frame(frame)
	hud.apply_frame(frame)
	_live = not frame.finished
	if not _live or world.player_finished():
		world.cues.driving = false
		world.cues.pushing = false
	if first_live:
		# The grid supplies the camera basis and the stream's initial sequence.
		# Send keys held through the countdown in this same frame.
		_poll_controls(true)
		# A send error can synchronously interrupt and close this panel.
		if _leaving:
			return
	updated.emit(frame)
	if frame.finished and not _leaving:
		_release_mouse()
		await get_tree().create_timer(world.finish_hold()).timeout
		_leave(stream.exit_reason)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_leave(stream.exit_reason)
	if not _captured or not _live or _leaving:
		return
	if event is InputEventMouseMotion:
		# Accumulate raw pixels. The panel runs ahead of its world and camera
		# in this same frame, regardless of the mouse polling frequency.
		if Engine.get_process_frames() > _capture_frame + 1:
			_mouse_delta += event.screen_relative
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			world.camera.zoom(world.settings.zoom_delta(event.button_index), world.player_finished())
		elif event.button_index == MOUSE_BUTTON_LEFT or event.button_index == MOUSE_BUTTON_RIGHT:
			# Sample chords once per render frame. Only a complete, unopposed
			# tap between samples needs an extra press ahead of its release.
			var left: bool = event.button_index == MOUSE_BUTTON_LEFT
			var pedal: int = -1 if left else 1
			var other: int = MOUSE_BUTTON_MASK_RIGHT if left else MOUSE_BUTTON_MASK_LEFT
			if (event.button_mask & other) != 0 or _pending_press == -pedal:
				_pending_press = 0
			elif event.pressed:
				_pending_press = pedal
			elif _pending_press == pedal:
				_pending_press = 0
				_flush_look()
				_poll_controls(false, pedal)
				_poll_controls(false, 0)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and not event.echo and not world.player_finished():
		_flush_look()
		var changed_view := false
		if event.physical_keycode == KEY_C and event.pressed:
			world.camera.switch_direction(world._track_yaw())
			changed_view = true
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_ALT:
			world.camera.looking = event.pressed
			changed_view = true
			get_viewport().set_input_as_handled()
		_poll_controls(changed_view)


func _process(delta: float) -> void:
	if _notice_at >= 0 and not _leaving and Time.get_ticks_msec() >= _notice_at:
		_notice_at = -1
		hud.countdown = "race.connecting"
		hud.queue_redraw()
	if _leaving:
		return
	_flush_look()
	var pedal := _read_pedal()
	_pending_press = 0
	if not hud.replay and (not hud.frame or not hud.frame.finished):
		hud.controls(Input.get_axis("walk_back", "walk_forward") > 0, pedal)
		hud.camera_mode(world.camera.track_relative, world.camera.looking)
	if hud.runner != null and not hud.frame.finished and hud.runner.finishTime == null:
		hud.navigation(world.player_marker(), world.course_bearing() if not hud.replay else 0.0)
	if not _live or hud.replay:
		return
	_elapsed += delta
	_poll_controls(false, pedal)


func _flush_look() -> void:
	if _mouse_delta != Vector2.ZERO:
		world.camera.look(world.settings.look_delta(_mouse_delta), world.player_finished())
		_mouse_delta = Vector2.ZERO


static func _pedal(left: bool, right: bool) -> int:
	return int(right) - int(left)


func _read_pedal() -> int:
	return _pedal(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT), Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))


func _poll_controls(force := false, pedal := READ_BUTTONS) -> void:
	if pedal == READ_BUTTONS:
		pedal = _read_pedal()
	var stick := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	var buttons := Vector3(stick.x, stick.y, pedal)
	var edge := force or buttons != _buttons
	# Local intent changes before the socket cadence, credit check and ACK.
	var next := _project(stick, pedal)
	world.local_intent(Vector3(next.x, next.y * _adjust, next.z))
	if not edge and _elapsed < STEER_INTERVAL:
		return
	if not edge and _elapsed < 0.1 and next.is_equal_approx(_last):
		return
	# Edges bypass the mouse cadence. Even with auto-clicks stay below the
	# stream's 90/s ceiling, retaining the newest intent for the next frame.
	var now := Time.get_ticks_usec()
	_credit = minf(12.0, _credit + (now - _credit_time) * 0.000064)
	_credit_time = now
	if _credit < 1.0:
		return
	_credit -= 1.0
	_buttons = buttons
	_elapsed = 0.0 if edge or _elapsed >= 0.1 else fmod(_elapsed, STEER_INTERVAL)
	_last = next
	var sent := stream.control(next.x, next.y * _adjust, next.z)
	if sent >= 0:
		world.mark_sent(sent)


func _controls(pedal := READ_BUTTONS) -> Vector3:
	var stick := Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	return _project(stick, _read_pedal() if pedal == READ_BUTTONS else pedal)


func _project(stick: Vector2, pedal: int) -> Vector3:
	if stick.is_zero_approx() or (hud.runner and hud.runner.finishTime != null):
		return Vector3.ZERO
	# Radius is independent of heading. Both buttons cancel to neutral.
	var axes := world.track_axes(stick) * (.80 if pedal < 0 else 1.0)
	return Vector3(axes.x, axes.y, float(pedal > 0))


func _release_mouse() -> void:
	if _captured:
		_captured = false
		Input.mouse_mode = _previous_mouse


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and _captured:
		_leave(stream.exit_reason)


func _exit_tree() -> void:
	_release_mouse()
	if not _leaving and race_view:
		world.settings.apply_campus(get_viewport())


func _leave(reason: RaceExit) -> void:
	if _leaving:
		return
	_leaving = true
	_release_mouse()
	stream.disconnect_race()
	world.settings.apply_campus(get_viewport())
	closed.emit(reason)
