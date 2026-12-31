## Exercise the real camera, loaded skin and material overrides. Synthetic
## vertices cover unusual skin weights even without a local character pack.
extends "res://tools/walk/walk_driver.gd"

const Materials := preload("res://game/main/rendering/character_materials.gd")
const Tips := preload("res://game/main/rendering/weather/runners/drip_tips.gd")
const Campus := preload("res://game/main/campus/weather.gd")
const Controller := preload("res://game/main/rendering/weather/weather_controller.gd")
const Roster := preload("res://game/main/player/character_roster.gd")
const Wardrobe := preload("res://game/main/player/wardrobe.gd")


func _run() -> void:
	_bindings()
	_replay()
	var game := _start_game()
	var weather: Campus = game.get_node("Weather")
	game.get_node("CampusLife").hide()
	await _ticks(6)
	_check(not weather._runners._drips, "Dry campus has no drop pool")
	if not player.model.has_meta(Tips.META):
		# setup special-week must exercise the same anchors without a sibling library.
		_check(not player.roster.has("special-week") and (player.roster.is_empty()
				or not Roster.shared_rig(player.roster[0])), "Installed model has supported tip geometry")
		print("No tip geometry, skipping loaded character checks.")
	else:
		await _campus(weather)
		await _swap()
	player.practice_model(0, "")
	weather._runners.reset_drips()
	weather.state.start_campus(Campus.Settings.CampusWeather.RAIN)
	await _ticks(8)
	_check(not player.model.has_meta(Tips.META) and not player.model.has_meta(Materials.MOISTURE),
			"Practice model keeps its dry material")
	print("Runner drips %d/%d passed" % [checks - failed, checks])
	quit(int(failed > 0))


func _bindings() -> void:
	var points := PackedVector3Array([Vector3(.02, .8, .15), Vector3(.12, .9, -.1), Vector3(.12, .7, -.1)])
	var ids := PackedInt32Array()
	var weights := PackedFloat32Array()
	ids.resize(24)
	weights.resize(24)
	for i in 3:
		ids[8 * i + 7] = 0 if i == 2 else 1
		weights[8 * i + 7] = 1.
	var groups := PackedInt32Array([-1, Tips.Part.HAIR])
	_check(Tips._lowest(points, ids, weights, 8, groups, Tips.Part.HAIR, Vector3.UP, INF) == 1,
			"An eighth influence can own the edge. Exclude the fringe and unsupported lower vertex.")
	_check(Tips._lowest(points, ids, weights, 8, groups, Tips.Part.HEM, Vector3.UP, INF) == -1,
			"An outfit without hem weights has no invented edge")
	_check(Tips.material_part("CB_mtl_tail0001_00") == Tips.Part.TAIL
			and Tips.material_part("CB_mtl_chr1028_01_hair_Alpha1") == Tips.Part.HAIR
			and Tips.material_part("WearerSkin_01") < 0, "Fitted variants preserve separate skin")


func _replay() -> void:
	if not Roster.shared_rig("admire-vega"):
		return
	var world := SubViewport.new()
	world.own_world_3d = true
	world.size = Vector2i(1280, 720)
	root.add_child(world)
	var weather := Controller.new()
	world.add_child(weather)
	weather.camera = Camera3D.new()
	weather.camera.position = Vector3(0, 1., -3.)
	world.add_child(weather.camera)
	weather.camera.look_at(Vector3.UP)
	weather.is_race = true
	weather.state.start_race(Controller.Event.RAINY, "Heavy")
	var model := Roster.instantiate_in_world("admire-vega")
	world.add_child(model)
	var tips: Tips = model.get_meta(Tips.META)
	var tail := false
	var hair := false
	for tip in tips.tips:
		tail = tail or tip.part == Tips.Part.TAIL
		hair = hair or tip.part == Tips.Part.HAIR
	_check(hair and tail, "Long hair and tail have separate edges")
	var runners := weather._runners
	for i in 80:
		weather.display_race(i * .25)
		runners.update_weather(weather, 1. / 60.)
		if runners._drips and runners._drips._count > 0:
			break
	var pool := runners._drips
	_check(pool and pool._count > 0, "An exposed race runner drips")
	if pool and pool._count > 0:
		var released := pool._drops[0].point
		model.position.x += 3.
		runners.update_weather(weather, 1. / 60.)
		var point := pool._drops[0].point
		_check(point.y < released.y and point.distance_to(released) < .05, "Detached drop falls independently")
		weather.display_race(0.)
		_check(pool._count == 0, "Rewind drops prior beads")
		var last := tips.frame
		model.position = Vector3(0, 0, 32.)
		for i in 90:
			runners.update_weather(weather, 1. / 60.)
		_check(last == tips.frame and pool._count == 0, "No tip samples on a distant runner")
	world.free()


func _campus(weather: Campus) -> void:
	var model: Node3D = player.model
	var tips: Tips = model.get_meta(Tips.META)
	weather.state.start_campus(Campus.Settings.CampusWeather.RAIN)
	await _ticks(160)
	var pool := weather._runners._drips
	_check(pool != null and tips.frame >= 0, "Open courtyard schedules wet tips in the player camera")
	if not pool:
		return
	var strands: Vector2 = model.get_meta(Materials.STRANDS)
	_check(strands.x > .75 and strands.y > .75, "Hair and tail both get wet")
	var slots := 0
	for material: ShaderMaterial in model.get_meta(&"_character_materials"):
		if material.has_meta(&"_tail"):
			slots += 1
			_check(material.get_shader_parameter("strand_water") > .75, "Wet strand override")
		else:
			_check(not material.get_shader_parameter("strand_water"), "No sheen on face, eyes or body")
	_check(slots >= 2, "Real hair and tail materials")
	Materials.apply(model)
	_check(model.get_meta(Materials.STRANDS) == strands, "Refresh preserves water")
	# Move a loaded, animated skeleton between the two tip samples.
	var hits := 0
	var aligned := true
	_key(KEY_W, true)
	for i in 180:
		var previous := tips.next
		var pending := tips.previous.is_finite()
		await _ticks(1)
		if pending and not tips.previous.is_finite() and pool._count > 0:
			var drop := pool._drops[pool._count - 1]
			var tip := tips.tips[previous]
			aligned = aligned and drop.point.distance_to(tip.position(tips.rig)) < .003
			hits += 1
	_key(KEY_W, false)
	_check(hits >= 2 and aligned, "Drops start on the animated mesh")
	print("Loaded runner ", model.name, " emitted ", hits, " drops from ", tips.tips.size(), " verified tips")
	weather.set_process(false)
	var runners := weather._runners
	weather.playing = false
	var before: Vector2 = model.get_meta(Materials.STRANDS)
	runners.update_weather(weather, 1.)
	_check(pool._count == 0 and model.get_meta(Materials.STRANDS) == before, "Pause clears beads and freezes drying")
	weather.playing = true
	player.activity._current = player.activity.pool
	for i in 80:
		runners.update_weather(weather, .02)
	player.activity._current = null
	_check(pool._count == 0, "No weather drips while swimming")
	player.position = Vector3(19, .14, -80.5)
	weather.camera.global_position = player.position + Vector3(0, 1.3, 3.)
	weather.camera.look_at(player.position + Vector3.UP)
	var saw_last := false
	for i in 180:
		runners.update_weather(weather, 1. / 60.)
		saw_last = saw_last or pool._count > 0
	_check(saw_last, "Final drops under the arcade")
	for i in 480:
		runners.update_weather(weather, 1. / 60.)
	var cloth: Vector2 = model.get_meta(Materials.MOISTURE)
	_check(cloth.x > .0 and pool._count == 0, "Drips stop before the fabric dries")
	runners.update_weather(weather, 30.)
	_check(model.get_meta(Materials.MOISTURE) == Vector2.ZERO and model.get_meta(Materials.STRANDS) == Vector2.ZERO,
			"Dry fabric and hair recover")
	player.reset_position()
	weather.set_process(true)


func _swap() -> void:
	if not player.roster.has("hishi-akebono"):
		return
	player.select_character(player.roster.find("hishi-akebono"))
	await _ticks(170)
	var old: Node3D = player.model
	var tips: Tips = old.get_meta(Tips.META)
	player._queue_outfit("missing", false)
	await _settle()
	_check(player.model == old and player.model.get_meta(Tips.META) == tips, "Failed decode keeps working tips")
	if player.wardrobe.find_style(Wardrobe.SWIMSUIT) < 0:
		print("No installed swimsuit, skipping real change.")
		return
	player.request_outfit(Wardrobe.SWIMSUIT)
	await _settle()
	var next: Tips = player.model.get_meta(Tips.META)
	var hem := false
	for tip in next.tips:
		hem = hem or tip.part == Tips.Part.HEM
	_check(next != tips and not hem and next.rig == player.gait.pose.rig, "Outfit without a skirt rebinds to the new rig")
	var moisture: Vector2 = player.model.get_meta(Materials.MOISTURE)
	var strands: Vector2 = player.model.get_meta(Materials.STRANDS)
	_check(moisture.x < .1 and strands.x > .65, "New clothes start dry, hair stays wet")
	var preview: Node3D = player.wardrobe.instantiate("hishi-akebono", Wardrobe.SWIMSUIT, false)
	_check(not preview.is_in_group(Materials.RUNNERS) and not preview.has_meta(Materials.STRANDS),
			"Preview is independent of the world")
	preview.free()


func _settle() -> void:
	for i in 300:
		if not player.outfit_pending:
			return
		await _ticks(1)
	_check(false, "Outfit selection finished")
