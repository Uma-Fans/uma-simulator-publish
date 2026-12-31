## Only course signs use this Godot translation domain. Label3D re-translates
## on locale changes and on lap updates, keeping the raw course labels intact.
extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Race := preload("res://game/main/i18n/race.gd").TEXT
const Venues := preload("res://game/main/i18n/venues.gd").TEXT
const DOMAIN := &"academy_race_signs"
const FORMATS := ["race.sign.finish", "race.sign.stand", "race.sign.gate"]
static var _translations: Array[Translation] = []
static var _max_laps := 0


static func attach(parent: Node, laps: int) -> void:
	if _translations.is_empty():
		_register()
	if laps > _max_laps:
		for n in range(_max_laps + 1, laps + 1):
			var row: Array = Race["race.sign.lap" if n == 1 else "race.sign.laps"]
			for i in _translations.size():
				_translations[i].add_message(row[1] % n, row[i] % n)
		_max_laps = laps
	for label: Label3D in parent.find_children("*", "Label3D", true, false):
		# Gate numbers and the digital timer retain their existing typefaces.
		if label.text.replace(":", "").is_valid_float():
			continue
		label.font = Style.font(900)
		label.set_translation_domain(DOMAIN)


static func _register() -> void:
	var domain := TranslationServer.get_or_add_domain(DOMAIN)
	for i in I18n.LANGUAGES.size():
		var translation := Translation.new()
		translation.locale = I18n.LANGUAGES[i]
		translation.add_message(Race["race.series"][1], Race["race.series"][i])
		for names: Array in Venues.values():
			var token: String = names[1].to_upper()
			var name: String = names[i].to_upper()
			translation.add_message(token, name)
			for key: String in FORMATS:
				translation.add_message(Race[key][1] % token, Race[key][i] % name)
		_translations.append(translation)
		domain.add_translation(translation)
