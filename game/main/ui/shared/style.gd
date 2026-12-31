extends RefCounted

## Shared ink, type and surfaces for menus and in-world overlays.
const I18n := preload("res://game/main/i18n/i18n.gd")
# Godot can resolve PingFang SC to the first face of a shared HK/SC/TC
# collection. Prefer macOS's regional GB family when installed.
const CHINESE := ["Hiragino Sans GB", "PingFang SC", "Microsoft YaHei UI",
	"Microsoft YaHei", "Noto Sans CJK SC", "Source Han Sans SC"]
const JAPANESE := ["Hiragino Sans", "Hiragino Kaku Gothic ProN", "Yu Gothic UI",
	"Meiryo", "Noto Sans CJK JP", "Source Han Sans JP"]
const FACE := preload("res://art/ui/fonts/Nunito.ttf")
const INK := Color("5a3b2e")
const MUTED := Color("7d655b")
const WHITE := Color("ffffff")
const EDGE := Color("eaded0")
const LIME := Color("80d51b")
const GREEN := Color("397b0b")
const PALE := Color("edfbd6")
const GOLD := Color("ffd64f")
const AMBER := Color("a85608")
const PINK := Color("f44086")
const BLUE := Color("208ad8")
const LILAC := Color("9761de")
const CREAM := Color("fffdf7")
const BISCUIT := Color("f7f3eb")
const BROWN := Color("794016")
const GRASS := Color("9de82f")
const TURF := Color("5fbd10")
const RIM := Color("3e8a08")
const BERRY := Color("b4205a")
const SHADE := Color("74452229")
const HUES := [Color("f999b7"), Color("81cff8"), Color("c5a2fb"), Color("ffbe65"), Color("76dfbd")]

static var _fonts: Dictionary[int, FontVariation] = {}
static var _chinese: SystemFont
static var _japanese: SystemFont
static var _gloss := {}
static var _theme: Theme


static func _family(names: Array) -> SystemFont:
	var family := SystemFont.new()
	family.font_weight = 600
	family.font_names = PackedStringArray(names)
	return family


static func _fallback(family: SystemFont, weight: int) -> FontVariation:
	var face := FontVariation.new()
	face.base_font = family
	# Some family collections expose only the regular style. Give headings
	# and rimmed lettering extra ink without loading another copy of the TTC.
	if weight >= 900:
		face.variation_embolden = .6
	return face


static func _apply_language(face: FontVariation, weight: int) -> void:
	var zh := _fallback(_chinese, weight)
	var ja := _fallback(_japanese, weight)
	if I18n.language() == "ja":
		face.fallbacks = [ja, zh]
	else:
		face.fallbacks = [zh, ja]


static func _language_changed() -> void:
	# Existing controls and theme overrides share these live resources.
	for weight: int in _fonts:
		_apply_language(_fonts[weight], weight)


static func font(weight := 750) -> FontVariation:
	if not _chinese:
		_chinese = _family(CHINESE)
		_japanese = _family(JAPANESE)
		I18n.events.language_changed.connect(_language_changed)
	if not _fonts.has(weight):
		var face := FontVariation.new()
		face.base_font = FACE
		face.variation_opentype = {"weight": weight}
		_apply_language(face, weight)
		_fonts[weight] = face
	return _fonts[weight]


static func box(colour: Color, radius := 12, pad := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = colour
	style.set_corner_radius_all(radius)
	style.corner_detail = 12
	style.set_content_margin_all(pad)
	return style


static func surface(colour := WHITE, radius := 16, pad := 0) -> StyleBoxFlat:
	var style := box(colour, radius, pad)
	style.set_border_width_all(2)
	style.border_color = EDGE if colour == WHITE else WHITE
	style.border_width_bottom = 3
	style.shadow_size = 4
	style.shadow_color = SHADE
	style.shadow_offset = Vector2(0, 4)
	return style


static func academy_theme() -> Theme:
	if not _theme:
		_theme = Theme.new()
		_theme.default_font = font()
		var panel := surface(CREAM, 12, 9)
		panel.border_color = Color("a3d953")
		panel.content_margin_left = 14
		panel.content_margin_right = 14
		_theme.set_stylebox("panel", "TooltipPanel", panel)
		_theme.set_color("font_color", "TooltipLabel", INK)
		_theme.set_font("font", "TooltipLabel", font(830))
		_theme.set_font_size("font_size", "TooltipLabel", 16)
	return _theme


static func focus() -> StyleBoxFlat:
	var style := box(Color.TRANSPARENT, 13)
	style.set_border_width_all(3)
	style.set_expand_margin_all(2)
	style.border_color = Color("109de9")
	style.draw_center = false
	return style


static func vector(body: String, side := 64, scale := 2.0) -> Texture2D:
	var image := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 64 64">%s</svg>'
	if image.load_svg_from_string(svg % [side, side, body], scale) != OK:
		push_error("Cannot rasterize UI illustration")
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# The bottom lip and the caption travel the same three pixels on press.
static func gloss(top: Color, bottom: Color, edge: Color, down := false) -> StyleBoxTexture:
	var key := [top, bottom, edge, down]
	if not _gloss.has(key):
		var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="56" height="46">
		<defs><linearGradient id="body" x1="0" y1="0" x2="0" y2="100%%">
		<stop stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient></defs>
		<rect x="0" y="5" width="56" height="41" rx="18" fill="#%s"/>
		<g transform="translate(0 %d)">
		<rect x="0" y="0" width="56" height="42" rx="18" fill="#%s"/>
		<rect x="2.5" y="2.5" width="51" height="37" rx="16" fill="url(#body)" stroke="white" stroke-width="2.5"/>
		<path d="M5 17Q6 5 18 5H38Q50 5 51 17Q39 13 28 15Q16 17 5 17Z" fill="white" opacity=".28"/>
		<path d="M9 11Q12 7 18 7H22" stroke="white" stroke-width="2.3" stroke-linecap="round" fill="none" opacity=".75"/>
		</g></svg>""" % [top.to_html(false), bottom.to_html(false), edge.to_html(false),
				3 if down else 0, edge.to_html(false)]
		var image := Image.new()
		if image.load_svg_from_string(svg) != OK:
			push_error("Cannot draw button bevel")
		var style := StyleBoxTexture.new()
		style.texture = ImageTexture.create_from_image(image)
		style.set_texture_margin_all(20)
		style.content_margin_left = 16
		style.content_margin_right = 16
		style.content_margin_top = 8 if down else 5
		style.content_margin_bottom = 5 if down else 8
		_gloss[key] = style
	return _gloss[key]


# Reuse one strip texture across headers of different widths. The slashes
# are drawn at the destination size so their angles stay constant.
static func ribbon(canvas: CanvasItem, rect: Rect2, top := GRASS, bottom := TURF) -> void:
	var edge := bottom.darkened(.23)
	var key := [top, bottom]
	if not _gloss.has(key):
		var svg := """<svg xmlns="http://www.w3.org/2000/svg" width="48" height="36">
		<defs><linearGradient id="g" x2="0" y2="100%%"><stop stop-color="#%s"/>
		<stop offset="1" stop-color="#%s"/></linearGradient></defs>
		<rect width="48" height="36" rx="13" fill="#%s"/>
		<rect x="1" y="1" width="46" height="32" rx="12" fill="url(#g)"/>
		<path d="M5 8Q8 3 13 3H35Q40 3 43 8" stroke="white" stroke-width="2" fill="none" opacity=".45"/>
		</svg>""" % [top.to_html(false), bottom.to_html(false), edge.to_html(false)]
		var image := Image.new()
		image.load_svg_from_string(svg)
		var strip := StyleBoxTexture.new()
		strip.texture = ImageTexture.create_from_image(image)
		strip.set_texture_margin_all(14)
		_gloss[key] = strip
	canvas.draw_style_box(_gloss[key], rect)
	var slant := (rect.size.y - 5) * .58
	var x := rect.end.x - 20.0
	while x - slant > rect.position.x + 12:
		var a := Vector2(x, rect.position.y + 1)
		var b := a + Vector2(-slant, rect.size.y - 5)
		canvas.draw_line(a, b, Color("ffffff1c"), 6, true)
		x -= 16.0


static func outlined(canvas: CanvasItem, at: Vector2, value: String, px: int, edge := GREEN,
		fill := WHITE, width := -1.0, thickness := 4) -> void:
	var alignment := HORIZONTAL_ALIGNMENT_LEFT if width < 0 else HORIZONTAL_ALIGNMENT_CENTER
	canvas.draw_string_outline(font(1000), at.round(), value, alignment, width, px, thickness, edge)
	canvas.draw_string(font(1000), at.round(), value, alignment, width, px, fill)


static func disc(active := false, pressed := false) -> StyleBoxTexture:
	var key := [active, pressed]
	if not _gloss.has(key):
		var colours := ["caff64", "79d315", "46970e"] if active else ["ffffff", "fff5df", "ba946d"]
		var body := """<defs><linearGradient id="g" x2="0" y2="100%%"><stop stop-color="#%s"/>
			<stop offset="1" stop-color="#%s"/></linearGradient></defs>
			<circle cx="32" cy="34" r="29" fill="#%s"/>
			<g transform="translate(0 %d)"><circle cx="32" cy="30" r="29" fill="#%s"/>
			<circle cx="32" cy="30" r="26" fill="url(#g)" stroke="white" stroke-width="3"/>
			<path d="M10 25Q15 7 32 7T54 25Q32 18 10 25Z" fill="white" opacity=".35"/></g>""" % [
				colours[0], colours[1], colours[2], 3 if pressed else 0, colours[2]]
		var button := StyleBoxTexture.new()
		button.texture = vector(body)
		button.set_content_margin_all(0)
		button.content_margin_top = 2 if pressed else 0
		button.content_margin_bottom = 0 if pressed else 3
		_gloss[key] = button
	return _gloss[key]


static func keycap(active := false) -> StyleBoxFlat:
	var chip := box(Color("dfff9c") if active else Color("fffdf8"), 7)
	chip.set_border_width_all(1)
	chip.border_width_bottom = 3
	chip.border_color = RIM if active else Color("bd9b7b")
	chip.content_margin_left = 6
	chip.content_margin_right = 6
	return chip
