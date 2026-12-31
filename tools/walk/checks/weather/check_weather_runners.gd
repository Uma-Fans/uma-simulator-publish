## Headless checks for real stride boundaries, shelter, cloth and pool reuse.
extends SceneTree

const Runners := preload("res://game/main/rendering/weather/runners/runner_weather.gd")
const Materials := preload("res://game/main/rendering/character_materials.gd")
const Roster := preload("res://game/main/player/character_roster.gd")
const Athlete := preload("res://game/main/racing/runners/athlete.gd")
const Marks := preload("res://game/main/racing/runners/footfalls.gd")
const Line := preload("res://game/main/racing/course/course_line.gd")
const PathData := preload("res://game/main/apis/catalog/models/CoursePath.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Walker := preload("res://game/main/npc/walker.gd")
var _failed := 0
var _checks := 0


class Weather extends Node3D:
	var active := true
	var playing := true
	var is_race := false
	var quality := 0
	var rain := 0.
	var snow := 0.
	var wetness := 0.
	var cover := 0.
	var shade_cover := 0.
	var mud := 0.
	var pools := 0.
	var surface_delta := 0.
	var sky := 1.
	var exposure := 1.
	var sounds: Array[Array] = []

	func snow_at(_point: Vector3) -> float:
		return maxf(cover, shade_cover)

	func sky_at(_point: Vector3) -> float:
		return sky

	func exposure_at(_point: Vector3) -> float:
		return exposure

	func contact(point: Vector3, water: float, powder: float, speed: float, dirt: bool, priority: bool) -> void:
		sounds.append([point, water, powder, speed, dirt, priority])


class Player extends CharacterBody3D:
	signal movement_changed(speed: float)
	enum Mode { GROUND, SWIM }
	var activity := {"mode": Mode.GROUND}
	var ground := {"airborne": false}
	var facing := Node3D.new()
	var gait := Gait.new()

	func step(phase: float, position_z: float) -> void:
		gait.phase = phase
		position.z = position_z
		movement_changed.emit(3.)


class Life extends Node:
	var walkers: Dictionary[int, Walker] = {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		push_error(note)


func _run() -> void:
	_skin_bindings()
	_clothing()
	_water()
	_trails()
	_race()
	await _campus()
	print("Runner weather ", _checks - _failed, "/", _checks, " passed")
	quit(1 if _failed else 0)


func _water() -> void:
	var weather := Weather.new()
	root.add_child(weather)
	var runners := Runners.new()
	weather.add_child(runners)
	weather.wetness = .94
	weather.pools = .86
	runners.update_weather(weather, 0.)
	var wet := Vector3.ZERO
	var dry := Vector3.ZERO
	for i in 100:
		var p := Vector3(0., 0., -i * .15)
		var d := Runners.SurfaceWater.depth(p, weather.pools, false)
		if d > .10:
			wet = p
		if d < -.1:
			dry = p
	var film := runners._sample(Transform3D(Basis.IDENTITY, dry), 3., Marks.Ground.PATH, 0, true)
	var deep := runners._sample(Transform3D(Basis.IDENTITY, wet), 3., Marks.Ground.PATH, 0, false)
	_check(film.x > .0 and film.x < .2 and deep.x > .65, "Damp film and standing water differ")
	_check(weather.sounds.size() == 2 and weather.sounds[0][1] == film.x and weather.sounds[1][1] == deep.x,
			"Spray and sound share one depth sample")
	_check(is_equal_approx(Runners.SurfaceWater.amount(wet, .9, .86, .94, false), film.x),
			"Slopes shed standing water")
	weather.exposure = 0.
	var sheltered := runners._sample(Transform3D(Basis.IDENTITY, wet), 3., Marks.Ground.PATH, 0, false)
	_check(sheltered == Vector2.ZERO and weather.sounds.size() == 2, "No new impact under cover")
	weather.free()


func _trails() -> void:
	var weather := Weather.new()
	root.add_child(weather)
	var runners := Runners.new()
	weather.add_child(runners)
	var focus := Node3D.new()
	weather.add_child(focus)
	var marks := Marks.new()
	weather.add_child(marks)
	runners.bind_race(marks, 1, focus)
	weather.cover = .65
	weather.shade_cover = .88
	runners.update_weather(weather, 0.)
	var pose := Transform3D.IDENTITY
	var first := runners._sample(pose, 2., Marks.Ground.PATH, 1, true)
	var next := runners._sample(pose, 2., Marks.Ground.PATH, 2, false)
	var wear := runners._wear
	_check(next.y < first.y and wear.multimesh.visible_instance_count == 1,
			"Two runners compact a single impression and throw less powder")
	var upper := runners._sample(pose.translated(Vector3.UP * 3.), 2., Marks.Ground.PATH, 2, true)
	_check(upper == first, "A bridge deck has independent wear")
	var soil := runners._sample(pose, 2., Marks.Ground.DIRT, 2, true)
	_check(soil == first, "Surface type isolates coincident contact points")
	weather.snow = 1.
	weather.surface_delta = 30.
	weather.playing = false
	runners.update_weather(weather, 30.)
	_check(wear.multimesh.visible_instance_count == 3, "Inactive worlds freeze existing wear")
	weather.playing = true
	runners.update_weather(weather, 30.)
	_check(not wear.multimesh.visible_instance_count, "Fresh snow refills prints even at saturated cover")
	weather.cover = .0
	weather.snow = .0
	weather.sky = .15
	weather.surface_delta = 0.
	var shade := runners._sample(pose, 2., Marks.Ground.PATH, 2, true)
	weather.sky = 1.
	var sun := runners._sample(pose, 2., Marks.Ground.PATH, 2, true)
	_check(shade.y > 0. and sun.y == 0., "Shaded snow survives a sunny thaw")
	weather.shade_cover = 0.
	weather.mud = .65
	runners.update_weather(weather, 0.)
	var mud := runners._sample(pose, 2., Marks.Ground.DIRT, 1, true)
	var churned := runners._sample(pose, 2., Marks.Ground.DIRT, 2, false)
	_check(churned.x > mud.x, "A following shoe disturbs the wet line")
	focus.position.x = 40.
	runners.update_weather(weather, 0.)
	_check(wear._cells.is_empty(), "Distant tracks retire without moving the map")
	focus.position = Vector3.ZERO
	runners._sample(pose, 2., Marks.Ground.DIRT, 1, true)
	for i in Runners.GroundWear.LIMIT + 30:
		wear.press(pose.translated(Vector3(fmod(i, 30.), 0., floorf(float(i)/30.)) * .25), 0, 0., 0., true)
	_check(wear.multimesh.visible_instance_count == Runners.GroundWear.LIMIT,
			"Repeated traffic cannot exceed the sparse map capacity")
	runners.reset_contacts()
	_check(not wear.multimesh.visible_instance_count and wear._cells.is_empty(), "Seeking clears all local wear")
	weather.free()


func _skin_bindings() -> void:
	# Tiny synthetic triangle with its garment weight in the eighth slot.
	# Check both indexed and named binds without any external model files.
	var model := Node3D.new()
	var rig := Skeleton3D.new()
	var part := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	var source := StandardMaterial3D.new()
	source.resource_name = "mtl_bdy_test"
	source.albedo_texture = ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	model.add_child(rig)
	rig.add_child(part)
	part.skeleton = NodePath("..")
	part.skin = Skin.new()
	rig.add_bone("Wrist_L")
	rig.add_bone("Sp_Ch_Jacket0_FR_00")
	part.skin.add_bind(0, Transform3D.IDENTITY)
	part.skin.add_named_bind("Sp_Ch_Jacket0_FR_00", Transform3D.IDENTITY)
	for influences in [4, 8]:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		bones.resize(3 * influences)
		weights.resize(3 * influences)
		for i in 3:
			bones[(i+1)*influences-1] = 1
			weights[(i+1)*influences-1] = 1.
		data[Mesh.ARRAY_BONES] = bones
		data[Mesh.ARRAY_WEIGHTS] = weights
		var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if influences == 8 else 0
		var index := mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, flags)
		mesh.surface_set_material(index, source)
	part.mesh = mesh
	Materials.apply(model)
	Materials.set_weather(model, Vector2(.6, .1))
	for index in 2:
		var material := part.get_active_material(index) as ShaderMaterial
		var mask := material.get_shader_parameter("fabric_mask") as Texture2D
		_check(mask and material.get_shader_parameter("per_vertex_mask") == (index == 1)
				and mask.get_width() == (2 if index == 0 else 256), "Four and eight weight masks")
		_check(mesh.surface_get_material(index) == source, "Keep the imported source unchanged")
	Materials.set_weather(model, Vector2.ZERO)
	model.free()


func _clothing() -> void:
	var roster := Roster.discover()
	if roster.is_empty():
		print("No local wardrobe. Checking practice rigs and contacts only.")
		return
	var controller := Weather.new()
	var runners := Runners.new()
	root.add_child(controller)
	controller.add_child(runners)
	var model := Roster.instantiate_in_world(roster[0])
	var detached := SubViewport.new()
	controller.add_child(detached)
	var other := Roster.instantiate_in_world(roster[0])
	detached.add_child(other)
	controller.add_child(model)
	runners.update_weather(controller, 1.)
	_check(not model.has_meta(Materials.MOISTURE), "Dry weather does no garment work")
	controller.rain = .9
	runners.update_weather(controller, 1.)
	var moisture: Vector2 = model.get_meta(Materials.MOISTURE)
	_check(moisture.x > .0 and moisture.x < controller.rain, "Cloth absorbs rain gradually")
	_check(not other.has_meta(Materials.MOISTURE), "A second viewport stays dry")
	var garments: Array = model.get_meta(&"_garments")
	_check(not garments.is_empty(), "Installed model exposes a body slot")
	for material: ShaderMaterial in model.get_meta(&"_character_materials"):
		if material in garments:
			var mask := material.get_shader_parameter("fabric_mask") as Texture2D
			var part := material.get_meta(&"_garment") as MeshInstance3D
			var width := 256 if material.has_meta(&"_eight_weights") else part.skin.get_bind_count()
			_check(mask and mask.get_width() == width and material.get_shader_parameter("garment_weather") == moisture,
					"Body override uses the correct mask and its own moisture")
		else:
			_check(not material.get_shader_parameter("fabric_mask"), "Face and hair have no fabric mask")
	Materials.apply(model)
	_check(model.get_meta(Materials.MOISTURE) == moisture, "Material refresh preserves moisture")
	controller.playing = false
	controller.exposure = 0.
	runners.update_weather(controller, 15.)
	_check(model.get_meta(Materials.MOISTURE) == moisture, "Pause freezes moisture")
	controller.playing = true
	runners.update_weather(controller, 1.)
	var sheltered: Vector2 = model.get_meta(Materials.MOISTURE)
	_check(sheltered.x > 0. and sheltered.x < moisture.x, "Cloth dries under cover")
	runners.update_weather(controller, 30.)
	_check(model.get_meta(Materials.MOISTURE) == Vector2.ZERO, "Drying restores the original shader")
	controller.is_race = true
	controller.exposure = 1.
	controller.rain = 0.
	controller.snow = .8
	runners.update_weather(controller, 0.)
	_check(model.get_meta(Materials.MOISTURE) == Vector2(0., .8), "Seek samples snow without advance")
	controller.remove_child(model)
	_check(model.get_meta(Materials.MOISTURE) == Vector2.ZERO, "Parked rigs clear moisture")
	model.free()
	controller.free()


func _race() -> void:
	var controller := Weather.new()
	controller.is_race = true
	root.add_child(controller)
	var runners := Runners.new()
	var marks := Marks.new()
	var actor := Athlete.new()
	controller.add_child(runners)
	controller.add_child(marks)
	controller.add_child(actor)
	actor.build_visual(7, "Practice", "", true)
	runners.bind_race(marks, actor.runner_id)
	var points := []
	for m in [0, 10, 20]:
		points.append({"metres": m, "x": 0, "y": m*.05, "z": -m, "yaw": 0, "curvature": 0.,
				"surface": "Dirt" if m == 0 else "Turf"})
	var line := Line.new(PathData.new({"courseId": 1, "width": 14., "period": 0, "version": "local",
			"points": points}), "Left")
	actor.gait.phase = .51
	marks.contact(actor, line, Vector2(1.,7.), Vector2(2.,7.), .49, 16.)
	_check(marks.multimesh.visible_instance_count == 1 and controller.sounds.is_empty(), "Initial dry plant")
	controller.mud = .8
	controller.wetness = .6
	runners.update_weather(controller, 0.)
	marks.contact(actor, line, Vector2(1.,7.), Vector2(2.,7.), .50, 16.)
	_check(marks.multimesh.visible_instance_count == 1, "No duplicate plant between strides")
	marks.contact(actor, line, Vector2(1.,7.), Vector2(2.,7.), .49, 16.)
	var mud := controller.sounds.back() as Array
	_check(is_equal_approx(mud[1], .8) and mud[4] and mud[5] and is_equal_approx(mud[0].z, -1.4997),
			"Dirt contact follows grade at the interpolated plant")
	controller.cover = .7
	runners.update_weather(controller, 0.)
	actor.gait.phase = .01
	marks.contact(actor, line, Vector2(12.,7.), Vector2(13.,7.), .99, 16.)
	var snow := controller.sounds.back() as Array
	_check(is_equal_approx(snow[2], .7) and not snow[4] and snow[0].x * mud[0].x < 0., "Alternating turf and snow contacts")
	marks._process(5.)
	_check(marks.multimesh.visible_instance_count > 0, "Powder lasts longer than wet tracks")
	marks._process(6.)
	_check(marks.multimesh.visible_instance_count == 0, "Expired instances leave the draw list")
	for i in Marks.CAPACITY + 10:
		marks.contact(actor, line, Vector2(12.,7.), Vector2(13.,7.), .99, 16.)
	_check(marks.multimesh.visible_instance_count == Marks.CAPACITY, "Bounded ring through wrap")
	runners.reset_contacts()
	_check(marks.multimesh.visible_instance_count == 0, "Seek clears old footprints")
	for i in 60:
		actor.gait.update(1./60., 16.)
	var strike := actor.gait.touchdown()
	actor.gait.phase = .5 - strike.x + .002
	marks.contact(actor, line, Vector2(1.,7.), Vector2(2.,7.), .5 - strike.x - .002, 16.)
	_check(actor.gait.phase < .5 and marks.multimesh.visible_instance_count == 1,
			"A moving runner emits on touchdown before mid-support")
	marks.contact(actor, line, Vector2(2.,7.), Vector2(3.,7.), actor.gait.phase, 16.)
	_check(marks.multimesh.visible_instance_count == 1, "Holding the pose cannot emit another impact")
	controller.free()


func _campus() -> void:
	var controller := Weather.new()
	var player := Player.new()
	var runners := Runners.new()
	root.add_child(controller)
	controller.add_child(runners)
	controller.add_child(player)
	player.add_child(player.facing)
	var model := Athlete.PracticeRig.new().build(1)
	player.facing.add_child(model)
	player.gait.bind(model)
	player.collision_layer = 2
	var capsule := CollisionShape3D.new()
	capsule.shape = CapsuleShape3D.new()
	capsule.position.y = 1.
	player.add_child(capsule)
	var floor_body := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(15, 1, 15)
	slab.shape = box
	slab.position.y = -.5
	floor_body.add_child(slab)
	var prop := MeshInstance3D.new()
	prop.set_meta(&"source_name", "Harrowed earth")
	controller.add_child(prop)
	controller.add_child(floor_body)
	var life := Life.new()
	life.name = "CampusLife"
	controller.add_child(life)
	var npc := Walker.new()
	npc.runner_id = 8
	npc.collision_layer = Walker.WALKER_LAYER
	npc.position.x = 2.
	npc.add_child(capsule.duplicate())
	life.add_child(npc)
	life.walkers[npc.runner_id] = npc
	npc.visual = Athlete.new()
	npc.add_child(npc.visual)
	npc.visual.build_visual(npc.runner_id, "Classmate", "", true)
	runners.bind_campus(player)
	await physics_frame
	player.velocity = Vector3.DOWN
	player.move_and_slide()
	npc.velocity = Vector3.DOWN
	npc.move_and_slide()
	_check(player.is_on_floor() and npc.is_on_floor(), "Fixture is grounded")
	runners.update_weather(controller, 1.)
	player.step(.48, .1)
	player.step(.51, .2)
	_check(not runners.get_child_count(), "Dry campus creates no batch")
	controller.mud = .9
	controller.exposure = 0.
	runners.update_weather(controller, 1.)
	player.step(.98, .3)
	player.step(.01, .4)
	_check(controller.sounds.is_empty(), "Under cover there is no impact")
	controller.exposure = 1.
	player.step(.49, .5)
	player.step(.51, .6)
	_check(controller.sounds.size() == 1 and controller.sounds[0][4] and controller.sounds[0][5],
			"Actual collision ray identifies soil and player priority")
	var marks := runners.get_node_or_null("Footfalls") as Marks
	_check(marks and marks.multimesh.visible_instance_count == 1, "Single stamp on the campus")
	player.step(.01, 4.)
	player.ground.airborne = true
	player.step(.51, 4.2)
	player.ground.airborne = false
	player.activity.mode = Player.Mode.SWIM
	player.step(.01, 4.4)
	_check(controller.sounds.size() == 1, "No false plant from warp, flight or water")
	npc.visual.gait.speed = 1.5
	npc.visual.gait.phase = .46
	player.step(.01, 4.4)
	npc.position.z = .06
	npc.visual.gait.phase = .52
	player.step(.01, 4.4)
	_check(controller.sounds.size() == 2 and not controller.sounds[1][5]
			and controller.sounds[1][0].x > 1.7, "A nearby classmate gets a separate, lower-priority impact")
	npc.hide()
	npc.visual.gait.phase = .02
	player.step(.01, 4.4)
	_check(controller.sounds.size() == 2, "Hidden walkers cannot create contacts")
	controller.playing = false
	runners.update_weather(controller, 0.)
	if marks:
		marks._process(15.)
		_check(marks.multimesh.visible_instance_count == 2, "Pause freezes existing marks")
		controller.playing = true
		player.activity.mode = Player.Mode.GROUND
		runners.update_weather(controller, 0.)
		player.step(.40, 4.5)
		player.step(.51, 4.6)
		controller.exposure = 0.
		player.step(.99, 4.7)
		player.step(.01, 4.8)
		_check(marks.multimesh.visible_instance_count == 3, "Dry left shoe transfers no water from the right")
		player.step(.49, 4.9)
		player.step(.51, 5.)
		_check(controller.sounds.size() == 3 and marks.multimesh.visible_instance_count == 4,
				"A wet shoe leaves a silent print under cover")
		runners.update_weather(controller, 4.)
		player.step(.99, 5.1)
		player.step(.01, 5.2)
		player.step(.49, 5.3)
		player.step(.51, 5.4)
		_check(marks.multimesh.visible_instance_count == 4, "A dry sole stops transferring water")
	var oval := BoxMesh.new()
	oval.size = Vector3(424, .01, 176)
	prop.mesh = oval
	prop.position.z = -307.5
	prop.set_meta(&"source_name", "Main oval • cinder, turf and sand")
	_check(runners._ground(floor_body, Vector3(78., 0., -228.)) == Marks.Ground.DIRT
			and runners._ground(floor_body, Vector3(78., 0., -243.)) == Marks.Ground.TURF
			and runners._ground(floor_body, Vector3(201., 0., -307.5)) == Marks.Ground.DIRT,
			"One collider distinguishes the muddy lane, sprint turf and bend")
	controller.free()
