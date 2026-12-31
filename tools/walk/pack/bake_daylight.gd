# Offline orthographic depth passes. Both store metres / 64 in a linear half
# float channel. The sun pass shears the geometry along the actual light rays.
extends RefCounted

const CENTER := Vector2(0, -110)
const SPAN := 768.0
const INNER_SPAN := 256.0
const SIZE := 4096


static func bake(tree: SceneTree, campus: Node3D, opaque: ShaderMaterial, glass: ShaderMaterial) -> bool:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SIZE, SIZE)
	viewport.use_hdr_2d = true
	viewport.world_3d = World3D.new()
	viewport.use_occlusion_culling = false
	viewport.mesh_lod_threshold = 0.0  # Only the full source casts into the static bake.
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	viewport.world_3d.environment = environment
	tree.root.add_child(viewport)
	var camera := Camera3D.new()
	camera.position = Vector3(CENTER.x, 180, CENTER.y)
	camera.rotation.x = -PI / 2
	camera.set_orthogonal(SPAN, 0.1, 400)
	viewport.add_child(camera)
	var depth := ShaderMaterial.new()
	depth.shader = Shader.new()
	depth.shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled;
uniform vec2 slope;
varying float height;
void vertex() {
	vec4 p = MODEL_MATRIX * vec4(VERTEX, 1.0);
	height = p.y;
	p.xz += slope * p.y;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * p;
}
void fragment() {
	ALBEDO = vec3(max(0.0, height / 64.0));
}"""
	var skip := ShaderMaterial.new()
	skip.shader = Shader.new()
	skip.shader.code = "shader_type spatial; void vertex() { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }"
	var slope := Vector2.ZERO
	var moving := {}
	var frames := {}
	var doors: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/main/campus/doors/panel_index.json"))
	for host in doors.hosts:
		for label in host.names:
			moving[label] = host
	for node in campus.get_children():
		if node is DirectionalLight3D:
			var to_sun: Vector3 = node.basis.z
			slope = -Vector2(to_sun.x, to_sun.z) / to_sun.y
		if node is MeshInstance3D and node.mesh.surface_get_material(0) == opaque:
			# Bake the fixed frame only. Moving panels still cast live shadows.
			var label: String = node.get_meta("source_name")
			if label.begins_with("Commuter") or label.begins_with("City bicycle") or label.begins_with("Soccer ball"):
				continue
			var mesh: ArrayMesh = node.mesh
			if moving.has(label):
				if not frames.has(mesh):
					var split := preload("res://game/main/campus/doors/split.gd").new()
					var collider := campus.get_child(node.get_index()+1).get_child(0) as CollisionShape3D
					if not split.build(node, collider, moving[label]):
						printerr("Refresh the door index for ", label)
						viewport.free()
						return false
					frames[mesh] = split.frame
				mesh = frames[mesh]
				if mesh.get_surface_count() == 0:
					continue
			var copy := MeshInstance3D.new()
			copy.mesh = mesh
			copy.transform = node.transform
			copy.extra_cull_margin = 48.0  # Silhouettes shift under the shear.
			for i in mesh.get_surface_count():
				copy.set_surface_override_material(i, depth if mesh.surface_get_material(i) == opaque else skip)
			viewport.add_child(copy)
	for key in ["roof_height", "sun_height", "inner_sun"]:
		depth.set_shader_parameter("slope", Vector2.ZERO if key == "roof_height" else slope)
		camera.size = INNER_SPAN if key == "inner_sun" else SPAN
		await tree.process_frame
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		# Let the depth pass retire before reading back the 4K texture. A
		# synchronous copy here can return an empty image under heavy GPU load.
		RenderingServer.force_draw(false)
		for frame in 5:
			await tree.process_frame
		var image := viewport.get_texture().get_image()
		if not image or image.get_format() not in [Image.FORMAT_RGBH, Image.FORMAT_RGBAH]:
			printerr("Failed to bake ", key, " in linear HDR")
			viewport.free()
			return false
		# At this scale every valid campus bake contains several multi-storey roofs.
		if not has_roofs(image):
			printerr("Empty daylight map: ", key)
			viewport.free()
			return false
		image.convert(Image.FORMAT_RH)
		var height_map := ImageTexture.create_from_image(image)
		for material in [opaque, glass]:
			material.set_shader_parameter(key, height_map)
			material.set_shader_parameter("sun_slope", slope)
			material.set_shader_parameter("map_frame", Vector3(CENTER.x, CENTER.y, SPAN))
			material.set_shader_parameter("inner_span", INNER_SPAN)
	viewport.free()
	return true


static func has_roofs(image: Image) -> bool:
	var hits := 0
	for y in range(0, image.get_height(), 32):
		for x in range(0, image.get_width(), 32):
			if image.get_pixel(x, y).r > 6.0 / 64.0:
				hits += 1
				if hits >= 50:
					return true
	return false
