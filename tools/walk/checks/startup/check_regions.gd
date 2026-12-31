## Exercise real input and the production loader. Use --fixed-fps 60 for
## deterministic movement. Actual graphics counters require a GPU run.
extends "res://tools/walk/checks/campus/check_access.gd"

const Settings := preload("res://game/main/settings/game_settings.gd")
const Stream := preload("res://game/main/campus/region_stream.gd")
const Index := preload("res://game/main/campus/region_index.gd")
const Practice := preload("res://game/main/activities/practice.gd")
const Kit := preload("res://game/main/racing/course/academy_kit.gd")
var campus: Node3D
var stream: Stream
var peak := 0


func _run() -> void:
	Settings.memory_tier = Settings.MemoryTier.LOW
	var args := OS.get_cmdline_user_args()
	var tier := args.find("--tier")
	if tier >= 0:
		if tier + 1 >= args.size() or args[tier + 1] not in ["1", "2"]:
			push_error("Run the regional route with -- --tier 1 or -- --tier 2")
			quit(1)
			return
		Settings.memory_tier = int(args[tier + 1])
	var settings := Settings.new()
	settings.apply_viewport(root)
	campus = _start_game().get_node("Campus")
	settings.apply_campus(root)
	stream = campus.regions
	if not stream:
		push_error("Bake the regional campus before testing.")
		quit(1)
		return
	process_frame.connect(_sample)
	await _settle("spawn")
	var spawn := _position()
	var start := stream.active_ids()
	var initial_limit := stream._limit
	_check(start.size() > 0, "initial scenery arrived")
	await _visit(READING_ROOM, "read", Vector3(-31.02642, 1.114047, -127.039))
	await _settle("shelf")
	var unloaded: Array[int] = []
	for id in start:
		if id not in stream.active_ids():
			unloaded.append(id)
			_check(not ResourceLoader.has_cached(Index.detail_path(id)), "released mesh %d" % id)
	_check(not unloaded.is_empty(), "left at least one courtyard region")
	for i in range(READING_ROOM.size() - 2, -1, -1):
		await _travel(READING_ROOM[i])
		_check(_position().distance_to(READING_ROOM[i]) < .2, "return point %d" % i)
	await _travel(spawn)
	await _settle("return")
	_check(_position().distance_to(spawn) < .2, "returned to courtyard on foot")
	var restored := 0
	for id in unloaded:
		if id in stream.active_ids():
			restored += 1
		else:
			# The walking route stops within 20 cm. An asset just inside
			# the original radius can legitimately be outside on return.
			var asset := stream._assets[id]
			var radius: float = Stream.DISTANCE[Settings.memory_tier]
			var boundary := asset.distance > radius and asset.distance <= radius + .2
			var pressure := stream._limit < initial_limit and stream.pressure_events > 0 \
					and stream.reserved_bytes + asset.cost > stream._limit
			_check(boundary or pressure, "unexplained missing mesh %d" % id)
	_check(restored > 0, "restored courtyard detail after unloading")

	# Hold the loader for two seconds at full sprint. This delays only
	# decoration, while the real timer, movement and physics keep running.
	player.reset_position()
	player.position = Practice.START
	player.facing.rotation.y = PI / 2.
	player.orbit.rotation.y = player.facing.rotation.y + PI
	await _ticks(14)
	_tap(KEY_E)
	await _ticks(2)
	_key(KEY_W, true)
	_accelerate(true)
	await _ticks(170)
	campus.set_process(false)
	var before: Vector3 = player.position
	await _ticks(120)
	_check(player.position.x - before.x > 39.5 and player.is_on_floor(), "40 m on simple scenery")
	campus.set_process(true)
	for i in 210:
		await physics_frame
		if player.practice.trial == Practice.Trial.FINISHED:
			break
	_check(player.practice.trial == Practice.Trial.FINISHED, "finished timed sprint")
	_key(KEY_W, false)
	_accelerate(false)
	await _ticks(90)
	await _settle("finish")

	# Abandon every request before the first poll. Moving to another
	# destination can legitimately keep the same shared trees in demand.
	campus.set_process(false)
	var discarded := stream.discarded
	stream.update(Vector3(-55, 0, 55), Vector3.ZERO, false)
	var abandoned := stream.pending_count()
	stream.trim()
	_check(abandoned > 0, "outstanding detail before reset")
	_tap(KEY_R)
	for i in 1000:
		stream.update(player.position, Vector3.ZERO, true)
		if stream.settled():
			break
		await process_frame
	_check(stream.settled() and stream.reserved_bytes == 0 and stream.discarded - discarded == abandoned,
			"collected abandoned requests")
	campus.set_process(true)
	await _settle("reset")
	_check(stream.failures == 0 and stream.peak_bytes <= Stream.DETAIL_MIB[Settings.memory_tier] * Stream.MIB,
			"no failures or reservation overrun")
	# Exercise the same transition as entry and replay without a live save.
	# A second trip catches instance caches left behind by the first one.
	var book := campus.get_node("../Career")
	for cycle in 2:
		book.show_book()
		if Index.experimental():
			_check(stream.active_ids().is_empty(), "released detail before the book draws portraits")
			_check_grounds(false)
		book.portraits._cache["probe"] = GradientTexture2D.new()
		var kit: Kit = await book.races._prepare_venue()
		_check(not book.portraits._cache.has("probe"), "release portrait cache")
		_check(stream.reserved_bytes == 0 and stream.active_ids().is_empty(), "race releases campus detail")
		_check(kit != null and kit.complete(), "race loads the standalone venue")
		if kit and kit.complete():
			_check_race_surfaces(kit)
			_check_grounds(not Index.experimental())
			var mesh := weakref(kit.meshes[Kit.TERRACES]) as WeakRef
			kit = null
			await process_frame
			_check(not mesh.get_ref() and not ResourceLoader.has_cached(Kit.venue_path()), "venue released on exit")
		_check(not ResourceLoader.has_cached(Index.SOURCE), "no full campus during a race")
		book.hide_book()
		await _settle("after venue %d" % (cycle + 1))
		_check_grounds(true)
		_check(not stream.active_ids().is_empty(), "campus reactivates")
	print("Streaming %d/%d checks, %d loads, %d evictions, %d stale, %.1f MiB peak detail, %.1f MiB device" %
			[checks - failed, checks, stream.loads, stream.evictions, stream.discarded,
			stream.peak_bytes / float(Stream.MIB), peak / float(Stream.MIB)])
	quit(int(failed > 0))


func _check_grounds(resident: bool) -> void:
	var bindings: Dictionary = campus.get_child(0).get_meta("surface_materials")
	for key in ["site_grounds", "site_verges"]:
		var path := Index.surface_path(key)
		_check(ResourceLoader.has_cached(path) == resident, "ground cache " + key)
		for material: ShaderMaterial in bindings[key]:
			var texture := material.get_shader_parameter(key) as Texture2D
			_check(texture != null and texture.resource_path == path if resident else texture == null,
					"ground binding " + key)


func _check_race_surfaces(kit: Kit) -> void:
	var bindings: Dictionary = campus.get_child(0).get_meta("surface_materials")
	var track := kit.ground_material(6.) as ShaderMaterial
	for key in ["site_albedo", "site_relief"]:
		var live := bindings[key][0] as ShaderMaterial
		var texture := track.get_shader_parameter(key) as Texture2DArray
		_check(texture != null and texture.resource_path == Index.surface_path(key)
				and texture == live.get_shader_parameter(key), "same campus and track texture " + key)
		if Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL:
			_check(not ResourceLoader.has_cached(Index.SURFACES[key]), "no original array for " + key)


func _sample() -> void:
	var device := RenderingServer.get_rendering_device()
	if device:
		peak = maxi(peak, device.get_memory_usage(RenderingDevice.MEMORY_TOTAL))


func _settle(stage: String) -> void:
	await _ticks(6)
	for i in 1000:
		if stream.settled():
			break
		await process_frame
	_check(stream.settled(), "loader settled at " + stage)
	_check(stream.active_ids().size() == stream._wanted.size(), "all admitted assets attached at " + stage)
	for id in stream._wanted:
		_check(id in stream.active_ids(), "admitted mesh %d at %s" % [id, stage])
	print(stage, " active ", stream.active_ids().size(), " reserved MiB ", stream.reserved_bytes / float(Stream.MIB))
