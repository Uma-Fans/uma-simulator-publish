## Lit floor plans from the packed academy, in Godot X/Z metres. Low sky
## visibility also occurs under eaves, trees and bridges, so it cannot mark
## a room. One bilinear lookup is shared by the map, the cast and the camera.
extends RefCounted

const ORIGIN := Vector2(-192., -272.)
const SIZE := 1024
const TEXELS := 2.
const MAX_HEIGHT := 24.

var _plan := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
var texture: ImageTexture


func _init() -> void:
	# Teaching bays, rear library, side wings and garden rooms.
	_room(-36.4, -134., 36.4, -116., 13.65)
	_room(-18.4, -116., 18.4, -114., 13.65)
	_room(-6.4, -114.72, 6.4, -114., 0.)
	_room(-6.4, -158., 6.4, -134., 13.65)
	_room(-42., -159., -12., -147., 9.)
	_room(-33., -143.3, -21., -137.5, 9.)
	for x in [-51., 51.]:
		_room(x - 6., -150., x + 6., -96., 13.65)
		_room(x - 6., -84., x + 6., -48., 4.5)
	# Rehearsal, arena, natatorium and fitness hall. The pool has a
	# glazed roof and significant sky access even in the middle of the room.
	_room(-69., -182., -21., -162., 12.5)
	_room(90., -78., 124., -36., 11.8)
	_room(130.5, -78., 157.5, -36., 11.7)
	_room(160.5, -64., 174.5, -29., 4.)
	_room(12., -209.5, 26., -200.5, 3.1)
	# Each dorm has a 25 m open court between the two bedroom wings.
	for x in [-86., -11.]:
		for z in [44., 76., 108., 140.]:
			_room(x, z - 13., x + 39., z + 13., 14.4)
			var court: float = x + (6. if x < -40. else 8.)
			_room(court, z - 6.84, court + 25., z + 6.84, 0.)
	# The unlit teaching glasshouse has a pitched glass roof. Store its
	# footprint separately so shelter never adds artificial room lighting.
	# Dimensions follow tools/tracen/grounds/arboretum.py in Godot X/Z metres.
	var bounds := Vector2(-44.19, -25.522)
	var first := Vector2i(((bounds - Vector2(9.09, 4.29) - ORIGIN) * TEXELS).round())
	var last := Vector2i(((bounds + Vector2(9.09, 4.29) - ORIGIN) * TEXELS).round())
	for z in range(first.y, last.y):
		var offset := absf((z + .5) / TEXELS + ORIGIN.y - bounds.y)
		var roof := 5.67 - .61 * offset
		_plan.fill_rect(Rect2i(first.x, z, last.x - first.x, 1), Color(0., 0., 1., roof / MAX_HEIGHT))
	texture = ImageTexture.create_from_image(_plan)


func _room(x0: float, z0: float, x1: float, z1: float, ceiling: float) -> void:
	var start := Vector2i(((Vector2(x0, z0) - ORIGIN) * TEXELS).round())
	var end := Vector2i(((Vector2(x1, z1) - ORIGIN) * TEXELS).round())
	_plan.fill_rect(Rect2i(start, end - start), Color(1. if ceiling > 0. else 0., ceiling / MAX_HEIGHT, 0., 0.))


func at(point: Vector3, include_unlit := false) -> float:
	var cell := (Vector2(point.x, point.z) - ORIGIN) * TEXELS - Vector2(.5, .5)
	var p := Vector2i(cell.floor())
	if p.x < 0 or p.y < 0 or p.x >= SIZE - 1 or p.y >= SIZE - 1:
		return 0.
	var f := cell - Vector2(p)
	var a := _plan.get_pixelv(p).lerp(_plan.get_pixelv(p + Vector2i.RIGHT), f.x)
	var b := _plan.get_pixelv(p + Vector2i.DOWN).lerp(_plan.get_pixelv(p + Vector2i.ONE), f.x)
	var sample := a.lerp(b, f.y)
	if include_unlit and sample.b > .0:
		return sample.b * smoothstep(-.18, .38, MAX_HEIGHT * sample.a / sample.b - point.y)
	var ceiling := MAX_HEIGHT * sample.g / maxf(.001, sample.r)
	return sample.r * smoothstep(-.18, .38, ceiling - point.y)
