extends RefCounted

# 统一扫描 art/characters/*.glb，提供角色路径列表与中英文显示名映射。
const RunnerClip := preload("res://game/runner/pose/runner-clip.gd")
const MODEL_FOLDER := RunnerClip.CHARACTERS_DIR
const DISPLAY_NAMES := {
	"mayano-top-gun-halloween": "Mayano Top Gun (Halloween)",
	"meisho-doto-halloween": "Meisho Doto (Halloween)",
	"mejiro-mcqueen": "Mejiro McQueen",
	"super-creek-mummy": "Super Creek (Mummy)",
	"tm-opera-o": "T.M. Opera O",
}


static func paths() -> Array[String]:
	var installed: Array[String] = []
	var files := ResourceLoader.list_directory(MODEL_FOLDER)
	files.sort()
	for file in files:
		if file.ends_with(".glb"):
			var path := MODEL_FOLDER.path_join(file)
			if ResourceLoader.exists(path, "PackedScene"):
				installed.append(path)
	return installed


static func display_name(path: String) -> String:
	if path.is_empty():
		return TranslationServer.translate("Runner proxy")
	var slug := path.get_file().get_basename()
	return TranslationServer.translate(DISPLAY_NAMES.get(slug, slug.capitalize()))
