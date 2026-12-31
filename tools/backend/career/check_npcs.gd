extends "res://tools/walk/walk_driver.gd"

const Walker := preload("res://game/main/npc/walker.gd")
const Paths := preload("res://game/main/npc/campus_routes.gd")


func _run() -> void:
	var game := _start_game()
	# This measures the static route and door clearance with a single
	# straight-ahead probe per route. check_campus_life drives the real crowd.
	game.get_node("CampusLife").set_physics_process(false)
	await _ticks(6)
	var walkers: Array[Walker] = []
	var paths: Array = Paths.ROUTES
	var reached := []
	for i in paths.size():
		var w := Walker.new()
		game.add_child(w)
		w.place(i+1, "Study", Walker.Profile.new("", "Student"), paths[i], game.get_node("Doors"), 0.0)
		w.pace = 4.5
		_check(not w.route.is_empty(),"walkable start %d" % i)
		walkers.append(w)
		reached.append(false)
	for frame in 1700:
		await physics_frame
		for i in walkers.size():
			var w := walkers[i]
			if reached[i]:
				continue
			w.walk(1.0/60.0)
			var end: Vector3 = paths[i][-1]
			if (w.position-end).slide(Vector3.UP).length() < 0.18:
				reached[i] = true
				print("Route %d reached %s in %d frames" % [i,w.position,frame])
			elif w.stalls or w.route.is_empty():
				print("Route %d blocked at %s on frame %d" % [i,w.position,frame])
				reached[i] = -1
		if not reached.has(false):
			break
	for i in walkers.size():
		_check(reached[i] is bool and reached[i],"campus path %d endpoint %s" % [i,walkers[i].position])
	print("NPC routes: %d/%d passed." % [checks-failed,checks])
	quit(int(failed>0))
