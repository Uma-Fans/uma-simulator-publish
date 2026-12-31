extends Control

const I18n := preload("res://game/main/i18n/i18n.gd")

## Draw only the installed path matching the selected catalog. A server-only
## course keeps its textual summary and loads on entry as usual.
const Course := preload("res://game/main/apis/catalog/models/CourseSummary.gd")
const CatalogIndex := preload("res://game/main/career/state/catalog_index.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
var _course: Course
var _points := PackedVector2Array()
var _bounds := Rect2()
var _diagram_only := false


func _init() -> void:
	custom_minimum_size.y = 140
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func configure(course: Course, catalog: CatalogIndex, diagram_only := false) -> void:
	_diagram_only = diagram_only
	if diagram_only:
		custom_minimum_size.y = 0
	_course = course
	_points.clear()
	_bounds = Rect2()
	queue_redraw()
	var path := catalog.installed(course.courseId)
	if not path or path.version != course.pathVersion:
		return
	for point in path.points:
		var p := Vector2(-point.z, point.x)
		if _points.is_empty():
			_bounds.position = p
		_bounds = _bounds.expand(p)
		_points.append(p)


func _draw() -> void:
	if _diagram_only and (size.y < 128 or _points.size() < 2):
		return
	var turf: bool = _course.surface == "Turf"
	var ground := Color("eaf8d9") if turf else Color("fff0cf")
	var ink := Style.GREEN if turf else Style.AMBER
	var chart := Style.box(ground, 15)
	chart.set_border_width_all(2)
	chart.border_color = ink.lerp(Style.WHITE, .72)
	draw_style_box(chart, Rect2(Vector2.ZERO, size))
	for x in range(18 if _diagram_only else 196, floori(size.x) - 20, 17):
		for y in range(18, floori(size.y) - 9, 17):
			draw_circle(Vector2(x, y), 1.7, Color("ffffff85"), true, -1, true)
	if not _diagram_only:
		_description(ink)
	if _points.size() < 2:
		draw_texture_rect(Icons.CUP, Rect2(size.x-116, (size.y-90)/2, 90, 90), false)
		return
	var key_y := size.y - 25
	var x := roundf((size.x - 171) * .5) if _diagram_only else 0.0
	draw_circle(Vector2(x + 23, key_y), 6, Style.PINK, true, -1, true)
	draw_string(Style.font(850), Vector2(x + 36, key_y+5), I18n.t("career.races.start_line"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Style.INK)
	draw_texture_rect(Icons.mark("flag"), Rect2(x + 85, key_y-13, 26, 26), false)
	draw_string(Style.font(850), Vector2(x + 114, key_y+5), I18n.t("career.races.finish_line"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Style.INK)
	var area := Rect2(218, 26, size.x - 252, size.y - 47)
	if _diagram_only:
		area = Rect2(33, 32, size.x - 66, size.y - 86)
	elif size.y >= 260:
		area = Rect2(36, 94, size.x - 72, size.y - 151)
	_route(area, ink, turf)


func _description(ink: Color) -> void:
	var title := "%s   %d m" % [I18n.venue(_course.venue), _course.length]
	var font := Style.font(960)
	var px := 21
	while px > 14 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > 180:
		px -= 1
	draw_string(font, Vector2(16, 36), title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Style.INK)
	var detail := "%s   ·   %s" % [I18n.term("surface", _course.surface), I18n.term("direction", _course.direction)]
	draw_string(Style.font(850), Vector2(16, 64), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)


func _route(area: Rect2, ink: Color, turf: bool) -> void:
	var ratio := minf(area.size.x / maxf(1,_bounds.size.x), area.size.y / maxf(1,_bounds.size.y))
	var route := PackedVector2Array()
	for point in _points:
		route.append((point - _bounds.get_center()) * ratio + area.get_center())
	draw_polyline(route, Style.WHITE, 16, true)
	draw_polyline(route, ink, 11, true)
	draw_polyline(route, Style.LIME if turf else Style.GOLD, 7, true)
	for i in [floori(route.size() * .25), floori(route.size() * .75)]:
		var forward := route[i].direction_to(route[mini(i + 1, route.size() - 1)])
		var across := forward.orthogonal() * 5
		draw_colored_polygon(PackedVector2Array([route[i]+forward*6,route[i]-forward*4+across,
				route[i]-forward*4-across]), Style.WHITE)
	draw_circle(route[0], 9, Style.WHITE, true, -1, true)
	draw_circle(route[0], 6, Style.PINK, true, -1, true)
	draw_texture_rect(Icons.mark("flag"), Rect2(route[-1]-Vector2(5, 26), Vector2(28, 28)), false)
