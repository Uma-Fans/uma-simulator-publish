extends Control

const Style := preload("res://game/main/ui/shared/style.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const TRACK := preload("res://art/ui/summer-track.png")
const TOP := 68
const DOCK := 80

var title := ""
var navigation := false
var wash := .7


func _draw() -> void:
	var scale_factor := maxf(size.x / TRACK.get_width(), size.y / TRACK.get_height())
	var area := TRACK.get_size() * scale_factor
	draw_texture_rect(TRACK, Rect2((size - area) / 2, area), false)
	_gradient(Rect2(Vector2.ZERO, size), Color("f8fff1", wash * .87), Color("fff9ee", wash))
	if navigation:
		var y := size.y - DOCK
		var dock := Style.surface(Style.CREAM, 22)
		dock.corner_radius_bottom_left = 0
		dock.corner_radius_bottom_right = 0
		dock.border_color = Style.LIME
		dock.shadow_offset = Vector2(0, -3)
		draw_style_box(dock, Rect2(-2, y, size.x + 4, DOCK + 3))
		draw_rect(Rect2(0, size.y - 5, size.x, 5), Style.LIME)
		for side in [0, size.x - 18]:
			draw_texture_rect(Icons.mark("glint"), Rect2(side, y + 31, 18, 18), false)
	_header()


func _header() -> void:
	var w := size.x
	draw_rect(Rect2(0, 0, w, TOP + 4), Style.SHADE)
	draw_rect(Rect2(0, 0, w, TOP), Style.WHITE)
	_gradient(Rect2(0, 0, w, TOP - 2), Color("fffef9"), Color("f6efe3"))
	draw_rect(Rect2(0, TOP - 3, w, 3), Style.LIME)
	var end := maxf(374, Style.font(1000).get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 31).x + 169)
	var shape := PackedVector2Array([Vector2.ZERO, Vector2(end, 0), Vector2(end - 46, TOP - 2), Vector2(0, TOP - 2)])
	var high := Style.GRASS
	var low := Style.TURF
	draw_polygon(shape, PackedColorArray([high, high, low, low]))
	draw_line(shape[1], shape[2], Style.RIM, 3, true)
	draw_line(Vector2(0, 3), Vector2(end - 4, 3), Color("ffffff66"), 3, true)
	for i in 4:
		for j in 6:
			if (i + j) % 2 == 0:
				_slash(end - 131 + j * 17 - 12 * i, i * 16, 17, 16, Color("ffffff37"))
	_slash(end + 2, 0, 9, TOP - 2, Style.GOLD)
	_slash(end + 17, 0, 5, TOP - 2, Style.PINK)
	draw_texture_rect(Icons.CREST, Rect2(18, 2, 62, 62), false)
	var at := Vector2(88, 44)
	Style.outlined(self, at + Vector2.DOWN * 2, title, 31, Style.GREEN, Style.GREEN, -1, 6)
	Style.outlined(self, at, title, 31, Style.GREEN, Style.WHITE, -1, 5)


func _slash(x: float, y: float, w: float, h: float, colour: Color) -> void:
	var shift := h * .73
	draw_colored_polygon(PackedVector2Array([Vector2(x, y), Vector2(x+w, y),
			Vector2(x+w-shift, y+h), Vector2(x-shift, y+h)]), colour)


func _gradient(rect: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y)]), PackedColorArray([top,top,bottom,bottom]))
