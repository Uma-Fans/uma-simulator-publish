extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")
const Assets := preload("res://game/main/player/character_assets.gd")
const Roster := preload("res://game/main/player/character_roster.gd")
const CONFIG := "user://wardrobe.cfg"
const SWIMSUIT := "0004-00"
enum Category { ALL, SCHOOL, SPORT, CASUAL, RACE }
const COMMON := ["0002-00", "0002-01", "0003-01", "0004-00"]
const FITTED := ["1028", "1030", "1134", "1135"]
const RACES := {"1028-01": 1, "1028-40": 2, "1030-00": 1, "1030-02": 2,
		"1030-40": 3, "1134-00": 1, "1135-00": 1}
const IDS := {
	"admire-vega": "1033",
	"agnes-digital": "1019",
	"air-groove": "1018",
	"calstone-light-o": "1120",
	"daiwa-scarlet": "1009",
	"darley-arabian": "9040",
	"el-condor-pasa": "1014",
	"fenomeno": "1127",
	"fuji-kiseki": "1005",
	"gold-ship": "1007",
	"grass-wonder": "1011",
	"happy-meek": "2001",
	"hishi-akebono": "1028",
	"hishi-amazon": "1012",
	"maruzensky": "1004",
	"matikane-tanhauser": "1062",
	"mayano-top-gun-halloween": "1024",
	"meisho-doto": "1058",
	"meisho-doto-halloween": "1058",
	"mejiro-mcqueen": "1013",
	"narita-brian": "1016",
	"narita-top-road": "1077",
	"oguri-cap": "1006",
	"rigantona": "2006",
	"satono-diamond": "1067",
	"seiun-sky": "1020",
	"silence-suzuka": "1002",
	"special-week": "1001",
	"speed-symboli": "9047",
	"still-in-love": "1097",
	"super-creek": "1045",
	"super-creek-mummy": "1045",
	"symboli-rudolf": "1017",
	"taiki-shuttle": "1010",
	"tamamo-cross": "1021",
	"tm-opera-o": "1015",
	"tokai-teio": "1003",
	"twin-turbo": "1066",
	"vodka": "1008"
}

# A wardrobe belongs to one local player. No file reads or writes in embedded tools
# unless the caller explicitly supplies an isolated configuration path.
var choices := PackedStringArray([""])
var index := 0
var effective: String:
	get: return style_at(index)
var activity_override := ""
var auto_swim := false
var _saved: Dictionary[String, String] = {}
var _catalogue := {}
var _slug := ""
var _wearer := ""
var _config := ""
var _roots: PackedStringArray


func _init(roots := PackedStringArray()) -> void:
	_roots = roots if not roots.is_empty() else PackedStringArray([Assets.LOCAL, Assets.shared_directory()])


func read_preferences(path := CONFIG) -> void:
	_config = path
	_saved.clear()
	auto_swim = false
	var file := ConfigFile.new()
	if path.is_empty() or not FileAccess.file_exists(path) or file.load(path) != OK:
		return
	var version: Variant = file.get_value("wardrobe", "version", 0)
	if not version is int or version != 1:
		return
	var option: Variant = file.get_value("wardrobe", "auto_swim", false)
	auto_swim = option is bool and option
	for slug: String in IDS:
		var style: Variant = file.get_value("styles", slug, "")
		if style is String and _known(IDS[slug], style):
			_saved[slug] = style


func _save() -> Error:
	if _config.is_empty():
		return OK
	var file := ConfigFile.new()
	file.set_value("wardrobe", "version", 1)
	file.set_value("wardrobe", "auto_swim", auto_swim)
	for slug: String in _saved:
		file.set_value("styles", slug, _saved[slug])
	var path := ProjectSettings.globalize_path(_config)
	var temp := path + ".%d.tmp" % OS.get_process_id()
	var result := file.save(temp)
	if result == OK:
		result = DirAccess.rename_absolute(temp, path)
	if result != OK:
		DirAccess.remove_absolute(temp)
	return result


func set_auto_swim(enabled: bool) -> Error:
	auto_swim = enabled
	return _save()


func preferred(slug: String) -> String:
	return _saved.get(slug, "")


# An unavailable style falls back for this session without deleting the preference.
# The transient pool override is deliberately excluded from galleries and races.
func resolve(slug: String) -> String:
	var style := preferred(slug)
	return style if not style.is_empty() and catalogue(slug).has(style) else ""


func set_preferred(slug: String, style: String) -> Error:
	if not IDS.has(slug) or (not style.is_empty() and not catalogue(slug).has(style)):
		return ERR_INVALID_PARAMETER
	if style.is_empty():
		_saved.erase(slug)
	else:
		_saved[slug] = style
	return _save()


func select(slug: String) -> void:
	select_id(slug, IDS.get(slug, ""))


func select_id(slug: String, wearer: String) -> void:
	_slug = slug
	_wearer = wearer if wearer.length() == 4 and wearer.is_valid_int() else ""
	activity_override = ""
	_refresh()
	index = maxi(0, find_style(preferred(slug)))


func rescan() -> void:
	var previous := effective
	_catalogue.clear()
	_refresh()
	index = maxi(0, find_style(previous))


func _refresh() -> void:
	choices = PackedStringArray([""])
	for path: String in _inventory(_wearer).values():
		choices.append(path)


static func _known(wearer: String, style: String) -> bool:
	var fitted := FITTED.has(wearer) and (RACES.has(style) or (
			FITTED.has(style.left(4)) and style == style.left(4) + "-90"))
	return COMMON.has(style) or fitted or style == wearer + "-90"


func catalogue(slug: String) -> Dictionary:
	return _inventory(IDS.get(slug, ""))


func _inventory(wearer: String) -> Dictionary:
	if wearer.is_empty():
		return {}
	if _catalogue.has(wearer):
		return _catalogue[wearer]
	var files := {}
	for root in _roots:
		if root.is_empty():
			continue
		var folder := root.path_join("wardrobe/" + wearer)
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for file in DirAccess.get_files_at(folder):
			if not file.begins_with(wearer + "_") or not file.ends_with(".glb"):
				continue
			var style := file.get_basename().substr(5)
			var path := folder.path_join(file)
			if _known(wearer, style) and Assets.is_glb(path):
				files[style] = path
	files.sort()
	_catalogue[wearer] = files
	return files


func style_at(slot: int) -> String:
	return choices[slot].get_file().get_basename().substr(5) if slot > 0 and slot < choices.size() else ""


func find_style(style: String) -> int:
	if style.is_empty():
		return 0
	var path: String = _inventory(_wearer).get(style, "")
	return -1 if path.is_empty() else choices.find(path)


func remember(next: int) -> void:
	index = next
	if IDS.has(_slug):
		set_preferred(_slug, effective)


func label() -> String:
	return title(_slug, effective)


static func category(style: String) -> Category:
	if style.is_empty():
		return Category.ALL
	if style.begins_with("0002-"):
		return Category.SCHOOL
	if COMMON.has(style):
		return Category.SPORT
	return Category.CASUAL if style.ends_with("-90") else Category.RACE


static func title(slug: String, style: String) -> String:
	if style.is_empty():
		return I18n.t("campus.wardrobe.original")
	if COMMON.has(style):
		var item := I18n.t("campus.wardrobe." + style)
		if IDS.get(slug) == "1009" and style == "0002-00":
			return I18n.t("campus.wardrobe.trial", [item])
		return item
	var who := ""
	match style.left(4):
		"1028": who = I18n.character("hishi-akebono")
		"1030": who = I18n.character("rice-shower")
		"1134", "1135": who = I18n.t("campus.wardrobe." + style.left(4))
	var caption := I18n.t("campus.wardrobe.casual") if style.ends_with("-90") else I18n.t("campus.wardrobe.race", [RACES.get(style, 0)])
	return caption if who.is_empty() else who + " · " + caption


func variant(next: int) -> Node3D:
	if next <= 0 or next >= choices.size():
		return null
	var prepared := Prepared.new(_slug, _wearer, style_at(next), choices[next])
	prepared.decode()
	return prepared.instantiate(true)


func prepare(slug: String, style: String) -> Prepared:
	var path: String = catalogue(slug).get(style, "") if not style.is_empty() else ""
	return Prepared.new(slug, IDS.get(slug, ""), style, path)


# Blocking entry point for consumers building a scene before playback starts.
func instantiate(slug: String, style: String, in_world := true) -> Node3D:
	var prepared := prepare(slug, style)
	prepared.decode()
	var model := prepared.instantiate(in_world)
	if not model and not style.is_empty():
		return Roster.instantiate_in_world(slug) if in_world else Roster.instantiate(slug)
	return model


# Each request owns its importer. Only decode() can run on a worker.
class Prepared:
	var slug: String
	var style: String
	var _animated: bool
	var _rig: Roster.SharedRig

	func _init(key: String, wearer: String, outfit: String, path: String) -> void:
		slug = key
		style = outfit
		_animated = FITTED.has(wearer) and not COMMON.has(style)
		if style.is_empty():
			_rig = Roster.shared_rig(slug)
		elif not path.is_empty() and Assets.is_glb(path):
			_rig = Roster.SharedRig.new(slug, path)

	func decode() -> void:
		if _rig:
			_rig.decode()

	func instantiate(in_world: bool) -> Node3D:
		if style.is_empty():
			if in_world:
				return Roster.instantiate_in_world(slug, _rig)
			return _rig.instantiate() if _rig else Roster.instantiate(slug)
		if not _rig:
			return null
		var model := _rig.instantiate()
		if not model:
			return null
		var rigs := model.find_children("*", "Skeleton3D", true, false)
		var clips := model.find_children("*", "AnimationPlayer", true, false)
		var valid := rigs.size() == 1 and Roster.compatible(rigs[0])
		if _animated:
			valid = valid and clips.size() == 1 and clips[0].has_animation("Walk") and clips[0].has_animation("Run")
		if not valid:
			model.free()
			return null
		for player: AnimationPlayer in clips:
			player.active = false
		model.set_meta("wardrobe_style", style)
		model.set_meta("wardrobe_variant", _animated)
		if in_world:
			Roster.CharacterMaterials.apply(model)
		return model
