extends Control

const I18n := preload("res://game/main/i18n/i18n.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Studio := preload("res://game/main/ui/portraits/portrait_studio.gd")
const Stage := preload("res://game/main/ui/portraits/portrait_stage.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
enum Framing { AVATAR, TILE, BUST, FIGURE, CUTOUT }

var _framing: Framing
var _image: Texture2D
var _colour: Color
var _initials := ""
var _label := ""
var _outfit := ""
var _slug := ""
var _studio: Studio
var _stage: Stage
var _generation := 0
var checked := false:
	set(value):
		checked = value
		queue_redraw()


static func add(parent: Node, studio: Studio, slug: String, framing: Framing, side := 50,
		caption := "", variant := "") -> Control:
	var art := new()
	art._framing = framing
	art._label = caption
	art._outfit = variant
	art._colour = Style.HUES[slug.hash() % Style.HUES.size()]
	for word: String in slug.split("-", false):
		if art._initials.length() < 2:
			art._initials += word.left(1).to_upper()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(art)
	match framing:
		Framing.AVATAR:
			art.custom_minimum_size = Vector2.ONE * side
			art.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		Framing.TILE:
			art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_:
			art.custom_minimum_size.x = side
			art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	art._studio = studio
	art._slug = slug
	I18n.events.language_changed.connect(art.queue_redraw)
	studio.changed.connect(art._reload)
	art._reload(slug)
	return art


func _reload(slug: String) -> void:
	if slug != _slug:
		return
	_generation += 1
	set_process(false)
	if DisplayServer.get_name() == "headless" or _slug.is_empty():
		return
	if _framing in [Framing.AVATAR, Framing.TILE]:
		set_process(true)
	else:
		_studio.request_live(slug, _studio.wardrobe.resolve(slug), _present.bind(_generation))


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or size.x <= 0:
		return
	var parent := get_parent_control()
	while parent:
		if parent.clip_contents and not parent.get_global_rect().intersects(get_global_rect()):
			return
		parent = parent.get_parent_control()
	set_process(false)
	_studio.request(_slug, _thumbnail.bind(_generation))


func _thumbnail(image: Texture2D, generation: int) -> void:
	if generation == _generation:
		_display(image)


func _present(model: Node3D, generation: int) -> void:
	if not model:
		return
	if generation != _generation or not is_inside_tree():
		model.free()
		return
	if _stage:
		_stage.queue_free()
	_stage = Stage.new()
	add_child(_stage)
	_stage.present(model, _slug, true)
	_stage.frame_live(_framing == Framing.CUTOUT)
	_display(_stage.get_texture())


func _display(image: Texture2D) -> void:
	_image = image
	queue_redraw()


func _draw() -> void:
	# A newly built detail column can receive a draw before its first layout.
	if size.x < 16 or size.y < 16:
		return
	if _framing == Framing.CUTOUT:
		if not _image:
			var side := minf(size.x, size.y * .65)
			var centre := Vector2(size.x * .5, size.y * .45)
			draw_circle(centre, side * .46, Color("fffdf3e8"), true, -1, true)
			draw_circle(centre, side * .43, _colour.lerp(Style.WHITE, .55), true, -1, true)
			draw_texture_rect(Icons.CREST, Rect2(centre - Vector2(.275, .52) * side, Vector2.ONE * side * .55), false)
			_monogram(Rect2(centre - Vector2(side * .33, side * .04), Vector2(side * .66, side * .41)))
		else:
			var factor := minf(size.x / Stage.SIZE.x, size.y / Stage.SIZE.y)
			var source := Rect2(Vector2.ZERO, _image.get_size())
			source.size.y = minf(source.size.y, size.y / factor)
			var span := source.size * factor
			var rect := Rect2(Vector2((size.x - span.x) * .5, size.y - span.y), span)
			draw_texture_rect_region(_image, Rect2(rect.position + Vector2(6, 3), span), source, Color("67516a46"))
			draw_texture_rect_region(_image, rect, source)
		return
	if _framing in [Framing.FIGURE, Framing.BUST]:
		_feature()
		return
	var tile := _framing == Framing.TILE
	var area := Rect2(Vector2.ZERO, size).grow(-3 if tile else 0)
	var tint := Color("ffe891") if checked else _colour
	var background := Style.box(tint.lerp(Color.WHITE, .32), 12)
	background.border_color = tint.darkened(.07)
	background.set_border_width_all(2)
	draw_style_box(background, area)
	var w := area.size.x
	var h := area.size.y
	var start := area.position
	draw_colored_polygon(PackedVector2Array([start + Vector2(3, h * .48), start + Vector2(w * .42, 3),
			start + Vector2(w * .7, 3), start + Vector2(3, h * .79)]), Color("ffffff52"))
	if tile:
		draw_line(start + Vector2(4, h * .9), start + Vector2(w * .81, 4), Color("ffffff75"), 4, true)
		var gloss := Style.box(Color.TRANSPARENT, 10)
		gloss.set_border_width_all(2)
		gloss.border_color = Color("ffffffa6")
		draw_style_box(gloss, area.grow(-2))
		draw_texture_rect(Icons.mark("glint"), Rect2(start + Vector2(4, 6), Vector2(17, 17)), false)
	var image_area := area.grow(-2)
	if tile:
		image_area.size.y -= 11
	_face(image_area)
	if tile:
		if checked:
			var frame := Style.box(Color.TRANSPARENT, 14)
			frame.set_border_width_all(4)
			frame.border_color = Color("fb8f1f")
			draw_style_box(frame, area.grow(1))
			draw_texture_rect(Icons.mark("check"), Rect2(area.end.x - 26, 0, 29, 29), false)
		if not _outfit.is_empty():
			draw_texture_rect(Icons.mark("star"), Rect2(1, 1, 28, 28), false)
		_caption(area)


func _face(area: Rect2) -> void:
	if not _image:
		_monogram(area)
		return
	# Crop to the face and shoulders without distorting the mesh on wider tiles.
	var aspect := area.size.x / area.size.y
	var height := minf(370, 473 / aspect)
	var width := height * aspect
	var crop := Rect2((Stage.SIZE.x - width) * .5, 203 - height * .5, width, height)
	var scale_factor := _image.get_size() / Vector2(Stage.SIZE)
	draw_texture_rect_region(_image, area, Rect2(crop.position * scale_factor, crop.size * scale_factor))


func _monogram(area: Rect2) -> void:
	var px := int(minf(area.size.x, area.size.y) * .38)
	var at := Vector2(area.position.x, area.get_center().y + px * .35)
	var name_text := I18n.character(_slug)
	var mark := _initials if I18n.language() == "en" or name_text == _slug else name_text.left(2)
	Style.outlined(self, at, mark, px, Style.WHITE, Style.INK, area.size.x, maxi(2, roundi(px * .16)))


func _caption(area: Rect2) -> void:
	var face := Style.font(950)
	var px := 14
	while px > 11 and face.get_string_size(_label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > area.size.x - 6:
		px -= 1
	var lines: PackedStringArray = [_label]
	if face.get_string_size(_label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > area.size.x - 4:
		var split_at := _label.find(" ")
		if split_at == -1:
			split_at = floori(_label.length() / 2.0)
		lines = [_label.left(split_at), _label.substr(split_at).strip_edges()]
	var height := 23 if lines.size() == 1 else 31
	var ribbon := Rect2(area.position.x, area.end.y - height, area.size.x, height)
	var fill := Style.box(Color("ffac27") if checked else Color("fffdf7"), 10)
	fill.corner_radius_top_left = 1
	fill.corner_radius_top_right = 1
	fill.set_border_width_all(1)
	fill.border_color = Color("f18a19") if checked else _colour.lerp(Style.WHITE, .4)
	draw_style_box(fill, ribbon)
	for i in lines.size():
		var at := ribbon.position + Vector2(0, 16 if lines.size() == 1 else 12 + i * 13)
		if checked:
			Style.outlined(self, at, lines[i], px, Color("bd5b01"), Style.WHITE, ribbon.size.x, 3)
		else:
			draw_string(face, at, lines[i], HORIZONTAL_ALIGNMENT_CENTER, ribbon.size.x, px, Style.INK)


func _feature() -> void:
	var area := Rect2(Vector2.ZERO, size)
	var bust := _framing == Framing.BUST
	var base := Style.box(_colour.lerp(Style.WHITE, .56), 18)
	draw_style_box(base, area)
	var centre := area.get_center()
	var r := minf(size.x, size.y) * .44
	draw_circle(centre, r, Color("ffffff68"), true, -1, true)
	draw_arc(centre, r * 1.08, 0, TAU, 96, Color("ffffffc0"), 3, true)
	for i in 12:
		var at := Vector2((.07 if i % 2 == 0 else .93) * size.x, (.16 + floori(i / 2.0) * .139) * size.y)
		draw_circle(at, 2, Color("ffffffc5"))
	for p in [Vector2(.16, .21), Vector2(.86, .34), Vector2(.1, .77), Vector2(.77, .83)]:
		var s := clampf(r * .22, 14, 30)
		draw_texture_rect(Icons.mark("star"), Rect2(p * size - Vector2.ONE * s / 2, Vector2.ONE * s), false)
	if not _image:
		_monogram(area)
		return
	var h := minf(size.y * (1.6 if bust else 1.04), size.x * 1.87)
	var span := _image.get_size() * (h / Stage.SIZE.y)
	var offset := Vector2((size.x - span.x) / 2, size.y - span.y)
	if span.y > size.y:
		offset.y = -minf(h * .022, span.y - size.y)
	var dst := Rect2(offset, span).intersection(area)
	var src := Rect2((dst.position - offset) / span * _image.get_size(), dst.size / span * _image.get_size())
	draw_texture_rect_region(_image, dst, src)
