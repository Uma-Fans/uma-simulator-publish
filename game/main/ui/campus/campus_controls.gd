## The campus sheet owns its pointer while visible. Book handles Escape first.
extends ColorRect

signal dismissed

const I18n := preload("res://game/main/i18n/i18n.gd")
const UI := preload("res://game/main/ui/shared/widgets.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const MOVEMENT := [
	["W A S D", "campus.help.move"],
	["Shift", "campus.help.run"],
	["campus.help.rmb", "campus.help.accel"],
	["campus.jump", "campus.help.jump"],
	["C", "campus.help.climb"],
	["F", "campus.help.greet"],
	["E", "campus.help.use"],
	["R", "campus.help.reset"],
]
const SHORTCUTS := [
	["Alt", "campus.help.cursor"],
	["Esc", "campus.help.escape"],
	["G / Shift+G", "campus.help.destination"],
	["V", "campus.help.guide"],
	["T", "campus.help.time"],
	["B / O", "campus.help.menus"],
	["1 – 4", "campus.help.slots"],
	["Tab / P", "campus.help.roster"],
	["Ctrl+J", "campus.wardrobe.title"],
]


func _ready() -> void:
	name = "ControlsSheet"
	color = Color("51391b66")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	I18n.events.language_changed.connect(_build)
	_build()


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var centre := CenterContainer.new()
	add_child(centre)
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var sheet := UI.card(centre, UI.CREAM, 18, false, 13)
	sheet.custom_minimum_size.x = 806
	var title := UI.heading(sheet, Icons.mark("controls"), I18n.t("campus.help.title"), 25)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	var columns := UI.row(sheet, 16)
	_group(columns, I18n.t("campus.help.motion"), Icons.SHOE, MOVEMENT)
	_group(columns, I18n.t("campus.help.shortcuts"), Icons.BOOK, SHORTCUTS)
	var footer := UI.row(sheet)
	UI.text(footer, I18n.t("campus.help.footer"), 15, UI.GREY, true)
	UI.stretch(footer)
	var close := UI.button(footer, I18n.t("campus.help.close"), dismissed.emit, UI.Tone.ACTION)
	close.custom_minimum_size.x = 151
	close.focus_mode = FOCUS_NONE


func _group(parent: Node, title: String, art: Texture2D, bindings: Array) -> void:
	var group := UI.card(parent, UI.WHITE, 14, true, 9)
	var top := UI.row(group)
	UI.icon(top, art, 31)
	UI.text(top, title, 19, UI.GREEN, true)
	for entry: Array in bindings:
		var line := UI.row(group, 12)
		var key_name: String = entry[0]
		var key := UI.centered(line, I18n.t(key_name) if key_name.begins_with("campus.") else key_name, 15)
		key.custom_minimum_size = Vector2(112, 31)
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key.add_theme_stylebox_override("normal", UI.Style.keycap())
		UI.text(line, I18n.t(entry[1]), 16, UI.INK)
