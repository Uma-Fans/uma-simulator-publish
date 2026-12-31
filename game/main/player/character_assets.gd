extends RefCounted

const LOCAL := "res://art/characters/"
const SHARED := "../umamu-characters/art/characters/"


static func shared_directory() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://").path_join(SHARED).simplify_path()
	# A private, optional sidecar outside the application and signed bundle.
	var root := OS.get_executable_path().get_base_dir()
	if OS.get_name() == "macOS":
		root = root.get_base_dir().get_base_dir().get_base_dir()
	return root.path_join("characters")


static func is_glb(path: String) -> bool:
	# A partial Git LFS checkout also contains .glb files that are text pointers.
	var file := FileAccess.open(path, FileAccess.READ)
	return file != null and file.get_length() >= 20 and file.get_buffer(4).get_string_from_ascii() == "glTF" \
			and file.get_32() == 2 and file.get_32() == file.get_length()


static func motion_path(action: String) -> String:
	var relative := "motions/%s.json" % action
	var shared := shared_directory()
	if not shared.is_empty():
		var path := shared.path_join(relative)
		var file := FileAccess.open(path, FileAccess.READ)
		if file and file.get_buffer(8).get_string_from_ascii() != "version ":
			return path
	return LOCAL.path_join(relative)
