# Capture the lit campus itself once in linear HDR. Six faces per location
# share a texture array so the view from a window can move with the camera.
extends RefCounted

const SIDE := 256
# Position and approximate radius of the surrounding space in Godot metres.
const SITES := [
	Vector4(0, 5.3, -104, 32), Vector4(-23, 5.6, -106, 25), Vector4(23, 5.6, -106, 25),
	Vector4(13.2, 2.0, -127.5, 6), Vector4(18, 5.6, -143, 24),
	Vector4(-18, 5.6, -143, 24), Vector4(0, 2.2, -123, 8),
	Vector4(0, 3.1, -38, 26), Vector4(47, 2.7, -25.6, 22), Vector4(-55, 2.7, -14, 21),
	Vector4(0, 4.1, 45, 31), Vector4(77, 3.5, -68, 38), Vector4(-79, 3.5, -68, 38),
	Vector4(253, 3.6, -16, 32), Vector4(-269, 3.6, 13, 29), Vector4(-85, 3.6, 164, 34)
]
const DIRECTIONS := [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]


static func bake(tree: SceneTree, campus: Node3D, glass: ShaderMaterial) -> bool:
	var target := SubViewport.new()
	target.size = Vector2i(SIDE, SIDE)
	target.use_hdr_2d = true
	target.world_3d = World3D.new()
	target.render_target_update_mode = SubViewport.UPDATE_DISABLED
	target.mesh_lod_threshold = 1.4
	var template := (load("res://game/main/academy.tscn") as PackedScene).instantiate()
	var daylight: Environment = template.get_node("Daylight").environment.duplicate()
	template.free()
	daylight.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	daylight.tonemap_exposure = 1.
	daylight.adjustment_enabled = false
	daylight.ssao_enabled = false
	target.world_3d.environment = daylight
	var camera := Camera3D.new()
	camera.set_perspective(90., .18, 1550.)
	tree.root.add_child(target)
	target.add_child(camera)
	target.add_child(campus)
	var images: Array[Image] = []
	for site: Vector4 in SITES:
		print("Window probe ", site)
		camera.position = Vector3(site.x, site.y, site.z)
		for forward: Vector3 in DIRECTIONS:
			var up := Vector3.BACK if forward.y != 0 else Vector3.UP
			camera.basis = Basis.looking_at(forward, up)
			await tree.process_frame
			target.render_target_update_mode = SubViewport.UPDATE_ONCE
			RenderingServer.force_draw(false)
			var frame := target.get_texture().get_image()
			if not frame or frame.is_empty() or frame.get_format() not in [Image.FORMAT_RGBH, Image.FORMAT_RGBAH]:
				printerr("Missing linear reflection face at ", site)
				target.remove_child(campus)
				target.free()
				return false
			frame.convert(Image.FORMAT_RGBH)
			frame.generate_mipmaps()
			images.append(frame)
	target.remove_child(campus)
	target.free()
	var faces := Texture2DArray.new()
	if faces.create_from_images(images) != OK:
		return false
	glass.set_shader_parameter("window_faces", faces)
	glass.set_shader_parameter("window_sites", PackedVector4Array(SITES))
	glass.set_shader_parameter("windows_ready", true)
	print("Captured ", images.size(), " window reflection faces.")
	return true
