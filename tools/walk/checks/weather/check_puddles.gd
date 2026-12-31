## Compare the actual ground shader and the footstep sampler at the same
## world locations. Alpha encodes signed depth without an sRGB transform.
extends SceneTree

const SurfaceWater := preload("res://game/main/rendering/weather/runners/surface_water.gd")
const GroundWear := preload("res://game/main/rendering/weather/runners/ground_wear.gd")
const SIZE := 64


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Puddle check requires a graphics driver.")
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SIZE, SIZE)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.
	viewport.add_child(camera)
	var tile := MeshInstance3D.new()
	tile.mesh = QuadMesh.new()
	tile.position.z = -2.
	var paint := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://game/main/rendering/shaders/includes/surfaces.gdshaderinc"
#include "res://game/main/rendering/shaders/includes/weather/rain_basin.gdshaderinc"
void fragment() {
	vec2 grid = floor(FRAGCOORD.xy);
	vec2 p = (grid * vec2(.23, .34) - vec2(7., 13.)) * vec2(.73, -1.04);
	float depth = water_depth(.82, basin_relief(p), 0., 0., grid.x >= 32.);
	ALBEDO = vec3(1.);
	ALPHA = .55 + depth * .76;
}
"""
	paint.shader = shader
	tile.material_override = paint
	viewport.add_child(tile)
	for i in 5:
		await process_frame
		await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var largest := 0.
	var total := 0.
	var mismatches := 0
	for y in SIZE:
		for x in SIZE:
			var point := Vector3(x * .23 - 7., 0., y * .34 - 13.)
			var depth := SurfaceWater.depth(point, .82, x >= 32)
			var pixel := (image.get_pixel(x, y).a - .55) / .76
			var diff := absf(pixel - depth)
			total += diff
			largest = maxf(largest, diff)
			mismatches += int(absf(depth) > .025 and (pixel > 0.) != (depth > 0.))
	var mean := total / (SIZE * SIZE)
	print("Puddle depth on 4096 contacts, mean error ", mean, ", largest ", largest, ", wet/dry mismatches ", mismatches)
	tile.hide()
	var wear_ok := await _impressions(viewport, camera)
	quit(int(mean > .006 or mismatches > 4 or not wear_ok))


func _impressions(viewport: SubViewport, camera: Camera3D) -> bool:
	# Use a nonzero location so computing distance in the wrong coordinate
	# space would hide both impressions. Alpha measures the visible tread.
	var centre := Vector3(42., .1, -17.)
	camera.position = centre + Vector3.UP
	camera.look_at(centre, Vector3.FORWARD)
	var wear := GroundWear.new()
	viewport.add_child(wear)
	var conditions := Vector4(.7, .9, .0, .0)
	wear.advance(centre, 0, 0., 0., conditions)
	var sun := Transform3D(Basis.IDENTITY, centre - .2 * Vector3.RIGHT)
	var shade := Transform3D(Basis.IDENTITY, centre + .2 * Vector3.RIGHT)
	wear.press(sun, 2, .7, 0., true)
	wear.press(shade, 2, .9, 1., false)
	var fresh := await _alpha(viewport)
	wear.press(sun, 2, .7, 0., true)
	var worn := await _alpha(viewport)
	conditions = Vector4(0., .35, .0, .6)
	wear.advance(centre, 0, 1., 0., conditions)
	var thaw := await _alpha(viewport)
	wear.advance(centre, 0, 25., 1., conditions)
	var filled := await _alpha(viewport)
	print("Visible imprints in sun and shade, fresh ", fresh, ", compacted ", worn,
			", thaw ", thaw, ", refilled ", filled)
	return fresh.x > 0. and worn.x > fresh.x and is_equal_approx(worn.y, fresh.y) \
			and thaw.x == 0. and thaw.y > 0. and filled == Vector2.ZERO


func _alpha(viewport: SubViewport) -> Vector2:
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var visible := Vector2.ZERO
	for y in SIZE:
		for x in SIZE:
			visible[int(x >= (SIZE >> 1))] += image.get_pixel(x, y).a
	return visible
