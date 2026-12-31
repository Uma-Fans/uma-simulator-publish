## Run with --headless --fixed-fps 120. Sample the displayed pose after all
## physics and idle callbacks, including frames with no physics step.
extends "res://tools/walk/walk_driver.gd"

const Settings := preload("res://game/main/settings/game_settings.gd")
const Journey := preload("res://game/main/ui/navigation/campus_journey.gd")

var tail := DisplaySample.new()


class DisplaySample extends Node:
	signal ready_to_measure

	func _process(_delta: float) -> void:
		ready_to_measure.emit()


func _run() -> void:
	var scene := _start_game()
	tail.process_priority = 9999
	root.add_child(tail)
	await _ticks(10)
	_detail(scene.get_node("Campus").get_child(0))
	_replan()
	await _orbit(Vector3(0, .11, -8), true)
	await _orbit(Vector3(5.8, .15, -113.2), false)
	await _orbit(Vector3(19, .14, -80.5), false)
	player.reset_position()
	_check(player.facing.position.is_zero_approx(), "Reset discards the previous pose")
	print("Campus turning %d/%d passed" % [checks - failed, checks])
	quit(int(failed > 0))


func _detail(campus: Node3D) -> void:
	var settings := Settings.new()
	settings.apply_campus(root)
	var rooms := 0
	var clocks := 0
	var small: Array[MeshInstance3D] = []
	for part in campus.get_children():
		if not part is MeshInstance3D or not part.mesh:
			continue
		var name: String = part.mesh.resource_name
		if name.ends_with("Classroom clock") or name.contains("gallery rooms"):
			var levels: Array = part.mesh.get("_surfaces")[0].get("lods", [])
			if levels.size() == 6:
				if name.ends_with("Classroom clock"):
					clocks += 1
				else:
					rooms += 1
		if part.visibility_range_end > 0:
			var bounds: AABB = part.global_transform * part.get_aabb()
			_check(bounds.get_longest_axis_size() <= 1. and part.visibility_range_end >= 120.,
					"Only distant, small decorations may fade on High")
			small.append(part)
	_check(rooms == 88 and clocks == 12, "Reduced surfaces survive book and clock edits")
	_check(not small.is_empty(), "Runtime detail index")
	for tier in [Settings.Quality.BALANCED, Settings.Quality.PERFORMANCE, Settings.Quality.HIGH]:
		settings.quality = tier
		settings.apply_campus(root)
		var wrong_range := 0
		for decoration in small:
			if decoration.visibility_range_end != [144., 92., 56.][tier] or \
					decoration.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF:
				wrong_range += 1
		_check(wrong_range == 0, "Small decoration range in " + Settings.PRESETS[tier])
		for spot in player.activity.furniture_index.spots:
			_check(spot.host.visibility_range_end == 0, "Interaction remains visible")


func _replan() -> void:
	var direct := Journey.new()
	var sliced := Journey.new()
	direct.bind(player)
	sliced.bind(player)
	var start := Vector3(-2.1, .04, -68.5)
	for i in 20:
		var p: Vector3 = Journey.Paths.PLACES.values()[i % Journey.Paths.PLACES.size()]
		sliced.follow(start, Vector2(p.x, p.z), true)
		if i % 2:
			sliced.clear()
			_check(sliced.points.is_empty() and not sliced.goal.is_finite(), "Cancel a pending route")
	for label in Journey.Paths.PLACES:
		var place: Vector3 = Journey.Paths.PLACES[label]
		var goal := Vector2(place.x, place.z)
		direct.follow(start, goal)
		for i in 200:
			sliced.follow(start, goal, true)
			if not sliced.points.is_empty():
				break
		_check(not sliced.points.is_empty() and sliced.goal == goal and sliced.points == direct.points
				and sliced.metres == direct.metres, "Sliced route matches steering to " + label)
		sliced.clear()


func _orbit(start: Vector3, flat: bool) -> void:
	player.reset_position()
	player.position = start
	var arm: SpringArm3D = player.orbit
	var camera := arm.get_node("Camera") as Camera3D
	await _ticks(16)
	_key(KEY_SHIFT, true)
	Input.action_press("walk_forward")
	var previous: Vector3 = player.facing.global_position
	var yaw := camera.global_rotation.y
	var length := 0.
	var shortest := INF
	var outward := 0.
	var step_error := 0.
	var turn_error := 0.
	var drift := 0.
	for i in 240:
		var event := InputEventMouseMotion.new()
		event.screen_relative.x = deg_to_rad(3.) / player.orbit.settings.radians_per_pixel() * (-1 if i < 120 else 1)
		event.relative = event.screen_relative
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await tail.ready_to_measure
		var pivot: Vector3 = player.facing.global_position
		var boom := camera.global_position - pivot - arm.position
		var angle := camera.global_rotation.y
		if i > 5:
			step_error = maxf(step_error, absf(previous.distance_to(pivot) - .05))
			turn_error = maxf(turn_error, absf(absf(rad_to_deg(angle_difference(yaw, angle))) - 3.))
			drift = maxf(drift, boom.cross(camera.global_basis.z).length())
			outward = maxf(outward, boom.length() - length)
			shortest = minf(shortest, boom.length())
		previous = pivot
		yaw = angle
		length = boom.length()
	Input.action_release("walk_forward")
	_key(KEY_SHIFT, false)
	print(start, " stride error ", step_error, " angle error ", turn_error, " max release ", outward)
	_check(turn_error < .1, "Mouse turn stays immediate")
	if flat:
		_check(step_error <= .002 and drift <= .002, "Actor and eye share the interpolated pivot")
	else:
		_check(shortest < 1. and outward <= .10, "Arm retracts on contact and recovers gradually")
