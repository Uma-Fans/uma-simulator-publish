## Shared drawing primitives for the campus, field and race HUDs.
extends Control

const Style := preload("res://game/main/ui/shared/style.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const INK := Style.INK
const MUTED := Style.MUTED
const GREEN := Style.GREEN
const WHITE := Style.WHITE
const AMBER := Style.AMBER
const BERRY := Style.BERRY

var _paper := Style.surface(Color("fffef9f3"), 16)
var _key_bg := Style.keycap()
var _key_active := Style.keycap(true)
var _pill := Style.surface(Color("fffef9f5"), 24)


func _ready() -> void:
	Style.I18n.events.language_changed.connect(queue_redraw)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_pill.shadow_size = 3
	_pill.shadow_offset = Vector2(0, 2)


func _card(x: float, y: float, width: float, height: float) -> void:
	draw_style_box(_paper, Rect2(x, y, width, height))


func _capsule(x: float, y: float, width: float, height: float) -> void:
	draw_style_box(_pill, Rect2(x, y, width, height))


func _icon(icon: Texture2D, x: float, y: float, side: float) -> void:
	draw_texture_rect(icon, Rect2(x, y, side, side), false)


static func _clock_mark(hour: int, weather: Node) -> String:
	# Follow what is falling during blends, including when Auto is selected.
	if weather:
		if maxf(weather.rain, weather.snow) > .03:
			return "rain" if weather.rain >= weather.snow else "snow"
		if weather.cloud > .3:
			return "cloudy"
	if hour in [5, 6, 17, 18]:
		return "twilight"
	return "sun" if hour >= 7 and hour < 17 else "moon"


func _time_of_day(x: float, y: float, minute: int, weather: Node) -> void:
	var hour := floori(minute / 60.0)
	_icon(Icons.mark(_clock_mark(hour, weather)), x + 12, y + 10, 28)
	_text(x + 46, y + 31, "%02d:%02d" % [hour, minute % 60], 19, INK, true)


func _span(value: String, px: int, heavy := false) -> float:
	return ceilf(Style.font(950 if heavy else 750).get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)


func _text(x: float, y: float, value: String, px: int, colour := INK, heavy := false, width := -1.0,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var face := Style.font(950 if heavy else 750)
	if width > 0:
		var span := _span(value, px, heavy)
		if span > width:
			px = maxi(12, floori(px * width / span))
			# Long names can still exceed the row at the minimum readable height.
			# Fit the full text horizontally instead of cutting off the final glyphs.
			span = _span(value, px, heavy)
			if span > width:
				draw_set_transform(Vector2(x, y).round(), 0, Vector2(width / span, 1))
				draw_string(face, Vector2.ZERO, value, align, span, px, colour)
				draw_set_transform(Vector2.ZERO)
				return
	draw_string(face, Vector2(x, y).round(), value, align, width, px, colour)


func _key(x: float, y: float, label: String, highlight := false) -> float:
	var width := _span(label, 14, true) + 16
	draw_style_box(_key_active if highlight else _key_bg, Rect2(x, y - 12, width, 24))
	_text(x + 8, y + 4, label, 14, GREEN if highlight else INK, true)
	return x + width


func _row(x: float, y: float, pairs: Array, gap := 18) -> void:
	for pair: Array in pairs:
		x = _key(x, y, pair[0]) + 7
		_text(x, y + 5, pair[1], 15, INK, true)
		x += _span(pair[1], 15, true) + gap


func _bar(x: float, y: float, width: float, height: int, fraction: float, tint := Style.LIME) -> void:
	var radius := ceili(height * .5)
	draw_style_box(Style.box(Color("ecdfd4"), radius), Rect2(x, y, width, height))
	if fraction > 0:
		var filled := Rect2(x, y, clampf(width * fraction, 2, width), height)
		var paint := Style.box(tint, radius)
		paint.set_border_width_all(1)
		paint.border_color = tint.darkened(.15)
		draw_style_box(paint, filled)
		if filled.size.x > 8 and height >= 7:
			draw_line(filled.position + Vector2(4, 2.5), Vector2(filled.end.x - 4, y + 2.5),
					Color("ffffff87"), 1.6, true)


func _compass(centre: Vector2, radius: float, direction: Vector2, arrived: bool) -> void:
	draw_circle(centre, radius, Style.PALE, true, -1, true)
	draw_arc(centre, radius, 0, TAU, 48, Style.LIME, 2, true)
	if arrived:
		_icon(Icons.mark("check"), centre.x - radius, centre.y - radius, radius * 2)
	else:
		var wing := direction.orthogonal() * radius * .49
		var rear := centre - direction * radius * .55
		var points := PackedVector2Array([centre + direction * radius * .8, rear + wing,
				centre - direction * radius * .26, rear - wing])
		draw_colored_polygon(points, GREEN)
