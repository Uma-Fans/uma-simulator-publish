extends SpringArm3D

const ActivityController := preload("res://game/main/activities/activity_controller.gd")
const GameSettings := preload("res://game/main/settings/game_settings.gd")

const Travel := preload("res://game/main/player/stride_speed.gd")
const Mode := ActivityController.Mode

const MIN_LENGTH := 1.8
const MAX_LENGTH := 7.5
const BIKE_RATE := deg_to_rad(128.)
const SEAT_RATE := deg_to_rad(78.)
const RETURN_RATE := deg_to_rad(105.)
const TELEPORT := 2.0

enum Shot { MANUAL, START, BIKE, FURNITURE, RETURN }


# Exact critically damped step. Limiting the error fed into the spring
# bounds the steady slew rate without clipping either end of the move.
class Spring:
	var value := 0.
	var velocity := 0.

	func snap(to: float) -> void:
		value = to
		velocity = 0.

	func advance(to: float, rate: float, dt: float, limit := INF) -> float:
		var reach := 2. * limit / rate
		var error := clampf(value - to, -reach, reach)
		var change := (velocity + rate * error) * dt
		var decay := exp(-rate * dt)
		value += (error + change) * decay - error
		velocity = (velocity - rate * change) * decay
		if absf(value - to) < .00002 and absf(velocity) < .0002:
			snap(to)
		return value


@onready var _initial_transform := transform
@onready var initial_length := spring_length
@onready var _camera: Camera3D = $Camera
@onready var _lens := _camera.fov
var _aperture := Spring.new()
var looking := true
# Physical Alt keys and the controls sheet can own the cursor concurrently.
const HELP_POINTER := -1
var _pointer_holds: Dictionary[int, bool] = {}
var _resume_look := false
var settings := GameSettings.new()
var _shot := Shot.MANUAL
var _view_start: Vector3
var _pitch := Spring.new()
var _yaw := Spring.new()
var _bike_heading := 0.
var _mount := 0.
var _approach := 0.
var _eye := Spring.new()
var _steps := Spring.new()
var _zoom := Spring.new()
var _target_length := 0.
var _mode := Mode.GROUND
var _bias := 0.
var _wheel := false
var _body_y := 0.
var _previous_height := 0.
var _previous_length := 0.
var _previous_angles := Vector2.ZERO
var _target_axis := Vector3.ZERO
var _sweep := PhysicsShapeQueryParameters3D.new()
var _boom := Spring.new()
var _recovering := false
var _hold := 0.
var _tightest := INF
var _last_eye := Vector3.INF
var _last_axis := Vector3.ZERO
var _fade := 0.
var _opacity: Dictionary[GeometryInstance3D, float] = {}


func _ready() -> void:
	_sweep.shape = shape
	_sweep.collision_mask = collision_mask
	reset()
	capture(true)
	# Offline film and still cameras own their own SubViewport quality.
	if get_viewport() is Window:
		get_window().size_changed.connect(_resize_window)
		_resize_window()


func _resize_window() -> void:
	var window := get_window()
	window.mesh_lod_threshold = GameSettings.mesh_threshold(window.size.y)


func capture(enabled: bool) -> void:
	_pointer_holds.clear()
	_set_look(enabled)


func _set_look(enabled: bool) -> void:
	looking = enabled
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if enabled else Input.MOUSE_MODE_VISIBLE


func hold_pointer(source: int, down: bool) -> void:
	if down:
		if _pointer_holds.is_empty():
			_resume_look = looking
			_set_look(false)
		_pointer_holds[source] = true
	elif _pointer_holds.erase(source) and _pointer_holds.is_empty():
		_set_look(_resume_look)


# A menu remembers the mode from before Alt. A later key-up cannot steal
# its cursor, even when the player opens and closes it in the same frame.
func release_for_menu() -> bool:
	var resume := looking if _pointer_holds.is_empty() else _resume_look
	capture(false)
	return resume


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_EXIT_TREE:
		capture(false)


func handle_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
		if _pointer_holds.is_empty():
			capture(not looking)
		else:
			_resume_look = not _resume_look
	if event is InputEventMouseMotion and looking and not event.screen_relative.is_zero_approx():
		_take_control()
		var turn := settings.look_delta(event.screen_relative)
		rotation.y -= turn.x
		rotation.x = clampf(rotation.x - turn.y, -1.15, 0.36)
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT and _pointer_holds.is_empty():
			capture(true)
		elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_take_control()
			_sync_length()
			if _bias != 0.:
				_target_length = spring_length
				_bias = 0.
			_wheel = true
			var idle := _zoom.value == _target_length
			_target_length = clampf(_target_length + settings.zoom_delta(event.button_index), MIN_LENGTH, MAX_LENGTH)
			# Give immediate feedback even before the next tick. A burst of
			# wheel events accumulates a target, never a burst of steps.
			if idle:
				_zoom_step(minf(get_physics_process_delta_time(), 1. / 120.))


func _take_control() -> void:
	if _shot == Shot.MANUAL:
		return
	# Rebase on the image actually shown, including any residual turn
	# after boarding. No angular velocity survives a mouse event.
	basis = basis * _camera.basis
	_camera.basis = Basis.IDENTITY
	_shot = Shot.MANUAL
	_zoom.snap(spring_length)
	_target_length = _view_start.z
	_bias = spring_length - _target_length if _mode != Mode.GROUND else 0.


func _sync_length() -> void:
	# Tools and preview callers may write the native arm directly.
	if not is_equal_approx(spring_length, _zoom.value):
		_take_control()
		spring_length = clampf(spring_length, MIN_LENGTH, MAX_LENGTH)
		_target_length = spring_length
		_bias = 0.
		_zoom.snap(spring_length)
		_previous_length = spring_length


func _zoom_step(delta: float) -> void:
	var goal := clampf(_target_length + _bias, MIN_LENGTH, MAX_LENGTH)
	var length := _zoom.advance(goal, 18. if _wheel else 6.5, delta, 4.2 if _wheel else 2.1)
	spring_length = clampf(length, MIN_LENGTH, MAX_LENGTH)
	if length < MIN_LENGTH or length > MAX_LENGTH:
		_zoom.snap(spring_length)


func reset() -> void:
	_shot = Shot.MANUAL
	transform = _initial_transform
	spring_length = initial_length
	_target_length = initial_length
	_zoom.snap(initial_length)
	_mode = Mode.GROUND
	_wheel = false
	_bias = 0.
	_previous_length = initial_length
	_aperture.snap(0.)
	_camera.fov = _lens
	_camera.transform = Transform3D(Basis.IDENTITY, Vector3.BACK * initial_length)
	_reset_follow()


func _reset_follow() -> void:
	_body_y = global_position.y - position.y
	_steps.snap(0.)
	_eye.snap(_initial_transform.origin.y)
	position.y = _eye.value
	_previous_height = position.y
	_boom.snap(spring_length)
	_recovering = false
	_hold = 0.
	_tightest = INF
	_last_eye = Vector3.INF
	_restore_opacity()
	_fade = 0.


func cut() -> void:
	# Player discards its previous body sample on a door guide, mode or
	# outfit change. Only a real warp invalidates clearance and step lag.
	if _last_eye.is_finite() and global_position.distance_to(_last_eye) > TELEPORT:
		_reset_follow()
	# A skipped body sample is not a velocity for the prediction.
	_last_eye = Vector3.INF
	_previous_height = position.y
	# A model, bike or book may have been added or reparented.
	_restore_opacity()


func frame_activity() -> void:
	_sync_length()
	if _shot != Shot.RETURN:
		_view_start = Vector3(rotation.x, rotation.y, _target_length)
	_pitch.snap(rotation.x)
	_yaw.snap(rotation.y)
	_previous_angles = Vector2(rotation.x, rotation.y)
	_mount = 0.
	_approach = 0.
	_shot = Shot.START


func _compose(activity: ActivityController, delta: float) -> void:
	var ride := activity.riding
	if _shot == Shot.START:
		if activity.mode == Mode.BIKE:
			# The frame swings by up to PI in its rack. Lock the final
			# aisle once, never chase the animated frame or subsequent steering.
			var bike := ride.bike
			_bike_heading = bike.parked_transform().basis.get_euler().y + (1.75 if bike.stationary else PI)
			_shot = Shot.BIKE
		else:
			_shot = Shot.FURNITURE
	if _shot in [Shot.FURNITURE, Shot.RETURN]:
		# E can cancel a blocked return while the player is still seated.
		var seated := activity.mode == Mode.FURNITURE and not activity.furniture.returning()
		_shot = Shot.FURNITURE if seated else Shot.RETURN
	if _shot == Shot.BIKE:
		if activity.mode != Mode.BIKE or ride.mount < _mount:
			# A cancelled approach returns to its starting bearing. A quick
			# dismount after engaging the pedals keeps the aisle bearing.
			if _mount == 1.:
				_view_start.y = _bike_heading
			_shot = Shot.RETURN
		_mount = ride.mount
	var target := _view_start
	if _shot == Shot.FURNITURE:
		target = activity.furniture.view()
	elif _shot == Shot.BIKE:
		target.y = _bike_heading
	var bike_shot := _shot == Shot.BIKE
	_previous_angles = Vector2(_pitch.value, _yaw.value)
	var goal := _yaw.value + angle_difference(_yaw.value, target.y)
	var rate := SEAT_RATE if _shot == Shot.FURNITURE else RETURN_RATE
	# Lead a seated turn with the dolly and pitch. Clear nearby chair
	# backs before sweeping the long end of the arm sideways.
	_approach += delta
	if _shot != Shot.FURNITURE or _approach > .20:
		_yaw.advance(goal, 9. if bike_shot else 6.5, delta, BIKE_RATE if bike_shot else rate)
	_pitch.advance(target.x, 6.5, delta, deg_to_rad(34.))
	_target_length = target.z
	_target_axis = Basis.from_euler(Vector3(target.x, target.y, 0.)).z
	# W must point down the aisle as soon as the pedals engage. Only
	# the display continues to turn until it catches the steering axis.
	var steering := bike_shot and ride.mounted()
	var heading := lerpf(_view_start.y, goal, ride.mount) if bike_shot else _yaw.value
	rotation = Vector3(_pitch.value, heading, 0.)
	_apply_angles(1.)
	var returning := _shot == Shot.RETURN and activity.mode != Mode.FURNITURE
	if (returning or steering) and _yaw.value == goal and _pitch.value == target.x \
			and (steering or is_equal_approx(spring_length, target.z)):
		_shot = Shot.MANUAL
		_camera.basis = Basis.IDENTITY


func update_view(delta: float, stair: float, activity: ActivityController, body_size: float, speed := 0.0) -> void:
	_previous_height = position.y
	_previous_length = spring_length
	_sync_length()
	if _shot != Shot.MANUAL:
		_compose(activity, delta)

	var height := _initial_transform.origin.y
	var body_y := global_position.y - position.y
	var bias := 0.
	var aperture := 0.
	match activity.mode:
		Mode.GROUND:
			# Keep the ladder eye height beside the landing's rear rail.
			# Lowering the probe here would push the camera into the player.
			if activity.target.get("action") == "ladder_middle":
				height += .14
			aperture = 4. * smoothstep(Travel.POWER_START, Travel.MAX_RUN_SPEED, speed)
		Mode.BIKE:
			height += .10
			bias = -.65
			var ride := activity.riding
			if ride.mounted() and not ride.bike.stationary:
				aperture = 3. * smoothstep(3., 8., ride.speed) + smoothstep(8., 14.5, ride.speed)
		Mode.WALL, Mode.LADDER:
			height += .14
			bias = .24
		Mode.SWIM:
			height = 1.56 * body_size
			bias = -.56
			stair = body_y - _body_y
		Mode.FURNITURE:
			var place := activity.furniture.spot
			# Keep the probe above the backrest until the approach ends.
			var lowering: bool = place.kind == "rest" or (place.kind != "read" and activity.furniture.seating.bend > 0.)
			if lowering and not activity.furniture.returning():
				height = place.point.y - place.floor + .41
				if place.kind != "rest":
					height = maxf(height, 1.0)
	_body_y = body_y
	if _mode != activity.mode:
		_mode = activity.mode
		_bias = bias
		_wheel = false
	_zoom_step(delta)
	_camera.fov = _lens + _aperture.advance(aperture, 6. if aperture > _aperture.value else 5., delta)
	# Separate short tread impulses from the slower change in composition.
	# A jump supplies no stair delta, so takeoff remains synchronous.
	_steps.value -= stair
	var rate := lerpf(17., 26., smoothstep(.18, .42, absf(_steps.value)))
	if activity.mode == Mode.SWIM:
		rate = 8.
	position.y = _eye.advance(height, 7., delta) + _steps.advance(0., rate, delta)


func _apply_angles(fraction: float) -> void:
	var angles := _previous_angles.lerp(Vector2(_pitch.value, _yaw.value), fraction)
	_camera.basis = basis.inverse() * Basis.from_euler(Vector3(angles.x, angles.y, 0.))


# The native arm tests the physics pose. The displayed pivot, zoom and
# orientation can all differ, even on a frame without a physics step.
func present(offset: Vector3, fraction: float, delta: float, facing: Node3D) -> void:
	if _shot != Shot.MANUAL:
		_apply_angles(fraction)
	var axis := _camera.global_basis.z
	var eye := global_position + offset
	eye.y += (_previous_height - position.y) * (1. - fraction)
	var length := lerpf(_previous_length, spring_length, fraction)
	var shown := _clearance(eye, axis, length, delta)
	_camera.global_position = eye + axis * shown
	_fade_actor(facing, shown, delta)


func _safe(eye: Vector3, axis: Vector3, length: float) -> float:
	_sweep.transform = Transform3D(Basis.IDENTITY, eye)
	_sweep.motion = Vector3.ZERO
	var space := get_world_3d().direct_space_state
	# cast_motion alone ignores a shape already overlapping at the origin.
	if not space.intersect_shape(_sweep, 1).is_empty():
		return 0.
	_sweep.motion = axis * (length + margin)
	var hit := space.cast_motion(_sweep)[0]
	return maxf(0., hit * (length + margin) - margin) if hit < 1. else length


func _predict(eye: Vector3, axis: Vector3, length: float, delta: float) -> float:
	if not _last_eye.is_finite() or delta <= 0.:
		return length
	var travel := ((eye - _last_eye) * (.26 / delta)).limit_length(.85)
	# Do not extrapolate the pivot through a wall directly in front.
	travel = travel.slide(axis.slide(Vector3.UP).normalized())
	var turn := ((axis - _last_axis) * (.26 / delta)).limit_length(.46)
	if _shot != Shot.MANUAL:
		turn = turn.limit_length(_target_axis.distance_to(axis))
		# A seat path can stop or reverse partway around a chair.
		if _shot != Shot.BIKE:
			travel = Vector3.ZERO
	if travel.length_squared() + turn.length_squared() <= .0001:
		return length
	var predicted := _safe(eye + travel, (axis + turn).normalized(), length)
	if _shot != Shot.MANUAL and turn.length_squared() > .01:
		# Check the middle of a fast arc and reserve room for corners.
		predicted = minf(predicted, _safe(eye, (axis + turn * .5).normalized(), length))
		if predicted < length:
			predicted = maxf(0., predicted - .38 * smoothstep(.10, .32, turn.length()))
	return predicted


func _clearance(eye: Vector3, axis: Vector3, length: float, delta: float) -> float:
	_sweep.collision_mask = collision_mask
	var safe := _safe(eye, axis, length)
	var ahead := minf(safe, _predict(eye, axis, length, delta))
	_last_eye = eye
	_last_axis = axis
	_hold = maxf(0., _hold - delta)
	if _hold <= 0.:
		_tightest = INF
	if ahead < length and ahead <= _tightest:
		_tightest = ahead
		_hold = .09
	var goal := minf(_tightest, length)
	if goal < length and goal <= _boom.value:
		_recovering = true
		_boom.advance(goal, 30., delta, 4.2 if _shot != Shot.MANUAL or _mode == Mode.SWIM else 6.)
	elif _recovering:
		_boom.advance(goal, 7., delta, 3.6)
	else:
		_boom.snap(length)
	# A new occluder can appear faster than any comfortable easing.
	# Never show an unsafe sample, even for one frame.
	if _boom.value <= 0.:
		_boom.snap(0.)
	elif _boom.value >= safe:
		# Keep building speed during a simultaneous dolly. A real
		# contact must stop the spring before it crosses the pivot.
		if safe == length and goal < length:
			_boom.value = length
		else:
			_boom.snap(safe)
			_recovering = safe < length
	return _boom.value


func _fade_actor(facing: Node3D, length: float, delta: float) -> void:
	var fade := 1. - smoothstep(.32, .74, length)
	_fade = move_toward(_fade, fade, delta * (10. if fade > _fade else 6.))
	if _fade == 0.:
		if not _opacity.is_empty():
			_restore_opacity()
		if not facing.visible:
			facing.show()
		return
	if _opacity.is_empty():
		for part: GeometryInstance3D in facing.find_children("*", "GeometryInstance3D", true, false):
			_opacity[part] = part.transparency
	for part in _opacity:
		if is_instance_valid(part):
			part.transparency = lerpf(_opacity[part], 1., _fade) if facing.is_ancestor_of(part) else _opacity[part]
	if _fade == 1.:
		facing.hide()
	elif length > .43:
		facing.show()


func _restore_opacity() -> void:
	for part in _opacity:
		if is_instance_valid(part):
			part.transparency = _opacity[part]
	_opacity.clear()
