# Exercise the same marker and interaction path as the game with keyboard input.
extends "res://tools/walk/walk_driver.gd"

const ActivityController := preload("res://game/main/activities/activity_controller.gd")
const Practice := preload("res://game/main/activities/practice.gd")
var action: ActivityController


func _run() -> void:
	_start_game()
	action = player.activity
	await _ticks(40)
	await _approach("bike", Vector3(49.0085, 0.09, -38.89), Vector3.BACK)
	await _approach("bike", Vector3(163.58, 0.055, -53.486), Vector3.LEFT, true)
	# Approach the loose pitch ball alongside the practice cones.
	await _approach("kick", Vector3(-148.04, 0.05, -57.404), Vector3(-0.38, 0, 0.817).normalized())
	await _approach("wall", Vector3(24.5, 0.045, 0.7205), Vector3.FORWARD)
	await _pool_edges()
	await _approach("swim", Vector3(144, 1.73, -44), Vector3.FORWARD)
	await _approach("track", Practice.START - Vector3.RIGHT * 0.55, Vector3.RIGHT)
	print("Object targets %d/%d passed" % [checks - failed, checks])
	quit(1 if failed else 0)


func _approach(kind: String, at: Vector3, direction: Vector3, stationary := false) -> void:
	var label := "trainer" if stationary else kind
	_tap(KEY_R)
	player.orbit.rotation.y = atan2(-direction.x, -direction.z)
	await _walk(at - direction * 1.3, [KEY_SHIFT, KEY_W], 13)
	var shown := action.target
	_check(player.velocity.length() > 5.0, "running up to " + label)
	_check(shown.get("kind") == kind and shown.get("stationary", false) == stationary
			and not action.prompt().is_empty(), "prompt for " + label)
	if shown.get("kind") != kind:
		return
	var marker: Vector3 = shown.get("marker", shown.point)
	var stable := marker.is_finite() and is_instance_valid(shown.node)
	for i in 60:
		await physics_frame
		var current := action.target
		if current.get("node") != shown.node or marker.distance_to(current.get("marker", current.point)) > 0.001:
			stable = false
			break
	_check(stable, "same object and marker at rest for " + label)
	if kind != "wall":
		var source: Node3D = shown.node
		if kind == "bike":
			source = shown.node.source
		elif kind == "kick":
			source = shown.node.skin
		source.hide()
		_tap(KEY_E)
		await _ticks(2)
		_check(action.mode == ActivityController.Mode.GROUND and player.practice.trial == Practice.Trial.OFF
				and action.target.get("node") != shown.node, "reject unavailable " + label)
		source.show()
		await _ticks(2)
		_check(action.target.get("node") == shown.node, "reacquire " + label)
	_tap(KEY_E)
	await _ticks(2)
	_check(action.target.is_empty(), "clear prompt on use for " + label)
	match kind:
		"bike":
			_check(action.mode == ActivityController.Mode.BIKE and action.riding.bike == shown.node, "take selected " + label)
		"kick":
			_check(action.mode == ActivityController.Mode.KICK and action.kicking.ball == shown.node, "plant for selected ball")
			await _ticks(32)
			_check(shown.node.linear_velocity.dot(direction) > 10.0, "kick the original ball")
		"wall":
			_check(action.mode == ActivityController.Mode.WALL and shown.node is StaticBody3D, "grab wall collider")
		"swim":
			_check(action.mode == ActivityController.Mode.SWIM and shown.node == action.pool.basin, "enter marked basin")
		"track":
			_check(player.practice.trial == Practice.Trial.READY and shown.node.get_parent() == player.practice,
					"start trial at visible stripe")


func _pool_edges() -> void:
	for sample in [
		[Vector3(1.25, 1.74, 13.3), false, "behind a starting block"],
		[Vector3(1.25, 2.3, 12.74), true, "on a starting block"],
		[Vector3(8.22, 1.74, 11.5), false, "behind a ladder post"],
		[Vector3(8.22, 1.74, 11.16), true, "between the rails"],
		[Vector3(8.24, 1.74, 13.23), false, "outside a corner"],
	]:
		_tap(KEY_R)
		player.position = action.pool.basin.to_global(sample[0])
		await _ticks(14)
		_check(player.is_on_floor() and (action.target.get("kind") == "swim") == sample[1], "pool " + sample[2])
