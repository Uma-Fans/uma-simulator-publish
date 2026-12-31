# Run with --headless --fixed-fps 60. Travel continuously from the spawn point.
extends "res://tools/walk/walk_driver.gd"

const ActivityController := preload("res://game/main/activities/activity_controller.gd")

# World X and Z. The controller finds the floor at every point.
const WEST_1 := [
	Vector2(0, -68.5), Vector2(0, 22.42), Vector2(-29, 22.42), Vector2(-29, 44),
	Vector2(-46.44, 44), Vector2(-46.44, 42.16), Vector2(-53.615, 42.16),
	Vector2(-53.615, 51.726), Vector2(-57.5, 51.726), Vector2(-57.5, 55.454),
	Vector2(-56.89, 55.454),
]
const READING_ROOM := [
	Vector2(0, -78), Vector2(-6.22, -84), Vector2(-6.22, -90), Vector2(0, -98),
	Vector2(0, -119), Vector2(-31.686, -119), Vector2(-31.686, -127.056),
	Vector2(-32.27, -127.056), Vector2(-31.82, -127.056),
]
const WEST_DINING := [
	Vector2(-2.1, -67), Vector2(-10, -67), Vector2(-12.97, -65.37),
	Vector2(-13.95, -64.27), Vector2(-45.14, -63), Vector2(-51, -62.96),
	Vector2(-51, -50.3), Vector2(-53.687, -50.3), Vector2(-53.687, -51.645),
]


func _run() -> void:
	_start_game()
	await _ticks(6)
	await _visit(WEST_1, "rest", Vector3(-55.897, 1.07, 55.454))
	await _visit(READING_ROOM, "read", Vector3(-31.02642, 1.114047, -127.039))
	await _visit(WEST_DINING, "eat", Vector3(-53.672, .626, -52.395))
	print("Courtyard access %d/%d checks passed" % [checks - failed, checks])
	quit(1 if failed else 0)


func _visit(route: Array, kind: String, contact: Vector3) -> void:
	_tap(KEY_R)
	await _ticks(6)
	for waypoint: Vector2 in route:
		await _travel(waypoint)
		var reached := _position().distance_to(waypoint) < .2
		_check(reached, "%s blocked at %s on the way to %s" % [kind, player.position, waypoint])
		if not reached:
			return
	var start := player.position
	var action: ActivityController = player.activity
	var place := action.nearby()
	_check(place.get("kind") == kind, "expected %s at %s" % [kind, start])
	if place.get("kind") != kind:
		return
	_check(place.get("slot") == action.target.get("slot") and not action.prompt().is_empty(), "visible prompt selects " + kind)
	_tap(KEY_E)
	await _ticks(1)
	var ticks := ceili(action.furniture.duration * Engine.physics_ticks_per_second) + 5
	var meal_ticks := ceili(action.furniture.props.DURATION * Engine.physics_ticks_per_second) + 12 if kind == "eat" else 0
	await _ticks(ticks + meal_ticks)
	var active := action.mode == ActivityController.Mode.FURNITURE and action.furniture.weight == 1.0
	_check(active, "enter " + kind)
	if not active:
		return
	var point: Vector3 = action.furniture.spot.point
	_check(point.distance_to(contact) < .02, "selected %s at %s instead of %s" % [kind, point, contact])
	if kind == "eat":
		_check(action.furniture.finished and place.tray.visible and place.tray.get_meta("eaten", false), "finished the meal")
	if kind == "read":
		_check(place.get("shelf", false) and action.furniture.reading.book.visible and not place.book.available(), "picked a book from the shelf")
	_tap(KEY_E)
	await _ticks(ticks)
	_check(action.mode == ActivityController.Mode.GROUND and player.is_on_floor(), "exit " + kind)
	_near(start, "return to aisle after " + kind)
	if kind == "read":
		_check(place.book.available(), "original book available on its shelf again")


func _position() -> Vector2:
	return Vector2(player.position.x, player.position.z)


func _travel(target: Vector2) -> void:
	var offset := target - _position()
	var heading := atan2(-offset.x, -offset.y)
	var mouse := InputEventMouseMotion.new()
	mouse.screen_relative = Vector2(angle_difference(heading, player.orbit.rotation.y) / player.orbit.settings.radians_per_pixel(), 0)
	mouse.relative = mouse.screen_relative
	Input.parse_input_event(mouse)
	Input.flush_buffered_events()
	# Walk the final short steps to give the character time to turn to the shelf.
	var run := offset.length() >= 1.0
	var speed := 6.0 if run else 2.0
	var ticks := ceili(offset.length() * Engine.physics_ticks_per_second / speed) + 28
	_key(KEY_W, true)
	if run:
		_key(KEY_SHIFT, true)
	for tick in ticks:
		await physics_frame
		if _position().distance_to(target) < .075:
			break
	_key(KEY_SHIFT, false)
	_key(KEY_W, false)
	await _ticks(3)
