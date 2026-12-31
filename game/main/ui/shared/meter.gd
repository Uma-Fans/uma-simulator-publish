## The numeric values belong to the save. Colours and ticks are visual aids.
extends Control

const I18n := preload("res://game/main/i18n/i18n.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const BOND := [Color("44b8f9"), Color("42d4ac"), Style.LIME, Color("ffb427"), Style.PINK]
enum Kind { ENERGY, FRIENDSHIP }

var kind: Kind
var value: int


static func add(parent: Node, type: Kind, amount: int) -> Control:
	var strip := new()
	strip.kind = type
	strip.value = clampi(amount, 0, 100)
	strip.accessibility_name = I18n.t("meter.energy" if type == Kind.ENERGY else "meter.bond", [amount])
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	strip.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	strip.size_flags_vertical = SIZE_SHRINK_CENTER
	strip.size_flags_horizontal = SIZE_EXPAND_FILL
	strip.custom_minimum_size = Vector2(96, 21 if type == Kind.ENERGY else 12)
	parent.add_child(strip)
	return strip


func _draw() -> void:
	if kind == Kind.ENERGY:
		gauge(self, Rect2(Vector2.ZERO, size), value / 100.0)
		return
	var pitch := (size.x + 3) / BOND.size()
	for i in BOND.size():
		var rect := Rect2(roundf(i * pitch), 0, roundf((i + 1) * pitch) - roundf(i * pitch) - 3, size.y)
		var hue: Color = BOND[i]
		var empty := Style.box(hue.lerp(Style.WHITE, .86), 4)
		empty.set_border_width_all(1)
		empty.border_color = hue.lerp(Style.EDGE, .63)
		draw_style_box(empty, rect)
		var fraction := clampf(value / 20.0 - i, 0, 1)
		if fraction > 0:
			rect.size.x *= fraction
			_fill(self, rect, hue, 4)
	if value == 100:
		draw_texture_rect(Icons.mark("star"), Rect2(size.x - 18, -5, 21, 21), false)


static func gauge(canvas: CanvasItem, rect: Rect2, fraction: float) -> void:
	var colour := Style.LIME if fraction > .5 else Style.GOLD if fraction > .2 else Style.PINK
	var radius := ceili(rect.size.y / 2)
	var rail := Style.box(Color("e8ded3"), radius)
	rail.set_border_width_all(2)
	rail.border_color = Color("c7b5a5")
	canvas.draw_style_box(rail, rect)
	var inset := rect.grow(-2)
	var fill := inset
	fill.size.x = roundf(inset.size.x * clampf(fraction, 0, 1))
	if fill.size.x >= 1:
		_fill(canvas, fill, colour, radius)
	for i in range(1, 10):
		var x := roundf(inset.position.x + inset.size.x * i / 10.0)
		canvas.draw_line(Vector2(x, inset.position.y), Vector2(x, inset.end.y),
				Color("ffffffe6") if i == 5 else Color("ffffffa8"), 2 if i == 5 else 1)


static func _fill(canvas: CanvasItem, rect: Rect2, tint: Color, radius: int) -> void:
	var fill := Style.box(tint, radius)
	fill.set_border_width_all(1)
	fill.border_color = tint.darkened(.21)
	canvas.draw_style_box(fill, rect)
	if rect.size.x > 8:
		var light := rect.grow(-2)
		light.size.y = rect.size.y * .28
		canvas.draw_style_box(Style.box(Color("ffffff66"), radius), light)
