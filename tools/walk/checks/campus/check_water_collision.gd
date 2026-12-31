# Run with --headless --fixed-fps 60 on the actual playable scene.
extends "res://tools/walk/walk_driver.gd"

const ActivityController := preload("res://game/main/activities/activity_controller.gd")


func _run() -> void:
	_start_game()
	await _ticks(10)
	# Rays should reach solid geometry through water. The bridge and low
	# stone rim must retain their own collision, even directly above water.
	_floor(Vector3(0, 2, -82.55), 0.264, "fountain rim")
	_floor(Vector3(0, 2, -83.7), 0.054, "lower lining")
	_floor(Vector3(1.52, 2, -87), 0.504, "upper lining")
	_floor(Vector3(48, 1, -25.3), 0.008, "pond silt")
	_floor(Vector3(44.33, 2, -25.3), 0.76, "bridge")
	_floor(Vector3(139.5, 3, -49), 0.18, "pool tiles")
	_floor(Vector3(140, 3, -43), 1.661, "dry deck")
	await _fountain()
	await _walk(Vector3(49, .21, -23), [KEY_W], 77)
	_near(Vector3(49, .008, -25.567), "feet on pond bed")
	await _walk(Vector3(139.5, 1.74, -43.5), [KEY_W], 91)
	_check(player.activity.mode == ActivityController.Mode.SWIM and player.position.y < .6, "automatic swim")
	_tap(KEY_E)
	await _ticks(52)
	_check(player.activity.mode == ActivityController.Mode.GROUND and player.is_on_floor(), "back on dry deck")
	print("Water collision %d/%d checks passed" % [checks - failed, checks])
	quit(1 if failed else 0)


func _floor(at: Vector3, height: float, label: String) -> void:
	var ray := PhysicsRayQueryParameters3D.create(at, Vector3(at.x, -.1, at.z), 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not hit.is_empty() and absf(hit.position.y - height) < .005, label + " at " + str(hit.get("position")))


func _fountain() -> void:
	await _walk(Vector3(0, .06, -81), [KEY_SHIFT, KEY_W], 44)
	_near(Vector3(0, .043, -82.15), "stop outside fountain")
	_key(KEY_W, true)
	_tap(KEY_SPACE)
	await _ticks(51)
	_key(KEY_W, false)
	await _ticks(12)
	_check(player.is_on_floor() and absf(player.position.y - .054) < .01 and player.position.z < -83,
			"land in the lower basin at " + str(player.position))
	_key(KEY_W, true)
	await _ticks(72)
	_key(KEY_W, false)
	_check(player.position.z > -85 and player.position.z < -84.6, "raised inner wall at " + str(player.position))
	_key(KEY_S, true)
	await _ticks(68)
	_tap(KEY_SPACE)
	await _ticks(60)
	_key(KEY_S, false)
	_check(player.position.z > -82 and player.is_on_floor() and absf(player.position.y - .043) < .01,
			"jump back to the paving at " + str(player.position))
	var centre := Vector3(0, .06, -87)
	var approach := PI / 4
	player.orbit.rotation.y = approach + .25
	_accelerate(true)
	await _walk(centre + Vector3.BACK.rotated(Vector3.UP, approach) * 6.8, [KEY_W], 50)
	_accelerate(false)
	player.orbit.rotation.y = 0
	var radius := (player.position - centre).slide(Vector3.UP).length()
	_check(absf(radius - 4.85) < .04 and player.position.y < .1, "angled run along rim at " + str(player.position))
	await _ticks(32) # Let the runner coast to a stop before the pond test.
