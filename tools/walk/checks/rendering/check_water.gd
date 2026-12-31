# Check moving reflections, then compare open patches of water to the pool
# without the magenta marker. Run with a graphics device and --fixed-fps 60.
extends SceneTree

const SITES := {
	# Position on the surface, eye offset, size scale.
	"pond": [Vector3(46.5, .142, -25.3), Vector3(5.5, .95, 0.), 1.],
	"pool": [Vector3(145.25, 1.535, -55.), Vector3(0., 1., 5.6), 1.],
	"fountain": [Vector3(0., .207, -84.7), Vector3(0., .54, 2.6), .52],
}

# Look through open stretches of water at the same angle, between the
# ropes and clear of pads, spray, sun glints and the edge of each basin.
const PATCHES := {
	"pool": Vector3(139.6, 1.535, -48.5),
	"pond": Vector3(48.5, .142, -24.5),
	"lower basin": Vector3(0., .207, -83.8),
	"upper basin": Vector3(0., .528, -85.3),
}


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Run with Forward+ to check reflected pixels. On macOS use tools/walk/godot_offscreen.sh.")
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(960, 540)
	viewport.use_taa = root.use_taa
	viewport.mesh_lod_threshold = root.mesh_lod_threshold
	viewport.use_occlusion_culling = root.use_occlusion_culling
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var game := (load("res://game/main/academy.tscn") as PackedScene).instantiate()
	game.get_node("Player").hide()
	game.get_node("HUD").hide()
	viewport.add_child(game)
	var clock := game.get_node("Clock")
	clock.set_physics_process(false)
	var eye := Camera3D.new()
	viewport.add_child(eye)
	eye.make_current()
	var ball := MeshInstance3D.new()
	ball.mesh = SphereMesh.new()
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(3., 0., 3.)
	ball.material_override = material
	viewport.add_child(ball)
	var failures := 0
	for site in SITES:
		var center: Vector3 = SITES[site][0]
		var size: float = SITES[site][2]
		eye.position = center + SITES[site][1]
		eye.look_at(center)
		ball.scale = Vector3.ONE * .78 * size
		var samples := []
		var pixels := []
		for side in [-1., 1.]:
			ball.position = center + (eye.basis.x * side * .78 + Vector3.UP * .64) * size
			var reflected := ball.position - Vector3.UP * (1.28 * size)
			pixels.append(Vector2i(eye.unproject_position(reflected)))
			for frame in 10:
				await process_frame
				RenderingServer.force_draw(false)
			var frame := viewport.get_texture().get_image()
			if not frame or frame.is_empty():
				printerr("Empty water capture at ", site)
				quit(1)
				return
			samples.append(frame)
		for i in 2:
			var score := _change(samples[i], samples[1-i], pixels[i])
			print(site, " at ", pixels[i], " reflected pixels ", score)
			if score < 75:
				failures += 1
	ball.hide()
	var colours: Dictionary[String, Color] = {}
	for hour in [14, 18, 22]:
		clock.set_time(hour * 60.)
		for site in PATCHES:
			var target: Vector3 = PATCHES[site]
			eye.position = target + Vector3(0., 1., .65)
			eye.look_at(target)
			for frame in 12:
				await process_frame
				RenderingServer.force_draw(false)
			var sample := viewport.get_texture().get_image()
			if not sample or sample.is_empty():
				printerr("Empty colour capture at ", site)
				quit(1)
				return
			var colour := _average(sample)
			print(site, " water at ", hour, ":00 ", colour)
			if hour == 14:
				colours[site] = colour
			elif colour.get_luminance() >= .8 * colours[site].get_luminance() or colour.b < .01:
				printerr("Water did not dim or went black at ", site, " at ", hour)
				failures += 1
	# The outdoor beds have different lighting and textures. Compare their
	# blue bias and brightness, leaving room for glints and moving shadows.
	var pool: Color = colours.pool
	for site in colours:
		var c: Color = colours[site]
		var blue_bias := c.b - c.g
		if blue_bias < .04 or c.g - c.r < .10 or absf(c.b - pool.b) > .13 \
				or absf(blue_bias - (pool.b - pool.g)) > .055:
			printerr("Water colour diverged at ", site)
			failures += 1
	print("Water checks: 12 colour samples, 6 reflected positions, %d failures" % failures)
	quit(1 if failures else 0)


func _change(current: Image, other: Image, center: Vector2i) -> int:
	# Ripples displace individual pixels. Count colour changes near the
	# geometric reflection instead of testing a single point on a moving wave.
	var count := 0
	for y in range(center.y - 28, center.y + 28):
		for x in range(center.x - 28, center.x + 28):
			var a := current.get_pixel(x, y)
			var b := other.get_pixel(x, y)
			var magenta := minf(a.r, a.b) - a.g
			if magenta > .08 and magenta > minf(b.r, b.b) - b.g + .1:
				count += 1
	return count


func _average(frame: Image) -> Color:
	var centre := frame.get_size() / 2
	var colour := Color(0., 0., 0., 0.)
	for y in range(centre.y - 22, centre.y + 22):
		for x in range(centre.x - 48, centre.x + 48):
			colour += frame.get_pixel(x, y)
	return colour / (96 * 44)
