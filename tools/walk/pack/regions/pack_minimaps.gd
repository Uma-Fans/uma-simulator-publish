## Bake the small maps from the original survey before packaging the regions.
## Both use the full 768 m extent so pins and routes share a single UV frame.
extends RefCounted


static func build(directory: String) -> Error:
	var chart := Image.new()
	var data := FileAccess.get_file_as_bytes("res://art/ui/campus-minimap.png")
	if chart.load_png_from_buffer(data) != OK or chart.get_size() != Vector2i(4096, 4096):
		printerr("Rebuild the full campus minimap before packing regions.")
		return ERR_INVALID_DATA
	var result := DirAccess.make_dir_recursive_absolute(directory)
	if result != OK:
		return result
	chart.convert(Image.FORMAT_RGBA8)
	for suffix in ["low", "tiny"]:
		chart.clear_mipmaps()
		chart.resize(chart.get_width() >> 1, chart.get_height() >> 1, Image.INTERPOLATE_BILINEAR)
		result = chart.generate_mipmaps()
		if result != OK:
			return result
		result = ResourceSaver.save(ImageTexture.create_from_image(chart),
				directory.path_join("minimap-%s.res" % suffix), ResourceSaver.FLAG_COMPRESS)
		if result != OK:
			return result
	return OK
