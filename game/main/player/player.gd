extends CharacterBody3D

signal character_changed(display_name: String, index: int, count: int)
signal appearance_changed(slug: String, style_id: String)
signal wardrobe_availability_changed
signal wardrobe_requested
signal outfit_feedback(message_key: String)
signal movement_changed(metres_per_second: float)

const I18n := preload("res://game/main/i18n/i18n.gd")
const ActivityController := preload("res://game/main/activities/activity_controller.gd")
const PracticeRig := preload("res://game/main/player/practice_rig.gd")
const CharacterRoster := preload("res://game/main/player/character_roster.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Ground := preload("res://game/main/player/ground.gd")
const OrbitCamera := preload("res://game/main/player/orbit_camera.gd")
const Practice := preload("res://game/main/activities/practice.gd")
const StrideSpeed := preload("res://game/main/player/stride_speed.gd")

const Wardrobe := preload("res://game/main/player/wardrobe.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")

const Mode := ActivityController.Mode
const Command := ActivityController.Command

@onready var orbit: OrbitCamera = $Orbit
@onready var facing: Node3D = $Facing
@onready var spawn := global_position
@onready var initial_facing := facing.transform

var career_locked := false
var defer_initial_model := false
var wardrobe_locked := false:
	set(value):
		if wardrobe_locked != value:
			wardrobe_locked = value
			wardrobe_availability_changed.emit()
var outfit_pending := false
var _request_id := 0
var _decode_id := 0
var _dress_task := -1
var _decoding: Wardrobe.Prepared
var _requested := ""
var _save_choice := false
var _in_pool := false
var roster: PackedStringArray
var selected := 0
var model: Node3D
var _practice_slug := ""
var wardrobe := Wardrobe.new()
var gait := Gait.new()
var ground := Ground.new()
@onready var activity := ActivityController.new(self, facing, gait, ground)
@onready var practice: Practice = $"../Practice"
var _stride := StrideSpeed.new()
var _pending := Command.NONE
var _previous := Vector3.ZERO
var _current := Vector3.ZERO
var _visual_offset := Vector3.ZERO
var _guided := false
var _last_mode := Mode.GROUND


func _ready() -> void:
	activity.bind($"../Campus".get_child(0), $"../Doors", practice)
	activity.track_selected.connect(_prepare_trial)
	if get_parent() == get_tree().current_scene and get_parent().scene_file_path == "res://game/main/academy.tscn":
		wardrobe.read_preferences()
	roster = CharacterRoster.discover()
	var start := roster.find("hishi-akebono") if "--hishi-wardrobe" in OS.get_cmdline_user_args() else -1
	if defer_initial_model:
		# The book installs the selected trainee in this same ready pass.
		# Remember the free-roam slot without decoding a second model first.
		selected = -1 if roster.is_empty() else maxi(0, start)
		return
	if roster.is_empty():
		practice_model(0, "")
		return
	select_character(maxi(0, start))
	if start >= 0 and selected == start:
		for i in wardrobe.choices.size():
			if wardrobe.choices[i].ends_with("/1028_1028-90.glb"):
				_queue_outfit(wardrobe.style_at(i), false)
				break


func select_character(index: int) -> void:
	var next_index := wrapi(index, 0, roster.size())
	var slug := roster[next_index]
	_cancel_outfit()
	_in_pool = false
	wardrobe.select(slug)
	var preferred := wardrobe.effective
	# There is no active pose to preserve when entering the world. Avoid
	# holding both the base GLB and a queued outfit behind the career menu.
	var dressed := not model and not preferred.is_empty() and Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL
	var next_model := wardrobe.variant(wardrobe.index) if dressed else null
	if not next_model:
		wardrobe.index = 0
		next_model = CharacterRoster.instantiate_in_world(slug)
	if not next_model:
		practice_model(0, slug)
		return
	_set_model(next_model, next_index)
	if dressed and wardrobe.index == 0:
		outfit_feedback.emit("campus.wardrobe.unavailable")
	elif not dressed and not preferred.is_empty():
		_queue_outfit(preferred, false)
	character_changed.emit(CharacterRoster.display_name(slug), selected + 1, roster.size())


func display_name() -> String:
	if selected >= 0:
		return CharacterRoster.display_name(roster[selected])
	var title := CharacterRoster.display_name(_practice_slug) if _practice_slug else I18n.t("campus.practice_runner")
	return title + "  ·  " + I18n.t("campus.rig")


func practice_model(id: int, slug: String) -> void:
	_practice_slug = slug
	_cancel_outfit()
	wardrobe.select("")
	_set_model(PracticeRig.new().build(id), -1)
	character_changed.emit(display_name(), 0, 0)


func _set_model(next_model: Node3D, next_index: int) -> void:
	_reset_view()
	if model:
		model.hide()
		model.queue_free()
	selected = next_index
	model = next_model
	facing.add_child(model)
	gait.bind(model, roster[next_index] if next_index >= 0 else "")
	if activity.mode == Mode.BIKE:
		activity.riding.bike.scale = Vector3.ONE * gait.pose.size


func _exit_tree() -> void:
	if _dress_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_dress_task)
		_dress_task = -1


func rescan_outfits() -> void:
	if selected < 0:
		return
	var previous := wardrobe.effective
	_cancel_outfit()
	wardrobe.rescan()
	var slug := roster[selected]
	var style := wardrobe.resolve(slug)
	if _in_pool and wardrobe.auto_swim and wardrobe.find_style(Wardrobe.SWIMSUIT) > 0:
		style = Wardrobe.SWIMSUIT
		wardrobe.activity_override = style
	else:
		wardrobe.activity_override = ""
	if previous != style or style != wardrobe.effective:
		_queue_outfit(style, false, true)
	appearance_changed.emit(slug, wardrobe.effective)


func cycle_outfit(step: int) -> void:
	if not model or selected < 0 or wardrobe_locked:
		return
	if wardrobe.choices.size() < 2:
		outfit_feedback.emit("campus.wardrobe.only")
		return
	var current := wardrobe.find_style(_requested) if outfit_pending else wardrobe.index
	request_outfit(wardrobe.style_at(wrapi(current + step, 0, wardrobe.choices.size())))


func request_outfit(style: String) -> void:
	if selected < 0 or wardrobe_locked or wardrobe.find_style(style) < 0:
		return
	# An explicit change in water takes precedence for the rest of this visit.
	wardrobe.activity_override = ""
	_queue_outfit(style, true)


# A gallery can stay open while campus physics is suspended. Publish the
# validated preview to portraits now and defer only the world-model swap.
func apply_preview(slug: String, style: String) -> Error:
	if wardrobe_locked:
		return ERR_BUSY
	var current := selected >= 0 and roster[selected] == slug
	if current and process_mode != Node.PROCESS_MODE_DISABLED:
		request_outfit(style)
		return OK
	var result := wardrobe.set_preferred(slug, style)
	if result == OK:
		if current:
			wardrobe.activity_override = ""
			_queue_outfit(style, false)
		appearance_changed.emit(slug, style)
	return result


func _cancel_outfit() -> void:
	_request_id += 1
	outfit_pending = false


func _queue_outfit(style: String, save: bool, force := false) -> void:
	_cancel_outfit()
	if not force and wardrobe.effective == style:
		if save and wardrobe.choices.size() > 1:
			_commit_choice(style)
			appearance_changed.emit(roster[selected], style)
		return
	_requested = style
	_save_choice = save
	outfit_pending = true
	if _dress_task == -1:
		_start_decode()
	if save and not _safe_to_dress():
		outfit_feedback.emit("campus.wardrobe.wait")


func _start_decode() -> void:
	_decode_id = _request_id
	_decoding = wardrobe.prepare(roster[selected], _requested)
	_dress_task = WorkerThreadPool.add_task(_decoding.decode)


func _safe_to_dress() -> bool:
	if activity.mode == Mode.SWIM:
		return activity.pool.swimming()
	return activity.mode == Mode.GROUND and not ground.airborne and is_on_floor() \
			and gait.pose.mix <= 0.0 and gait.gesture.kind == Gait.Gesture.Kind.NONE


func _commit_choice(style: String) -> void:
	var result := wardrobe.set_preferred(roster[selected], style)
	if result != OK:
		outfit_feedback.emit("campus.wardrobe.unsaved")
	else:
		outfit_feedback.emit("")


# Keep one importer in flight. A newer input invalidates the result even if the
# player has already switched away from, and back to, the same character.
func _poll_outfit() -> void:
	if wardrobe_locked and outfit_pending:
		_cancel_outfit()
	if not wardrobe_locked and selected >= 0 and _in_pool != (activity.mode == Mode.SWIM):
		_in_pool = activity.mode == Mode.SWIM
		if _in_pool and wardrobe.auto_swim and wardrobe.find_style(Wardrobe.SWIMSUIT) > 0 \
				and not (outfit_pending and _save_choice):
			wardrobe.activity_override = Wardrobe.SWIMSUIT
			_queue_outfit(wardrobe.activity_override, false)
		elif not _in_pool and not wardrobe.activity_override.is_empty():
			wardrobe.activity_override = ""
			_queue_outfit(wardrobe.resolve(roster[selected]), false)
	if _dress_task == -1 or not WorkerThreadPool.is_task_completed(_dress_task):
		return
	if _decode_id == _request_id and not _safe_to_dress():
		return
	WorkerThreadPool.wait_for_task_completion(_dress_task)
	_dress_task = -1
	var ready := _decoding
	_decoding = null
	if not outfit_pending:
		return
	if _decode_id != _request_id:
		_start_decode()
		return
	outfit_pending = false
	var replacement := ready.instantiate(true)
	if not replacement:
		wardrobe.activity_override = ""
		outfit_feedback.emit("campus.wardrobe.unavailable")
		return
	wardrobe.index = wardrobe.find_style(ready.style)
	_set_model(replacement, selected)
	if _save_choice:
		_commit_choice(ready.style)
	# Existing listeners include the campus key light. Only appearance_changed
	# carries style identity. No profile, trainee or race data are mutated.
	character_changed.emit(CharacterRoster.display_name(ready.slug), selected + 1, roster.size())
	appearance_changed.emit(ready.slug, ready.style)


func use_target() -> void:
	if model:
		_pending = Command.USE


func _unhandled_input(event: InputEvent) -> void:
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	orbit.handle_input(event)
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_J:
				if event.ctrl_pressed or event.meta_pressed:
					if not wardrobe_locked and selected >= 0:
						wardrobe_requested.emit()
				else:
					cycle_outfit(-1 if event.shift_pressed else 1)
			KEY_0:
				request_outfit("")
			KEY_SPACE:
				if activity.mode == Mode.GROUND:
					ground.jump()
				elif activity.mode in [Mode.WALL, Mode.LADDER]:
					_pending = Command.USE
			KEY_E:
				use_target()
			KEY_C:
				if model and activity.mode in [Mode.WALL, Mode.LADDER, Mode.GROUND]:
					_pending = Command.CLIMB


func reset_position() -> void:
	orbit.reset()
	activity.reset()
	_stop_ground_motion()
	_pending = Command.NONE
	gait.reset()
	global_position = spawn
	velocity = Vector3.ZERO
	_reset_view()
	facing.transform = initial_facing
	reset_physics_interpolation()


func _stop_ground_motion() -> void:
	gait.turn.reset()
	practice.trial = Practice.Trial.OFF
	_stride.reset()
	ground.reset()


func _prepare_trial() -> void:
	practice.trial = Practice.Trial.READY
	orbit.rotation.y = -PI * 0.5
	facing.rotation.y = PI * 0.5


func _interact() -> void:
	var on_foot := activity.mode == Mode.GROUND
	activity.request(_pending)
	_pending = Command.NONE
	if on_foot and activity.mode in [Mode.FURNITURE, Mode.BIKE]:
		orbit.frame_activity()
	if activity.mode != Mode.GROUND:
		_stop_ground_motion()


# Facing also provides the interaction axes. Restore its authored offset
# before physics reads it, leaving the collision body at the real position.
func _restore_facing() -> void:
	if _visual_offset != Vector3.ZERO:
		facing.position -= _visual_offset
		_visual_offset = Vector3.ZERO


func _reset_view() -> void:
	_restore_facing()
	_previous = global_position
	_current = _previous
	orbit.cut()


func _process(delta: float) -> void:
	if not global_position.is_equal_approx(_current):
		_reset_view()
	var fraction := Engine.get_physics_interpolation_fraction()
	var offset := (_previous - _current) * (1. - fraction)
	var local := global_basis.inverse() * offset
	facing.position += local - _visual_offset
	_visual_offset = local
	orbit.present(offset, fraction, delta, facing)


func _physics_process(delta: float) -> void:
	_restore_facing()
	if not global_position.is_equal_approx(_current):
		_reset_view()
	_poll_outfit()
	if _pending != Command.NONE:
		_interact()
	var typing := get_viewport().gui_get_focus_owner() is LineEdit
	var stick := Vector2.ZERO if typing else Input.get_vector("walk_left", "walk_right", "walk_forward", "walk_back")
	var direction := Vector3(stick.x, 0, stick.y).rotated(Vector3.UP, orbit.rotation.y)
	var before := global_position
	var on_foot := activity.mode == Mode.GROUND
	var was_airborne := ground.airborne
	var old_heading := facing.rotation.y
	if on_foot:
		var accelerate := not typing and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		# Free look stays independent. Holding the accelerator at rest
		# lets the player step around to face the view before moving off.
		var planted := direction.is_zero_approx() and not was_airborne and gait.speed < .08
		if planted and accelerate and orbit.looking:
			gait.turn.start(facing, orbit.rotation.y + PI)
		gait.turn.advance(facing, delta, planted)
		var motion := _stride.motion(direction, velocity, facing, delta, Input.is_key_pressed(KEY_SHIFT), accelerate)
		if activity.doors:
			motion = activity.doors.assist(self, motion, delta)
		ground.move(self, motion, delta, gait, true, accelerate and not direction.is_zero_approx())
	else:
		activity.tick(delta, stick, direction)
	var travel := global_position - before
	var distance := travel.slide(Vector3.UP).length()
	var stair := travel.y if on_foot and not ground.airborne and not was_airborne else 0.0
	if on_foot:
		var yaw_rate := angle_difference(old_heading, facing.rotation.y) / delta
		ground.animate(gait, delta, distance / delta, velocity.y, yaw_rate, stair / delta, activity.pool.rail_room())
		if model and activity.pool.inside(global_position) and velocity.y <= 0.0:
			# Finish the airborne sample before transferring it to the pool.
			activity.enter_water()
			_stop_ground_motion()
		else:
			practice.update(before, global_position, delta)
	elif activity.mode in [Mode.WALL, Mode.LADDER]:
		distance = travel.length()
	orbit.update_view(delta, stair, activity, gait.pose.size, distance / delta if on_foot else 0.0)
	var guided := activity.doors != null and activity.doors.guiding(self)
	if _last_mode != activity.mode or guided != _guided or travel.length_squared() > .25:
		_reset_view()
	_last_mode = activity.mode
	_guided = guided
	_previous = _current
	_current = global_position
	if model:
		activity.refresh_target(delta)
		movement_changed.emit(distance / delta)
	if global_position.y < -4.0:
		reset_position()
