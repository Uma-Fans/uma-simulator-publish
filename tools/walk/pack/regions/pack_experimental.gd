## Offline-only derivation of the experimental campus. Keep CPU collision
## and interactions identical. The two larger profiles retain the source bake.
extends RefCounted

const Index := preload("res://game/main/campus/region_index.gd")
const FLAGS := ResourceSaver.FLAG_COMPRESS
const HEIGHT_SIDES := {"roof_height": 2048, "inner_sun": 1024, "sun_height": 1024}
const FLOW_STRIDE := 4
const FLOW_FRAMES := 9
# Hosts whose vertices or mesh identity participate in an interaction,
# animation, clock, lamp, mirror, or vehicle must never change underneath it.
const FIXED := [
	"Bindings", "Rare volumes", "Reference shelf", "Stacks   /   double bay", "Bound periodicals",
	"Study   /   ", "Garden   /   reading pile", "Reflecting pool •", "Pool •", "Fountain •",
	"Grilled salmon", "Vegetable curry", "Rolled omelette", "Upright piano", "Grand piano",
	"Keyboard bench", "Rehearsal • upright piano", "Easel", "North light", "Desk bell", "Visitor counter",
	"Performance • stage edge", "Lectern   /   microphone", "Blue arcade", "City bicycle", "Commuter",
	"Soccer ball", "Kit cage", "Cardio", "Dance studio • silvered wall", "Practice wings • acoustic",
	"Tailoring mirror", "Mirrors and four washbasins", "Gallery • lobby signs",
]


static func fixed(label: String) -> bool:
	for prefix: String in FIXED:
		if label.begins_with(prefix):
			return true
	for token in ["Classroom clock", "Chalkboard and tray", "Exercise books", "Geometry notes",
			"Stationery", "gallery rooms", "library alcove", "books and art", "bicycle", "trainer bike"]:
		if label.contains(token):
			return true
	return false


static func lighting(campus: Node3D, directory: String) -> Error:
	var materials: Array[ShaderMaterial] = []
	for child in campus.get_children():
		var mesh: Mesh = null
		if child is MeshInstance3D:
			mesh = child.mesh
		elif child is MultiMeshInstance3D:
			mesh = child.multimesh.mesh
		if not mesh:
			continue
		for i in mesh.get_surface_count():
			var material := mesh.surface_get_material(i) as ShaderMaterial
			if material and material not in materials:
				materials.append(material)
	var textures := {}
	for material in materials:
		for key: String in ["roof_height", "inner_sun", "sun_height", "site_indirect",
				"water_offsets", "pond", "fountain", "pool_hall"]:
			var source := material.get_shader_parameter(key) as Texture
			if not source:
				continue
			if not textures.has(source):
				var replacement := _reduce(key, source)
				if not replacement:
					printerr("Missing experimental lighting for ", key)
					return ERR_CANT_CREATE
				textures[source] = replacement
			material.set_shader_parameter(key, textures[source])
			if key == "water_offsets":
				material.set_shader_parameter("water_frames", FLOW_FRAMES)
	return _sky(directory.path_join(Index.TINY_ENV.get_file()))


static func _reduce(key: String, source: Texture) -> Texture:
	if key == "site_indirect":
		var layers := source as Texture2DArray
		var images: Array[Image] = []
		for layer in layers.get_layers():
			var image := layers.get_layer_data(layer)
			image.resize(256, 256, Image.INTERPOLATE_BILINEAR)
			images.append(image)
		var reduced := Texture2DArray.new()
		if reduced.create_from_images(images) != OK:
			return null
		return reduced
	var original := (source as Texture2D).get_image()
	if not original:
		return null
	if key == "water_offsets":
		# Keep exact vertex indices, displacements and animation period.
		# Interpolate between nine authored poses instead of 36.
		if original.get_width() != 2048 or original.get_height() % 36:
			return null
		var height := int(original.get_height() / 36.)
		var strip := Image.create_empty(2048, height * FLOW_FRAMES, false, original.get_format())
		for i in FLOW_FRAMES:
			strip.blit_rect(original, Rect2i(0, i * height * FLOW_STRIDE, 2048, height), Vector2i(0, i * height))
		return ImageTexture.create_from_image(strip)
	if key in HEIGHT_SIDES:
		var side: int = HEIGHT_SIDES[key]
		# Nearest preserves real heights along building edges.
		original.resize(side, side, Image.INTERPOLATE_NEAREST)
	else:
		original.clear_mipmaps()
		original.resize(512, 256, Image.INTERPOLATE_BILINEAR)
		original.generate_mipmaps()
	return ImageTexture.create_from_image(original)


static func _sky(path: String) -> Error:
	var source := load(Index.DAYLIGHT) as Environment
	var environment := source.duplicate() as Environment
	environment.sky = source.sky.duplicate() as Sky
	var material := source.sky.sky_material.duplicate() as ShaderMaterial
	var panorama := material.get_shader_parameter("panorama") as Texture2D
	var image := panorama.get_image()
	if not image:
		return ERR_INVALID_DATA
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBAH)
	image.resize(1024, 512, Image.INTERPOLATE_BILINEAR)
	image.convert(Image.FORMAT_RGBE9995)
	material.set_shader_parameter("panorama", ImageTexture.create_from_image(image))
	environment.sky.sky_material = material
	return ResourceSaver.save(environment, path, FLAGS)
