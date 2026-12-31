extends Control

const I18n := preload("res://game/main/i18n/i18n.gd")
const StatValues := preload("res://game/main/apis/catalog/models/Stats.gd")
const Aptitudes := preload("res://game/main/apis/catalog/models/Aptitudes.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const KEYS := ["speed", "stamina", "power", "guts", "wit"]
const COLOURS := [Color("309de0"), Color("ed5864"), Color("ea9025"), Color("ec5796"), Color("44ae84")]
const GRADES := {
	"S": Color("c18100"), "A": Color("e53542"), "B": Color("f28212"), "C": Color("ad8804"),
	"D": Color("3caa55"), "E": Color("188ac2"), "F": Color("8e65cb"), "G": Color("897b79"),
}
const GROUPS := [
	["surface", "turf", "dirt"],
	["distance", "sprint", "mile", "medium", "long"],
	["style", "frontRunner", "paceChaser", "lateSurger", "endCloser"],
]

var values: StatValues
var growth: StatValues
var aptitudes: Aptitudes


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	if not aptitudes:
		_stats()
	else:
		_grades()


func _stats() -> void:
	var width := (size.x + 5) / 5.0
	for i in KEYS.size():
		var key: String = KEYS[i]
		var colour: Color = COLOURS[i]
		var x := roundf(i * width)
		var w := roundf((i + 1) * width) - x - 5
		var tile := Style.box(colour.lerp(Style.WHITE, .92), 11)
		tile.set_border_width_all(1)
		tile.border_width_bottom = 3
		tile.border_color = colour.lerp(Style.WHITE, .48)
		draw_style_box(tile, Rect2(x, 0, w, size.y))
		Style.ribbon(self, Rect2(x, 0, w, 29), colour.lightened(.22), colour)
		var label := I18n.term("stat", key)
		var font := Style.font(950)
		var px := 15 if w > 94 else 13
		while px > 11 and font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 29 > w:
			px -= 1
		var left := x + .5 * (w - font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x - 27)
		draw_texture_rect(Icons.stat(i), Rect2(left, 1, 26, 26), false)
		var at := Vector2(left + 27, 19).round()
		Style.outlined(self, at, label, px, colour.darkened(.27), Style.WHITE, -1, 3)
		var number := str(int(values[key]))
		draw_string(Style.font(1000), Vector2(x, 60 if not growth else 54), number,
				HORIZONTAL_ALIGNMENT_CENTER, w, 28, Style.INK)
		if growth:
			var bonus := int(growth[key])
			var growth_rect := Rect2(roundf(x + w / 2) - 29, 59, 58, 21)
			var chip := Style.box(Color("ddf9aa") if bonus else Color("ffffffaa"), 10)
			if bonus:
				chip.set_border_width_all(1)
				chip.border_color = Color("afd76c")
			draw_style_box(chip, growth_rect)
			draw_string(font, Vector2(x, 75), "+%d%%" % bonus if bonus else "–",
					HORIZONTAL_ALIGNMENT_CENTER, w, 14, Style.GREEN if bonus else Style.MUTED)


func _grades() -> void:
	var column := (size.x - 90) / 4.0
	for i in GROUPS.size():
		var group: Array = GROUPS[i]
		var y := i * 39
		draw_style_box(Style.box(Style.CREAM, 9), Rect2(0, y, size.x, 35))
		draw_style_box(Style.box(Color("eee1d5"), 9), Rect2(0, y, 89, 35))
		draw_string(Style.font(900), Vector2(0, y + 23), I18n.t("career." + group[0]), HORIZONTAL_ALIGNMENT_CENTER, 89, 15, Style.INK)
		for j in range(1, group.size()):
			var key: String = group[j]
			var grade: String = aptitudes[key]
			var x := roundf(90 + (j - 1) * column)
			var label := I18n.t("career.short." + key) if i == 2 else I18n.term(group[0], key.capitalize())
			var px := 15 if column >= 94 else 13
			draw_string(Style.font(760), Vector2(x, y + 23), label, HORIZONTAL_ALIGNMENT_CENTER, column - 32, px, Style.INK)
			badge(self, Vector2(x + column - 36, y + 2).round(), grade)


static func badge(canvas: CanvasItem, top_left: Vector2, grade: String) -> void:
	var hue: Color = GRADES.get(grade, Style.MUTED)
	var bright := Style.GOLD if grade == "S" else hue.lightened(.36)
	Style.ribbon(canvas, Rect2(top_left, Vector2(32, 31)), bright, hue)
	Style.outlined(canvas, top_left + Vector2(0, 22), grade, 21, hue.darkened(.26), Style.WHITE, 32, 3)
