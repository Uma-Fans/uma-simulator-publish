# Measure the real character shader on a neutral swatch, independent of
# player selection, pose, private GLBs and the colour of a particular outfit.
extends SceneTree

const Materials := preload("res://game/main/rendering/character_materials.gd")
const OPEN := Vector3(0., .04, -177.7)
const LAMP := Vector3(-4.18, .04, -74.14)
const ROOM := Vector3(-14.9, .13, -127.55)

var viewport := SubViewport.new()
var eye := Camera3D.new()
var swatch := Node3D.new()
var clock: Node
var bounce: Node
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _expect(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", note)


func _test_card(model: Node3D, facial: bool) -> ShaderMaterial:
	var atlas := Image.create(2, 2, false, Image.FORMAT_RGB8)
	atlas.fill(Color.WHITE)
	var source := StandardMaterial3D.new()
	source.resource_name = "sample_face" if facial else "sample_body"
	source.albedo_texture = ImageTexture.create_from_image(atlas)
	var card := MeshInstance3D.new()
	card.mesh = QuadMesh.new()
	card.mesh.material = source
	card.position.y = 1.2
	model.add_child(card)
	Materials.apply(model)
	return card.get_surface_override_material(0) as ShaderMaterial


func _read(hour: float, point: Vector3) -> Color:
	clock.set_time(hour * 60.)
	swatch.position = point
	eye.position = point + Vector3(0., 1.2, .7)
	bounce.last_eye = Vector3.INF
	for frame in 9:
		await process_frame
		RenderingServer.force_draw(false)
	var capture := viewport.get_texture().get_image()
	if not capture or capture.is_empty():
		_expect(false, "missing light sample")
		return Color.BLACK
	return capture.get_pixelv(Vector2i(Vector2(viewport.size) * .5))


func _no_emission() -> void:
	# An isolated viewport has no direct lights. Supply zero indirect
	# light and check both the painted face and a grazing dark edge.
	clock.set_time(22. * 60.)
	var chamber := SubViewport.new()
	chamber.size = Vector2i(64, 64)
	chamber.own_world_3d = true
	chamber.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(chamber)
	var camera := Camera3D.new()
	camera.position = Vector3(0., 1.2, .7)
	chamber.add_child(camera)
	for facial in [true, false]:
		var model := Node3D.new()
		chamber.add_child(model)
		var material := _test_card(model, facial)
		var initial: Variant = material.get_shader_parameter("runner_light")
		if not facial:
			material.set_shader_parameter("tint", Color(.15, .15, .15))
			model.rotation_degrees.y = 78.
		for dark in [false, true]:
			if dark:
				Materials.set_lighting(model, Vector4(0., 0., 0., 1.))
			for frame in 3:
				await process_frame
				RenderingServer.force_draw(false)
			var pixel := chamber.get_texture().get_image().get_pixel(32, 32)
			if dark:
				_expect(pixel.v < .015, "night material in darkness %s" % pixel)
			else:
				_expect(material.get_shader_parameter("runner_light") == initial,
						"detached viewport keeps its own daylight while the academy is dark")
				_expect(pixel.v > .04, "daytime lift visible on the control card")
		model.queue_free()


func _check_cycle() -> void:
	# At the horizon the same light switches from the sun to the moon.
	# Measure its energy-weighted direction so an unlit turn is harmless.
	var cycle = bounce.cycle
	cycle.update(0.)
	var start: Vector3 = cycle.sun.basis.z * cycle.sun.light_energy
	var key := start
	var tint: Color = cycle.tint
	var lamps: float = cycle.lamps.strength
	var largest := Vector3.ZERO
	for minute in range(1, 1441):
		cycle.update(minute % 1440)
		var next_key: Vector3 = cycle.sun.basis.z * cycle.sun.light_energy
		var change: Color = cycle.tint - tint
		largest = largest.max(Vector3(key.distance_to(next_key),
				Vector3(change.r, change.g, change.b).length(), absf(cycle.lamps.strength - lamps)))
		key = next_key
		tint = cycle.tint
		lamps = cycle.lamps.strength
	_expect(key.is_equal_approx(start) and lamps == 1., "continuous midnight")
	_expect(largest.x < .04 and largest.y < .02 and largest.z < .025, "smooth day and night transitions")
	print("Largest minute steps in direct light, indirect tint and lamps ", largest)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Run the night check with tools/walk/godot_offscreen.sh.")
		quit(1)
		return
	RenderingServer.render_loop_enabled = false
	viewport.size = Vector2i(256, 144)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var game := (load("res://game/main/academy.tscn") as PackedScene).instantiate()
	viewport.add_child(game)
	for key in ["HUD", "Player", "CampusLife"]:
		game.get_node(key).hide()
	clock = game.get_node("Clock")
	clock.set_physics_process(false)
	bounce = game.get_node("Bounce")
	var rooms = bounce.cycle.rooms
	for p in [ROOM, Vector3(144, 2., -57), Vector3(-83, 5, 44), Vector3(25, 3, 44)]:
		_expect(rooms.at(p) > .99, "enclosed room %s" % p)
	for p in [OPEN, Vector3(19, 1, -86), Vector3(0, 1, -205), Vector3(-70, 1, 44),
			Vector3(10, 1, 44), Vector3(-15, 16, -128)]:
		_expect(rooms.at(p) == 0., "exterior, covered walk or roof %s" % p)

	viewport.add_child(eye)
	eye.make_current()
	viewport.add_child(swatch)
	var face := _test_card(swatch, true)
	var other := Node3D.new()
	other.position = ROOM
	viewport.add_child(other)
	var body := _test_card(other, false)
	var day := await _read(14., OPEN)
	var dusk := await _read(18.5, OPEN)
	var moon := await _read(22., OPEN)
	var local: Vector4 = face.get_shader_parameter("runner_light")
	var inside: Vector4 = body.get_shader_parameter("runner_light")
	_expect(local.w == 1. and local.z > local.x and inside.x > inside.z and inside.x > local.x,
			"independent moonlight and room light on two models")
	_expect(day.get_luminance() > dusk.get_luminance() and dusk.get_luminance() > moon.get_luminance()
			and moon.get_luminance() < .65 * day.get_luminance(), "faces dim from day through dusk")
	_expect(bounce.sky.light_energy == 0. and bounce.ground.light_energy == 0., "daytime fill retired")
	var campus := game.get_node("Campus").get_child(0)
	for lamp: Light3D in campus.find_children("*", "Light3D", true, false):
		if lamp.shadow_enabled and lamp.distance_fade_enabled:
			_expect(is_equal_approx(lamp.distance_fade_shadow, lamp.distance_fade_begin),
					"shadow fades with light at %s" % lamp.global_position)
	other.hide()
	var room := await _read(22., ROOM)
	var peak := 0.
	for z in [-72.3, -72.8, -73.3, -73.8, -74.3]:
		var sample := await _read(22., Vector3(-5., .04, z))
		peak = maxf(peak, sample.v)
	var warm := await _read(22., LAMP)
	_expect(room.r > room.b and room.r > moon.r, "warm interior")
	_expect(warm.r > warm.b and warm.r > moon.r and peak < day.r, "soft lantern light")
	# Block the lantern above the camera without covering the swatch.
	var block := MeshInstance3D.new()
	var roof := BoxMesh.new()
	roof.size = Vector3(3., .15, 3.)
	block.mesh = roof
	block.position = Vector3(-4.88, 2.52, -73.18)
	viewport.add_child(block)
	var shadow := await _read(22., LAMP)
	_expect(shadow.r < warm.r * .85, "solid roof blocks direct lamplight")
	var dawn := await _read(5.75, OPEN)
	# The final fractional step must fully retire the lamp and shadow.
	bounce.cycle.lamps.illuminate(.000001, .5)
	var restored := await _read(14., OPEN)
	_expect(bounce.cycle.lamps.lamps.all(func(lamp): return not lamp.visible), "lanterns off in daylight")
	_expect(dawn.r > moon.r and dawn.r < day.r, "dawn between moonlight and daylight")
	_expect(absf(day.r - restored.r) < .015 and face.get_shader_parameter("runner_light") == Vector4.ZERO,
			"daylight restored after midnight")
	await _no_emission()
	_check_cycle()
	print("Neutral face at day, dusk, night, dawn ", [day, dusk, moon, dawn])
	print("Lantern, blocked lantern, classroom ", [warm, shadow, room], " peak ", peak)
	print("Night lighting checks: %d failures" % failures)
	quit(1 if failures else 0)
