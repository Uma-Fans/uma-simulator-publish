extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")
const StatValues := preload("res://game/main/apis/catalog/models/Stats.gd")
const Runner := preload("res://game/main/apis/career/models/RunnerRecord.gd")
const UI := preload("res://game/main/career/desk_ui.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const Meter := preload("res://game/main/ui/shared/meter.gd")


static func show(parent: Node, record: Runner) -> void:
	var line := UI.row(parent, 10)
	UI.icon(line, Icons.mark("heart"), 32)
	UI.text(line, I18n.t("career.energy"), 18, UI.INK, true)
	var energy := int(record.energy)
	Meter.add(line, Meter.Kind.ENERGY, energy)
	UI.text(line, "%d / 100" % energy, 17, UI.INK if energy > 20 else Style.BERRY, true)
	var badge := PanelContainer.new()
	badge.tooltip_text = I18n.t("career.points")
	badge.add_theme_stylebox_override("panel", Style.gloss(Color("ffffe5"), Color("ffe490"), Color("e59724")))
	line.add_child(badge)
	var points := UI.row(badge, 6)
	UI.icon(points, Icons.SKILLS, 28)
	UI.text(points, I18n.t("career.sp", [record.points]), 18, Style.BROWN, true)


# Use spare height on tall displays without changing the minimum size of
# the form or pushing training and entry buttons past the bottom dock.
static func current_stats(parent: Control, record: Runner, growth: StatValues = null) -> void:
	var space := UI.stretch(parent)
	var sheet := UI.column(space, 10)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.heading(sheet, Icons.RUNNERS, I18n.t("career.current_stats"), 17)
	if not growth:
		show(sheet, record)
	UI.stats(sheet, record.stats, growth)
	var fit := func() -> void:
		sheet.visible = space.size.y >= sheet.get_combined_minimum_size().y + 14
	space.resized.connect(fit)
	fit.call()


static func rewards(parent: Node, gains: StatValues, points: int, energy: int) -> void:
	var strip := UI.row(parent, 14)
	for i in UI.STATS.size():
		var stat: String = UI.STATS[i]
		if int(gains[stat]) > 0:
			_reward(strip, Icons.stat(i), "%s +%d" % [I18n.term("stat", stat), gains[stat]], UI.INK)
	_reward(strip, Icons.SKILLS, I18n.t("career.sp_delta", [points]), UI.AMBER)
	_reward(strip, Icons.mark("heart"), I18n.t("career.energy_delta", [energy]), UI.GREEN if energy > 0 else UI.INK)


static func _reward(parent: Node, texture: Texture2D, caption: String, colour: Color) -> void:
	var line := UI.row(parent, 4)
	UI.icon(line, texture, 30)
	UI.text(line, caption, 16, colour, true)
