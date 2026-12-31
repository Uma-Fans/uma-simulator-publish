## Check the real rain shader at 720p without relying on a particular particle
## seed, background colour or the timing of a gameplay screenshot.
extends SceneTree

const DRAW := preload("res://game/main/rendering/weather/precipitation_draw.gdshader")

var viewport := SubViewport.new()
var material := ShaderMaterial.new()
var batch := MultiMesh.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Rain shape checks require a graphics driver.")
		quit(1)
		return
	viewport.size = Vector2i(1280, 720)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.fov = 56.
	viewport.add_child(camera)
	var drops := MultiMeshInstance3D.new()
	material.shader = DRAW
	material.set_shader_parameter(&"daylight", 1.)
	material.set_shader_parameter(&"wind", Vector2(2., .35))
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.instance_count = 1
	batch.mesh = QuadMesh.new()
	drops.multimesh = batch
	drops.material_override = material
	viewport.add_child(drops)

	# An off-axis drop near the lens used to stretch into a bright fan.
	var failed := false
	for speed in [Vector3.ZERO, Vector3(0., 0., -25.), Vector3(25., 0., 0.)]:
		var image := await _draw(Vector3(.92, 0., -2.05), speed, 0.)
		var bounds := image.get_used_rect()
		var head := 0.
		var tail := 0.
		for y in range(bounds.position.y, bounds.end.y):
			for x in range(bounds.position.x, bounds.end.x):
				var opacity := image.get_pixel(x, y).a
				if y >= bounds.get_center().y:
					head += opacity
				else:
					tail += opacity
		print("Rain at ", speed, " m/s, bounds ", bounds.size, ", head/tail ", head, "/", tail)
		if bounds.size.y < 10 or bounds.size.y > 28 or bounds.size.x * 2 > bounds.size.y \
				or head <= tail or tail <= 0.:
			printerr("Expected a short, downward drop with a fading tail")
			failed = true
	var point := Vector3(0., 0., -1.2)
	var crown := (await _draw(point, Vector3.ZERO, .02)).get_used_rect()
	var spray := (await _draw(point, Vector3.ZERO, .41)).get_used_rect()
	var gone := (await _draw(point, Vector3.ZERO, .99)).get_used_rect()
	print("Crown ", crown.size, ", spray ", spray.size, ", faded ", gone.size)
	if not crown.has_area() or crown.size.x <= crown.size.y or spray.size.y <= crown.size.y or gone.has_area():
		printerr("Expected a low crown, rising beads and a fading splash")
		failed = true
	await process_frame
	quit(int(failed))


func _draw(point: Vector3, speed: Vector3, age: float) -> Image:
	material.set_shader_parameter(&"observer_speed", speed)
	batch.set_instance_transform(0, Transform3D(Basis.IDENTITY, point))
	batch.set_instance_custom_data(0, Color(.94, .32, .41, age))
	for i in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()
