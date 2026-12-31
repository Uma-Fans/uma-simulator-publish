## Check the source-to-display mapping offline, then switch real, already open UI.
extends "res://tools/walk/walk_driver.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const Book := preload("res://game/main/career/book.gd")
const Hud := preload("res://game/main/racing/race_hud.gd")
const Approach := preload("res://game/main/career/workouts/exercises/approach.gd")
const Contracts := preload("res://game/main/apis/contracts.gd")
const Weather := preload("res://game/main/apis/race/models/Weather.gd")
const Limits := preload("res://game/main/apis/race/RaceConstants.gd")
const GROUPS := {
	"ActionKind": "action", "CareerStatus": "status", "DrillAction": "drill",
	"TrainingMode": "mode", "ActivityKind": "activity", "Direction": "direction",
	"Distance": "distance", "Grade": "grade", "Stage": "stage", "Style": "style",
	"Surface": "surface", "ErrorCode": "error", "AttemptStatus": "attempt",
	"Condition": "condition", "Phase": "phase", "DecisionReason": "decision",
}
# Obvious traditional forms in the pinned sources and interface vocabulary.
# Ambiguous forms and Japanese place names such as 阪神 are deliberately excluded.
const TRADITIONAL := "週無聲鈴黃麥樹車魯徵亞馬遜賽場訓練體設語簡學園彎轉態隊領頭後動長衝發續較變強開終選擇戰達飛雲鈕臺灣賢氣麗數愛織驥龍鷹駿樂溫將濤鑽雙渦輪劇島館橋澤聖爾離時點條競讓檔風閃級臨願維顯預覽鍵盤擊標調確儲這與關畫質應該備請錯誤連線網讀進搶對難書歸錄見訊機險餘題庫頂啟間眾獎"
var _rows := {}
var _groups := {}
var _literal := RegEx.create_from_string('I18n[.]t[(]"([^"]+)"\\s*[,)]')
var _key_literal := RegEx.create_from_string('"([a-z]+[.][a-zA-Z0-9._-]*[a-zA-Z0-9_])"')
var _path := "user://language-check-%d.cfg" % OS.get_process_id()


func _run() -> void:
	_check(I18n.language() == "zh_CN" and Settings.new().language == "zh_CN", "Chinese by default")
	_dictionaries()
	_call_sites("res://game/main/")
	_catalog()
	_enums()
	_landmarks()
	_field_courses()
	_preferences()
	if failed == 0:
		await _live_ui()
	if FileAccess.file_exists(_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))
	print("I18n: %d/%d checks passed, %d keys × 3 languages." % [checks - failed, checks, _rows.size()])
	quit(int(failed > 0))


func _dictionaries() -> void:
	var fields := RegEx.create_from_string("%[-+0-9.]*[dfs%]")
	var traditional := RegEx.create_from_string("[" + TRADITIONAL + "]")
	for table: Dictionary in I18n.TABLES:
		for key: String in table:
			_check(not _rows.has(key) and not key.is_empty(), "Unique " + key)
			var row: Array = table[key]
			_check(row.size() == 3, "Column count " + key)
			if row.size() != 3:
				continue
			_rows[key] = row
			_groups[key.get_slice(".", 0)] = true
			var expected := _formats(fields, row[0])
			for text: String in row:
				_check(not text.strip_edges().is_empty() and _formats(fields, text) == expected,
						"Missing or mismatched parameters in " + key)
			_check(not traditional.search(row[0]), "Traditional form in " + key + " " + row[0])
	for key in ["race.mode.style_cruise", "race.control.rmb_accel", "race.control.lmb_decel",
			"race.action.accelerate", "race.action.decelerate"]:
		_check(_rows.has(key), "Reserved control " + key)


func _formats(fields: RegEx, text: String) -> Array[String]:
	var result: Array[String] = []
	for field in fields.search_all(text):
		result.append(field.get_string())
	return result


func _call_sites(directory: String) -> void:
	# Include keys held in button lists, deferred messages and ternaries.
	for file in DirAccess.get_files_at(directory):
		if file.ends_with(".gd"):
			var source := FileAccess.get_file_as_string(directory.path_join(file))
			var used := {}
			for hit in _literal.search_all(source):
				used[hit.get_string(1)] = true
			for hit in _key_literal.search_all(source):
				var key := hit.get_string(1)
				# A file name appended to a directory (e.g. ROOT + "race.res")
				# can share a translation prefix. Direct I18n.t calls stay checked.
				if key.ends_with(".res") and source.left(hit.get_start()).strip_edges().ends_with("+"):
					continue
				if _groups.has(key.get_slice(".", 0)):
					used[key] = true
			for key: String in used:
				_check(_rows.has(key), file + " refers to " + key)
	for sub in DirAccess.get_directories_at(directory):
		if sub != "i18n":
			_call_sites(directory.path_join(sub))


func _source(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string("res://" + path))


func _catalog() -> void:
	# Mirror the pinned v1 selection, including Calstone's dependent skill.
	var roster: Array = _source("design/mechanism/roster/roster_characters.json")
	var slugs := {}
	var skills := {}
	for profile: Dictionary in roster:
		var key: String = "character." + profile.slug
		slugs[profile.slug] = true
		_check(_rows.has(key) and _rows[key][1] == profile.character.name_en
				and _rows[key][2] == profile.character.name_ja, key)
		var card: Variant = profile.matched_card
		if card != null:
			for id in card.skills_innate + card.get("skills_unique", []):
				skills[int(id)] = true
			if card.card_id == 112001:
				skills[203071] = true
	_check(slugs.size() == 39 and skills.size() == 120, "v1 roster and skill selection")
	_check(_rows["character.special-week"][0] == "特别周" and _rows["character.tokai-teio"][0] == "东海帝王",
			"Reviewed Chinese names")
	var source_count := 0
	for item: Dictionary in _source("design/mechanism/gametora/skills.json"):
		var id := int(item.id)
		if not skills.has(id):
			continue
		source_count += 1
		var label := "skill.%d.name" % id
		var description := "skill.%d.description" % id
		_check(_rows.has(label) and _rows[label][1] == item.get("name_en", item.enname)
				and _rows[label][2] == item.jpname, label)
		_check(_rows.has(description) and _rows[description][2] == item.jpdesc
				and _rows[description][0] != _rows[description][1], description)
		_check(Hud.SkillIcon.DESIGNS.has(id), "Skill art for " + str(id))
	_check(source_count == 120, "Selected skills in GameTora")
	var venues := {}
	for track: Dictionary in _source("design/mechanism/gametora/racetracks_extended.json"):
		var key: String = "venue." + track.name_en
		venues[int(track.id)] = key
		_check(_rows.has(key) and _rows[key][1] == track.name_en and _rows[key][2] == track.name_ja, key)
	var courses := {}
	var tracks: Array = _source("design/mechanism/gametora/racetracks.json")
	for track: Dictionary in tracks:
		for course: Dictionary in track.courses:
			_check(venues.has(int(track.id)) and _rows.has(venues[int(track.id)]), "Course " + str(course.id))
			courses[course.id] = true
	_check(courses.size() == 138 and venues.size() == 48, "All v1 courses and extended venues")
	print("Profiles %d, skills %d, venues %d (%d with courses), courses %d" %
			[slugs.size(), source_count, venues.size(), tracks.size(), courses.size()])


func _enums() -> void:
	for type: String in Contracts.TYPES:
		if not Contracts.TYPES[type] is Array:
			continue
		_check(GROUPS.has(type), "Missing enum group " + type)
		for value: String in Contracts.TYPES[type]:
			var key: String = GROUPS[type] + "." + value
			_check(_rows.has(key), key)
	for stat: String in Contracts.TYPES.Stats:
		_check(_rows.has("stat." + stat), stat)
	for mood in ["Great", "Good", "Normal", "Bad", "Awful"]:
		_check(_rows.has("mood." + mood), mood)
	for weather: int in Weather.Value.values():
		_check(_rows.has("weather." + I18n.WEATHER[weather - 1]), "Weather " + str(weather))
	for season: int in Limits.SEASONS:
		_check(_rows.has("season." + I18n.SEASONS[season - 1]), "Season " + str(season))


func _landmarks() -> void:
	var points: Dictionary = _source("backend/src/main/resources/campus-venues.json")
	var count := _check_points(points.layouts[str(int(points.current))])
	_check(count == 37, "Campus layout point count")
	for activity: Dictionary in _source("backend/src/main/resources/activities.json"):
		_check(_rows.has("landmark." + activity.facility), activity.facility)
	for place: String in Book.Guide.PLACES:
		_check(_rows.has("landmark." + place), place)
	for place: String in Approach.PLACES.values():
		_check(_rows.has("landmark." + place), place)


func _field_courses() -> void:
	# Protocol 3 only sends strings for prompts and books. A single shuffled
	# fixture sees half the quiz bank, so check all authored strings at source.
	var source := FileAccess.get_file_as_string("res://backend/src/main/scala/services/training/utils/FieldCourses.scala")
	var phrases := RegEx.create_from_string('"([^"]+)"')
	var prompts := {}
	var books := {}
	for hit in phrases.search_all(source):
		var phrase := hit.get_string(1)
		if _rows.has("career.workouts.prompt." + phrase):
			prompts[phrase] = true
		else:
			_check(_rows.has("career.workouts.book." + phrase), "Unmapped field text " + phrase)
			books[phrase] = true
	_check(prompts.size() == 17 and books.size() == 26, "Exercise prompts, quiz questions and book titles")


func _check_points(value: Variant) -> int:
	var count := 0
	if value is Dictionary:
		if value.has("id"):
			_check(_rows.has("landmark." + value.id), value.id)
			count += 1
		for child in value.values():
			count += _check_points(child)
	elif value is Array:
		for child in value:
			count += _check_points(child)
	return count


func _preferences() -> void:
	var saved := Settings.new()
	for code: String in I18n.LANGUAGES:
		saved.language = code
		_check(saved.save_file(_path) == OK, "Save " + code)
		var loaded := Settings.new()
		_check(loaded.read_file(_path) and loaded.language == code, "Load " + code)
	var legacy := ConfigFile.new()
	legacy.set_value("camera", "sensitivity", 67)
	for value in [null, "fr", 42]:
		if value != null:
			legacy.set_value("general", "language", value)
		saved.language = "ja"
		_check(legacy.save(_path) == OK and saved.read_file(_path) and saved.language == "zh_CN"
				and saved.sensitivity == 67, "Legacy or invalid language")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_path))
	_check(not saved.read_file(_path) and saved.language == "zh_CN", "Missing file")


func _fonts() -> void:
	var first := Style.JAPANESE if I18n.language() == "ja" else Style.CHINESE
	var characters := {}
	var column := I18n.LANGUAGES.find(I18n.language())
	for row: Array in _rows.values():
		for glyph: String in row[column]:
			if glyph.unicode_at(0) >= 0x3000:
				characters[glyph] = true
	for face: Font in [Style.font(950), Style.academy_theme().default_font,
			Style.academy_theme().get_font("font", "TooltipLabel")]:
		_check(face is FontVariation and face.base_font == Style.FACE and face.fallbacks.size() == 2, "Nunito and two CJK fallbacks")
		for i in 2:
			var cjk: SystemFont = face.fallbacks[i].base_font
			var names := first if i == 0 else Style.CHINESE if first == Style.JAPANESE else Style.JAPANESE
			_check(cjk.font_names == PackedStringArray(names), "CJK order " + I18n.language())
		for sample in ["特别周", "トレセン学園", "Tracen 123"]:
			_check(face.get_string_size(sample, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x > 0, sample)
		# A missing-glyph box has nonzero width too. Check the actual regional
		# faces on desktop targets, keeping fontless Linux CI usable.
		if OS.get_name() in ["macOS", "Windows"]:
			var missing := ""
			for glyph: String in characters:
				if not face.has_char(glyph.unicode_at(0)):
					missing += glyph
			_check(missing.is_empty(), "Missing glyphs in " + I18n.language() + " " + missing)


func _live_ui() -> void:
	var game := _start_game()
	var book: Book = game.get_node("Career")
	book.settings_file = _path
	book.season.save_root = _path + ".unused"
	await _ticks(5)
	book.screen.show_title()
	var title := book.screen.title
	var race := Hud.new()
	root.add_child(race)
	race.course = Hud.CourseSummary.new({"courseId": 1, "venue": "Tokyo", "length": 1600,
			"surface": "Turf", "distance": "Mile", "direction": "Left", "pathVersion": "test"})
	race.set_conditions(1, 1, "Firm")
	race.countdown = "race.ready"
	var saved := Settings.new()
	for i in 3:
		_check(title._language.get_item_text(i) == I18n.NAMES[i], "Native language selector")
		title._language.item_selected.emit(i)
		await process_frame
		_check(I18n.language() == I18n.LANGUAGES[i] and saved.read_file(_path)
				and saved.language == I18n.language(), "Title shortcut persists")
		_check(title._begin.text == I18n.t("title.begin") and root.title == I18n.t("title.window"), "Live title")
		_check(race.mode_name() == ["按跑法配速", "Style pace", "作戦ペース"][i] and race.countdown == I18n.t("race.ready")
				and race.race_title.begins_with(["东京", "Tokyo", "東京"][i])
				and race.race_subtitle().contains(I18n.term("weather", 1)), "Live race overlay")
		_check(I18n.problem("Unauthorized", "Invalid account or password.") == I18n.t("connection.credentials")
				and I18n.problem("Busy", "unknown") == I18n.error("Busy"), "Error translation")
		_fonts()
	race.queue_free()
	title.career_requested.emit()
	await process_frame
	var address := book._body.find_children("*", "LineEdit", true, false)[0] as LineEdit
	address.text = "https://example.invalid"
	address.grab_focus()
	book.screen.open_settings()
	var page := book.screen.settings
	for i in [0, 1, 2, 1]:
		page._language.item_selected.emit(i)
		await process_frame
		_check(page._draft.language == I18n.LANGUAGES[i] and page._apply_button.text == I18n.t("settings.apply"), "Live settings")
		_check(book.guide.get_node("Career").accessibility_name == I18n.t("campus.career"), "Live campus shortcut")
		var fields := book._body.find_children("*", "LineEdit", true, false)
		_check(fields[0].text == "https://example.invalid" and fields[1].placeholder_text == I18n.t("career.pages.account"),
				"Live career page keeps sign-in draft")
		_check(saved.read_file(_path) and saved.language == "ja", "Preview leaves disk unchanged")
	page._reset.pressed.emit()
	_check(I18n.language() == "zh_CN", "Restore defaults")
	page.cancel()
	await process_frame
	_check(I18n.language() == "ja" and book.state == Book.State.OPEN, "Cancel restores Japanese and book")
	book.screen.open_settings()
	page = book.screen.settings
	page._language.item_selected.emit(0)
	page._apply_button.pressed.emit()
	await process_frame
	_check(saved.read_file(_path) and saved.language == "zh_CN" and book.player.orbit.settings.language == "zh_CN",
			"Apply saves language")
	book.hide_book()
	book.guide.toggle_help()
	for code: String in ["en", "ja", "zh_CN"]:
		I18n.set_language(code)
		await process_frame
		var close := book.guide._sheet.find_children("*", "Button", true, false)[0] as Button
		_check(close.text == I18n.t("campus.help.close"), "Live campus help " + code)
	book.guide.toggle_help()
