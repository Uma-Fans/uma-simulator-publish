# Import the offline scans and lighting independently of the 3D map.
extends SceneTree

const DEST := "res://art/academy-summer/"


func _initialize() -> void:
	_import.call_deferred()


func _import() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless":
		printerr("Use a graphics renderer and pass the directory with scans and baked lighting.")
		quit(1)
		return
	var root_dir := args[0]
	var scans := FileAccess.open(root_dir.path_join("scans.bin"), FileAccess.READ)
	var probes := FileAccess.open(root_dir.path_join("indirect.rgba"), FileAccess.READ)
	var ground := FileAccess.get_file_as_bytes(root_dir.path_join("grounds.rgba"))
	var count: int = JSON.parse_string(FileAccess.get_file_as_string("res://tools/walk/export/polyhaven.json")).size() - 1
	if not scans or not probes or scans.get_length() != count * 1024 * 1024 * 7 or probes.get_length() != 32 * 512 * 512 * 4 or ground.size() != 4096 * 4096 * 4:
		printerr("Rebuild scans.bin, indirect.rgba and grounds.rgba before packing.")
		quit(1)
		return
	var colours: Array[Image] = []
	var normals: Array[Image] = []
	for index in count:
		var reflectance := Image.create_from_data(1024, 1024, false, Image.FORMAT_RGBA8, scans.get_buffer(1024 * 1024 * 4))
		var relief := Image.create_from_data(1024, 1024, false, Image.FORMAT_RGB8, scans.get_buffer(1024 * 1024 * 3))
		reflectance.generate_mipmaps()
		relief.generate_mipmaps()
		colours.append(reflectance)
		normals.append(relief)
	var slices: Array[Image] = []
	for index in 32:
		slices.append(Image.create_from_data(512, 512, false, Image.FORMAT_RGBA8, probes.get_buffer(512 * 512 * 4)))
	var surface := Image.create_from_data(4096, 4096, false, Image.FORMAT_RGBA8, ground)
	surface.generate_mipmaps()
	if not _array(colours, "albedo") or not _array(normals, "relief") or not _array(slices, "indirect"):
		quit(1)
		return
	var result := ResourceSaver.save(ImageTexture.create_from_image(surface), DEST + "grounds.res", ResourceSaver.FLAG_COMPRESS)
	print("Summer lighting and ", count, " sets of scan maps: ", error_string(result))
	quit(result)


func _array(images: Array[Image], label: String) -> bool:
	var layers := Texture2DArray.new()
	if layers.create_from_images(images) != OK:
		printerr("Failed to upload ", label)
		return false
	return ResourceSaver.save(layers, DEST + label + ".res", ResourceSaver.FLAG_COMPRESS) == OK
