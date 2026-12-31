## UI language is independent of the OS locale, save data and server connection.
extends RefCounted

const Contracts := preload("res://game/main/apis/contracts.gd")
const Errors := preload("res://game/main/i18n/errors.gd")
const DEFAULT := "zh_CN"
const LANGUAGES := [DEFAULT, "en", "ja"]
const NAMES := ["简体中文", "English", "日本語"]
const WEATHER := ["Sunny", "Cloudy", "Rainy", "Snowy"]
const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]
# Each key owns all three translations, in LANGUAGES order. These resources
# travel in the PCK without the source datasets or extra export filters.
const TABLES := [
	preload("res://game/main/i18n/campus/campus.gd").TEXT,
	preload("res://game/main/i18n/campus/campus_activities.gd").TEXT,
	preload("res://game/main/i18n/campus/campus_landmarks.gd").TEXT,
	preload("res://game/main/i18n/campus/campus_wardrobe.gd").TEXT,
	preload("res://game/main/i18n/career/career.gd").TEXT,
	preload("res://game/main/i18n/career/career_pages.gd").TEXT,
	preload("res://game/main/i18n/career/career_races.gd").TEXT,
	preload("res://game/main/i18n/career/career_training.gd").TEXT,
	preload("res://game/main/i18n/career/career_workouts.gd").TEXT,
	preload("res://game/main/i18n/characters.gd").TEXT,
	Errors.TEXT,
	preload("res://game/main/i18n/interface.gd").TEXT,
	preload("res://game/main/i18n/race.gd").TEXT,
	preload("res://game/main/i18n/skills.gd").TEXT,
	preload("res://game/main/i18n/terms.gd").TEXT,
	preload("res://game/main/i18n/venues.gd").TEXT,
]

class Events:
	signal language_changed

static var events := Events.new()
static var _column := 0
static var _rows := _index()


static func _index() -> Dictionary:
	var rows := {}
	for table: Dictionary in TABLES:
		rows.merge(table)
	rows.make_read_only()
	return rows


static func language() -> String:
	return LANGUAGES[_column]


static func set_language(code: String) -> void:
	var next := maxi(0, LANGUAGES.find(code))
	var changed := next != _column
	_column = next
	TranslationServer.set_locale(language())
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		tree.root.title = t("title.window")
	if changed:
		events.language_changed.emit()


static func t(key: String, args: Array = []) -> String:
	if not _rows.has(key):
		push_error("Missing translation: " + key)
		return "⟦%s⟧" % key
	var value: String = _rows[key][_column]
	return value if args.is_empty() else value % args


static func term(group: String, value: Variant) -> String:
	# The wire format uses one-based integers for these two enums.
	if value is int and value >= 1 and value <= 4:
		if group == "weather":
			value = WEATHER[value - 1]
		elif group == "season":
			value = SEASONS[value - 1]
	return t(group + "." + str(value))


static func character(slug: String) -> String:
	var key := "character." + slug
	# Optional local models may come from outside the pinned roster.
	return t(key) if _rows.has(key) else slug


static func venue(token: String) -> String:
	return t("venue." + token)


static func landmark(id: String) -> String:
	return t("landmark." + id)


static func skill_name(id: int) -> String:
	var key := "skill.%d.name" % id
	return t(key) if _rows.has(key) else t("skill.unknown", [id])


static func skill_description(id: int) -> String:
	var key := "skill.%d.description" % id
	return t(key) if _rows.has(key) else t("skill.unavailable")


static func error(code: String) -> String:
	return t("error." + code) if _rows.has("error." + code) else t("error.Internal")


# Only the presentation layer translates errors. Raw details remain intact in
# Transport, LocalServer and RaceExit for recovery, logging and protocol tests.
static func problem(code: String, detail: String) -> String:
	if detail.begins_with("career.server.") and _rows.has(detail):
		return t(detail)
	if detail.begins_with("Incompatible save."):
		return t("connection.save")
	if detail.begins_with("Unexpected server response ("):
		return t("connection.response", [detail.get_slice("(", 1).to_int()])
	if detail.begins_with("Update the game and server together."):
		return t("connection.protocol", [Contracts.PROTOCOL])
	# Protocol 3 supplies no separate reason ID for these diagnostics.
	for key: String in Errors.TEXT:
		if key.begins_with("connection.") and detail == Errors.TEXT[key][LANGUAGES.find("en")]:
			return t(key)
	return error(code)
