## Check the sidecar in a fresh process without loading the map or any mesh.
extends SceneTree

const Regions := preload("res://game/main/campus/region_index.gd")
const Kit := preload("res://game/main/racing/course/academy_kit.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var path := args[0] if not args.is_empty() else Regions.pack_path()
	if not FileAccess.file_exists(path) or not ProjectSettings.load_resource_pack(ProjectSettings.globalize_path(path), false):
		return _fail("Cannot mount regional campus: " + path)
	if not FileAccess.file_exists(Regions.INDEX):
		return _fail("Missing regional campus index")
	var index: Variant = JSON.parse_string(FileAccess.get_file_as_string(Regions.INDEX))
	if not index is Dictionary or index.get("version") != Regions.VERSION \
			or not index.get("bytes") is Array or index.bytes.is_empty() \
			or not index.get("extra_bytes") is Array or index.extra_bytes.is_empty() \
			or not _positive_integer(index.get("tiny_placements")) or not _positive_integer(index.get("placements")):
		return _fail("Invalid regional campus index")
	var digest: Variant = index.get("source")
	if not digest is String or digest.length() != 64 or not digest.is_valid_hex_number():
		return _fail("Missing campus source fingerprint")
	var source := path.get_base_dir().path_join(Regions.SOURCE.get_file())
	if FileAccess.file_exists(source) and FileAccess.get_sha256(source) != digest:
		return _fail("The regional pack does not match %s. Rebuild it or move the stale source aside." % source)
	var expected := PackedStringArray([Regions.BASE, Kit.VENUE, Regions.ROOT + "window_faces.res",
			Regions.ROOT + "window_low.res", Regions.ROOT + "minimap-low.res", Regions.ROOT + "minimap-tiny.res",
			Regions.ROOT + "verges.res", Regions.TINY_BASE, Regions.TINY_ENV, Kit.TINY_VENUE,
			Regions.ROOT + "window_tiny.res"])
	for key: String in Regions.SURFACES:
		expected.append(Regions.ROOT + key + "_bc7.res")
	var sizes: Array = index.bytes + index.extra_bytes
	for id in sizes.size():
		if not _positive_integer(sizes[id]):
			return _fail("Invalid mesh cost for %d" % id)
		expected.append(Regions.detail_path(id))
	for asset in expected:
		if not FileAccess.file_exists(asset):
			return _fail("Incomplete regional campus, missing " + asset)
	for path_to_check: String in [Kit.VENUE, Kit.TINY_VENUE, Regions.BASE, Regions.TINY_BASE, Regions.TINY_ENV]:
		for dependency in ResourceLoader.get_dependencies(path_to_check):
			var name := dependency.split("::")[-1]
			if name in Regions.SURFACES.values() or name.begins_with(Regions.ROOT) or name == Regions.SOURCE:
				return _fail("Unexpected eager dependency: " + dependency)
			if path_to_check != Regions.BASE and not name.begins_with("res://game/main/rendering/shaders/"):
				return _fail("Unexpected dependency for %s: %s" % [path_to_check, dependency])
	print("Regional pack verified: %d shared + %d experimental meshes, %d / %d placements, both race kits." % [
			index.bytes.size(), index.extra_bytes.size(), index.placements, index.tiny_placements])
	quit(0)


func _positive_integer(value: Variant) -> bool:
	return (value is int or value is float) and value > 0 and value == floor(value)


func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
