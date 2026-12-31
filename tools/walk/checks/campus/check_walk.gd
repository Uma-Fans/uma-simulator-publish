# Run with --headless --fixed-fps 60. Exercise the main scene and real input map.
extends "res://tools/walk/walk_driver.gd"


func _run() -> void:
	var game := _start_game()
	await _ticks(8)
	_check(player.is_on_floor(), "spawn is on the courtyard paving")
	_check(player.roster.size() > 0, "local roster loaded")
	if player.roster.is_empty():
		quit(1)
		return

	var guide: Control = game.get_node("HUD/Guide")
	_tap(KEY_H)
	_check(not guide.visible, "hide controls")
	_tap(KEY_H)
	_check(guide.visible, "show controls")
	var start := player.position
	_tap(KEY_G)
	_check(guide.destination == 0, "show cycle shelter bearing")
	_tap(KEY_G, true)
	_check(guide.destination == -1 and player.position == start, "hide guide without moving")
	for pair in [[KEY_W, Vector3.FORWARD], [KEY_A, Vector3.LEFT], [KEY_S, Vector3.BACK], [KEY_D, Vector3.RIGHT]]:
		await _walk(start, [pair[0]], 60)
		_near(start + 2.0 * pair[1], "one second of " + OS.get_keycode_string(pair[0]))
	await _walk(start, [KEY_W, KEY_D], 60)
	_near(start + Vector3(1, 0, -1).normalized() * 2.0, "diagonal speed")
	var stopped := player.position
	await _ticks(20)
	_near(stopped, "releasing movement stops the body")
	await _walk(start, [KEY_SHIFT, KEY_W], 60)
	_near(start + 6.0 * Vector3.FORWARD, "run speed")

	var drag := InputEventMouseMotion.new()
	drag.button_mask = 0
	drag.screen_relative = Vector2((PI / 2) / player.orbit.settings.radians_per_pixel(), 0)
	drag.relative = drag.screen_relative
	Input.parse_input_event(drag)
	Input.flush_buffered_events()
	await _walk(start, [KEY_W], 60)
	_near(start + Vector3.RIGHT * 2.0, "camera-relative W after a quarter turn")
	_tap(KEY_ESCAPE)
	var yaw: float = player.orbit.rotation.y
	Input.parse_input_event(drag)
	Input.flush_buffered_events()
	_check(not player.orbit.looking and is_equal_approx(yaw, player.orbit.rotation.y), "Escape frees the cursor")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	Input.parse_input_event(click)
	Input.flush_buffered_events()
	_check(player.orbit.looking, "click restores free look")
	var zoom := InputEventMouseButton.new()
	zoom.button_index = MOUSE_BUTTON_WHEEL_UP
	zoom.pressed = true
	Input.parse_input_event(zoom)
	Input.flush_buffered_events()
	_check(player.orbit.spring_length < player.orbit.initial_length, "zoom in")
	_tap(KEY_R)
	await _ticks(8)
	_near(start, "reset position")
	_check(is_zero_approx(player.orbit.rotation.y) and player.orbit.spring_length == player.orbit.initial_length,
			"reset camera")

	var labels := {}
	var first: String = player.model.name
	for i in player.roster.size():
		var slug: String = player.roster[i]
		_check(player.model.name == slug, "selected " + slug)
		var title: String = guide.character
		_check(not title.is_empty() and not labels.has(title), "distinct HUD name for " + slug)
		labels[title] = slug
		var rig: Skeleton3D = player.model.find_children("*", "Skeleton3D", true, false)[0]
		var thigh := rig.find_bone("Thigh_L")
		var idle := rig.get_bone_pose_rotation(thigh)
		await _walk(start, [KEY_W], 20)
		_check(player.position.z < start.z - 0.6 and idle.angle_to(rig.get_bone_pose_rotation(thigh)) > 0.001,
				slug + " walks and animates")
		var here := player.position
		_tap(KEY_TAB)
		await _ticks(12)
		_near(here, "switch keeps position")
	_check(player.model.name == first, "Tab wraps the roster")
	_tap(KEY_TAB, true)
	_check(player.model.name == player.roster[-1], "Shift+Tab wraps backwards")

	await _walk(Vector3(0, 0.06, -78), [KEY_SHIFT, KEY_W], 100)
	_near(Vector3(0, 0.04, -82.15), "fountain blocks movement")
	await _walk(Vector3(0, 0.06, 4), [KEY_SHIFT, KEY_W], 760)
	_near(Vector3(0, 0.04, -72), "gate to court")
	await _walk(Vector3(0, 0.08, -96), [KEY_SHIFT, KEY_W], 224)
	_near(Vector3(0, 0.12, -118.4), "school entrance")
	await _walk(Vector3(-1.4, 0.17, -120), [KEY_W], 218)
	_near(Vector3(-1.4, 2.395, -126.9), "stair ascent", 0.24)
	await _walk(Vector3(-1.4, 2.45, -126.4), [KEY_S], 210)
	_near(Vector3(-1.4, 0.10, -119.4), "stair descent", 0.24)
	await _walk(Vector3(78, 0.09, -189), [KEY_SHIFT, KEY_W], 550)
	_near(Vector3(78, 0.05, -244), "track crossing")
	print("特雷森模拟器  %d/%d 项检查通过，%d 个角色" % [checks - failed, checks, player.roster.size()])
	quit(1 if failed else 0)
