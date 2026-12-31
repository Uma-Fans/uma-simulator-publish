# Shared input and assertions for campus checks, movement playback and film capture.
@abstract
extends SceneTree

var player: CharacterBody3D
var failed := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


@abstract func _run() -> void


func _start_game() -> Node:
	var game := (load("res://game/main/academy.tscn") as PackedScene).instantiate()
	root.add_child(game)
	player = game.get_node("Player")
	return game


func _walk(origin: Vector3, keys: Array, frames: int) -> void:
	player.position = origin
	player.velocity = Vector3.ZERO
	await _ticks(8)
	for key in keys:
		_key(key, true)
	await _ticks(frames)
	for key in keys:
		_key(key, false)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _tap(key: Key, shift := false) -> void:
	_key(key, true, shift)
	_key(key, false)


func _accelerate(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _key(key: Key, pressed: bool, shift := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	event.shift_pressed = shift
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _near(expected: Vector3, label: String, tolerance := 0.055) -> void:
	_check(player.position.distance_to(expected) < tolerance, "%s at %s, expected %s" % [label, player.position, expected])


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("FAIL ", label)
