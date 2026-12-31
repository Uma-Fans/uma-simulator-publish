## Godot --headless --path . --fixed-fps 60 --script res://tools/walk/navigation/bake_walk_links.gd
## Grow from both directions of each verified walk. Bake with the real campus
## and its doors. Do not install any navigation nodes in the game.
extends "res://tools/walk/walk_driver.gd"

const Paths := preload("res://game/main/ui/navigation/campus_paths.gd")
const Links := preload("res://game/main/ui/navigation/walk_links.gd")
const Surface := preload("res://game/main/ui/navigation/walk_surface.gd")
const LAYERS := 8
var paths := Paths.new()
var links := Links.new()
var surface := Surface.new()
var queue := PackedInt32Array()


func _run() -> void:
	_start_game()
	await _ticks(5)
	surface.bind(player)
	links.directions.resize(Links.AREA * LAYERS)
	links.heights.resize(Links.AREA * LAYERS)
	links.road_hash = hash(paths.edges)
	var start := Time.get_ticks_msec()
	if Links.ROAD + paths.edges.size() > 256 or not _seed_walks():
		printerr("Cannot seed all roads. Kept the previous resource.")
		quit(1)
		return
	var seeds := queue.size()
	_flood()
	_pack_upper()
	print("Road cells ", seeds, ", reachable cells ", queue.size(), ", upper cells ", links.upper.size(),
			", ", Time.get_ticks_msec() - start, " ms")
	if seeds < 1000 or queue.size() < 100000 or links.upper.is_empty():
		printerr("Unexpected walk coverage. Kept the previous resource.")
		quit(1)
		return
	# SceneTree scripts run outside the editor, so preserve the binary
	# resource's UID explicitly across fresh bakes.
	var uid := ResourceLoader.get_resource_uid(Links.FILE)
	if uid == ResourceUID.INVALID_ID:
		uid = ResourceUID.create_id_for_path(Links.FILE)
	var err := ResourceSaver.save(links, Links.FILE, ResourceSaver.FLAG_COMPRESS)
	if err == OK:
		err = ResourceSaver.set_uid(Links.FILE, uid)
	print(Links.FILE, "  ", error_string(err))
	quit(int(err != OK))


func _seed_walks() -> bool:
	for i in paths.edges.size():
		var a := paths.edges[i][0]
		var b := paths.edges[i][1]
		# Trace from the courtyard to land on the correct tread or indoor floor.
		var route := paths.between(Paths.HOME, a)
		var level := surface.height(Paths.HOME, player.position.y)
		for j in range(1, route.size()):
			level = surface.traverse(route[j - 1], level, route[j])
			if not is_finite(level):
				printerr("Unreachable road ", a)
				return false
		if route.is_empty() or not is_finite(surface.traverse(a, level, b)):
			printerr("Disconnected road ", a, " to ", b)
			return false
		var n := ceili(a.distance_to(b) / .22)
		for j in range(n + 1):
			var point := a.lerp(b, float(j) / n)
			level = surface.height(point, level)
			var id := Links.index(point)
			if id < 0 or not is_finite(level):
				return false
			if links.directions[id]:
				continue
			var center := Links.world(id)
			var anchor := Geometry2D.get_closest_point_to_segment(center, a, b)
			var h := surface.traverse(anchor, level, center)
			if is_finite(h) and Links.layer(h) == 0 and is_finite(surface.traverse(center, h, anchor)):
				_visit(id, h, Links.ROAD + i)
	return true


func _flood() -> void:
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		var pos := Links.world(cell)
		@warning_ignore("integer_division")
		var layer := cell / Links.AREA
		var level := links.heights[cell] * .04 - 2.0 + layer * Links.RISE
		var boundary := absf(level - snappedf(level, Links.RISE)) <= .58 and level > 1.0
		for i in Links.STEPS.size():
			var next: int = cell - Links.STEPS[i]
			if next < 0 or next >= links.directions.size() or (links.directions[next] and not boundary):
				continue
			var dest := Links.world(next)
			if absf(pos.x - dest.x) > Links.CELL or absf(pos.y - dest.y) > Links.CELL:
				continue
			var h := surface.traverse(pos, level, dest)
			if not is_finite(h) or h < -1.5 or Links.layer(h) >= LAYERS:
				continue
			var change := (Links.layer(h) - layer) * Links.AREA
			next += change
			if links.directions[next]:
				continue
			if absf(surface.traverse(dest, h, pos) - level) < .10:
				_visit(next, h, i + 1 + Links.LAYERS.find(-change) * 8)


func _visit(id: int, level: float, code: int) -> void:
	links.directions[id] = code
	links.heights[id] = roundi((level + 2.0 - Links.layer(level) * Links.RISE) / .04)
	if id >= Links.AREA:
		links.upper.append(id)
	queue.append(id)


func _pack_upper() -> void:
	links.upper.sort()
	for i in links.upper.size():
		var id := links.upper[i]
		links.directions[Links.AREA + i] = links.directions[id]
		links.heights[Links.AREA + i] = links.heights[id]
	links.directions.resize(Links.AREA + links.upper.size())
	links.heights.resize(Links.AREA + links.upper.size())
