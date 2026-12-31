## Original lettering shared by the title screen and the career welcome panel.
extends Control

const I18n := preload("res://game/main/i18n/i18n.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const DESIGN := Vector2(580, 322)


func _ready() -> void:
	I18n.events.language_changed.connect(queue_redraw)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _draw() -> void:
	var ratio := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	if ratio <= 0:
		return
	var centre := size * .5
	draw_set_transform(centre, -.058, Vector2.ONE * ratio)
	# The gold double track wraps behind the lower word.
	var bow := PackedVector2Array()
	for i in 65:
		var t := i / 32.0 - 1
		bow.append(Vector2(242 * t, 118 - 48 * t * t))
	draw_polyline(bow, Style.WHITE, 25, true)
	draw_polyline(bow, Color("e87d12"), 17, true)
	draw_polyline(bow, Style.GOLD, 12, true)
	draw_polyline(bow, Color("fff9cc"), 2, true)
	for side in [-1, 1]:
		for i in 3:
			var near := Vector2(side * (61 + i * 11), -89 - 13 * i)
			var far := Vector2(side * (147 - i * 12), -99 - 15 * i)
			draw_line(near, far, Style.WHITE, 9, true)
			draw_line(near, far, [Style.GRASS, Style.GOLD, Style.PINK][i], 4, true)
	_stamp(Icons.CREST, Vector2(0, -107), 107)
	_stamp(Icons.mark("star"), Vector2(-212, -74), 43)
	_stamp(Icons.mark("star"), Vector2(214, -46), 56)
	_stamp(Icons.mark("glint"), Vector2(246, -88), 35)
	_stamp(Icons.mark("glint"), Vector2(-237, -34), 32)
	_stamp(Icons.mark("star"), Vector2(0, 122), 46)
	# Slight forward lean, with a white cutout edge.
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT.rotated(-.058) * ratio,
			Vector2(-.12, 1).rotated(-.058) * ratio, centre))
	# CJK glyphs occupy most of the em square above and below the baseline.
	var latin := I18n.language() == "en"
	_word(I18n.t("title.tracen"), -3 if latin else -5, 99 if latin else 83, Color("91dc16"), Color("389712"), Color("227f1c"))
	_word(I18n.t("title.academy"), 82 if latin else 87, 93 if latin else 88, Color("ff76ab"), Color("f63482"), Color("c91b62"))
	draw_set_transform(Vector2.ZERO)


func _word(value: String, baseline: int, px: int, light: Color, ink: Color, edge: Color) -> void:
	var start := Vector2(-290, baseline)
	var cjk := I18n.language() != "en"
	var face := Style.font(840 if cjk else 1000)
	for layer in [[9, 20, Color("87522755")], [5, 19, Style.WHITE], [0, 19, Style.WHITE],
			[4, 10, edge], [0, 9, edge], [0, 4, Style.WHITE]]:
		var thickness := roundi(layer[1] * .68) if cjk else int(layer[1])
		draw_string_outline(face, start + Vector2(0, layer[0]), value, HORIZONTAL_ALIGNMENT_CENTER,
				580, px, thickness, layer[2])
	draw_string(face, start, value, HORIZONTAL_ALIGNMENT_CENTER, 580, px, ink)
	# A fine, lighter face sits just above the main colour like raised enamel.
	draw_string(face, start + Vector2.UP * (1 if cjk else 2), value, HORIZONTAL_ALIGNMENT_CENTER, 580, px, light.lerp(ink, .4))


func _stamp(icon: Texture2D, centre: Vector2, side: float) -> void:
	var span := Vector2.ONE * side
	draw_texture_rect(icon, Rect2(centre - span * .5, span), false)
