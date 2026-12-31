## Fitting-room camera. Reuse the portrait lights and the gameplay samplers.
extends "res://game/main/ui/portraits/portrait_stage.gd"

const Swim := preload("res://game/main/activities/swimming/swim_pose.gd")
enum Motion { STAND, WALK, RUN, SWIM }

var _original: Node3D
var _outfit: Node3D
var _base_gait: Gait
var _motion := Motion.STAND
var _yaw := .23
var _compare := false


func _ready() -> void:
	super()
	size = Vector2i(800, 800)
	render_target_update_mode = UPDATE_WHEN_VISIBLE
	set_process(true)


func show_model(model: Node3D, slug: String, original: bool) -> void:
	add_child(model)
	var animator := Gait.new()
	animator.bind(model, slug)
	if original:
		_base_gait = animator
		_original = model
	else:
		if _outfit:
			_outfit.hide()
			_outfit.queue_free()
		_gait = animator
		_outfit = model
	_refresh()


func motion(value: Motion) -> void:
	_motion = value
	_refresh()


func compare(held: bool) -> void:
	_compare = held
	_refresh()


func rotate_model(distance: float) -> void:
	_yaw += distance * .011


func _refresh() -> void:
	if _original:
		_original.visible = _compare or not _outfit
	if _outfit:
		_outfit.visible = not _compare or not _original


func _process(delta: float) -> void:
	delta = minf(delta, .05)
	_time += delta
	var swimming := _motion == Motion.SWIM
	var view := _base_gait if _base_gait else _gait
	if not view:
		return
	_camera.size = (2.48 if swimming else 2.02) * view.pose.size
	_camera.position = Vector3(0, (1.19 if swimming else .875) * view.pose.size, 3.0)
	for actor: Node3D in [_original, _outfit]:
		if not actor:
			continue
		var animator := _base_gait if actor == _original else _gait
		actor.rotation.y = _yaw + (PI * .5 if swimming else 0.0)
		if swimming:
			animator.update(delta, .0, Swim.stroke.bind(Swim.phase_at(_time, _time * 2.1), _time, 1.0), 1.0)
		else:
			animator.update(delta, [0.0, 2.0, 6.0][_motion])


func has_outfit() -> bool:
	return is_instance_valid(_outfit)
