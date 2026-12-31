## One overhead field per world. Values share the daylight bake's Y / 64 units.
## The same lookup drives particle collision, runner wetness and the audio mix.
extends RefCounted

const Interior := preload("res://game/main/rendering/interior_light.gd")
const Line := preload("res://game/main/racing/course/course_line.gd")
const Kit := preload("res://game/main/racing/course/academy_kit.gd")
const SIZE := 1024
const ROOFS := [Kit.ROOF, Kit.SHELTER, Kit.GAZEBO, Kit.STAND, Kit.CROWN]

var height: Texture2D
var frame := Vector3.ZERO
var rooms: Interior
var grass_course := false
var _image: Image
var _eaves := PackedVector3Array()


func campus(materials: Array[ShaderMaterial], interiors: Interior) -> void:
	rooms = interiors
	for material in materials:
		if material.get_shader_parameter("roof_height") is Texture2D:
			height = material.get_shader_parameter("roof_height")
			frame = material.get_shader_parameter("map_frame")
			return
	push_warning("Campus weather needs the daylight roof map. Rebuild art/academy.scn.")


func race(line: Line, arena: Node3D) -> void:
	# Generated courses can slope and cross zero elevation. A small static
	# map avoids a new top-down scene render every time a race camera moves.
	grass_course = not line.turf.has(0)
	var bounds := AABB(line.centres[0], Vector3.ZERO)
	for i in line.centres.size():
		if line.stations[i] > line.mesh_end():
			break
		bounds = bounds.expand(line.centres[i])
	frame = Vector3(bounds.get_center().x, bounds.get_center().z, maxf(bounds.size.x, bounds.size.z) + 192.)
	_image = Image.create(SIZE, SIZE, false, Image.FORMAT_RH)
	_image.fill(Color((bounds.position.y - .18) / 64., 0, 0))
	var spacing := frame.z / SIZE
	# Stamp the running ribbon and its apron. Sample the same line used to
	# position runners, including the straight extensions at the gate and tape.
	var start := -55. if line.period == 0 else 0.
	var end := line.mesh_end() + (80. if line.period == 0 else 0.)
	var station := start
	while station <= end:
		var m := clampf(station, 0., line.length)
		var pose := line.sample(m, line.width * .5).translated_local(Vector3.FORWARD * (station - m))
		var tone := Color(pose.origin.y / 64., 0, 0)
		var side := maxi(2, ceili(5. / spacing))
		for offset in range(-44, 45, 4):
			var p := pose * Vector3(offset, 0., 0.)
			var centre := Vector2i(_uv(p) * SIZE)
			_image.fill_rect(Rect2i(centre - Vector2i.ONE * (side >> 1), Vector2i.ONE * side), tone)
		station += spacing
	for part in arena.get_children():
		if part is MeshInstance3D and part.mesh and part.mesh.resource_name in ROOFS:
			_roof(part)
			if part.mesh.resource_name == Kit.SHELTER:
				# Lower edges of the two blue valances in track_fittings.py.
				# The course's coarse map cannot resolve individual gutters.
				for side in [-2.15, 2.15]:
					for x in [-2.98, -1.91, -.32, .17, 1.42, 2.78]:
						_eaves.append(part.transform * Vector3(x, 2.32, side))
	height = ImageTexture.create_from_image(_image)


func _uv(point: Vector3) -> Vector2:
	return (Vector2(point.x, point.z) - Vector2(frame.x, frame.y)) / frame.z + Vector2(.5, .5)


func _roof(part: MeshInstance3D) -> void:
	# Stay within the oriented footprint when the stand follows a bend.
	var box := part.get_aabb()
	var bounds: AABB = part.transform * box
	var low := Vector2i((_uv(bounds.position) * SIZE).floor().max(Vector2.ZERO))
	var high := Vector2i((_uv(bounds.end) * SIZE).ceil().min(Vector2.ONE * SIZE))
	var inverse := part.transform.affine_inverse()
	var colour := Color(bounds.end.y / 64., 0., 0.)
	for y in range(low.y, high.y):
		for x in range(low.x, high.x):
			var p := (Vector2(x + .5, y + .5) / SIZE - Vector2(.5, .5)) * frame.z
			var q := inverse * Vector3(p.x + frame.x, bounds.get_center().y, p.y + frame.y)
			if q.x >= box.position.x and q.x <= box.end.x and q.z >= box.position.z and q.z <= box.end.z:
				_image.set_pixel(x, y, colour)


func _top(point: Vector3) -> float:
	if not _image:
		_image = height.get_image()
	var uv := _uv(point)
	if uv.x < 0. or uv.y < 0. or uv.x >= 1. or uv.y >= 1.:
		return -INF
	var cell := Vector2i(uv * Vector2(_image.get_size()))
	return _image.get_pixelv(cell).r * 64.


func exposure(point: Vector3) -> float:
	var open := 1.0 - rooms.at(point, true) if rooms else 1.0
	if open <= .001 or not height:
		return open
	return open * (1.0 - smoothstep(.35, 1.45, _top(point) - point.y))


func runoff_sites() -> PackedVector3Array:
	if rooms and height and _eaves.is_empty():
		# Only straight segments of the authored arcade (court.py). The
		# top must match the zinc edge and its outside must be unobstructed.
		# Curved bays, tall trees and ambiguous roof intersections are skipped.
		for wing: float in [-19., 19.]:
			for side: float in [-1., 1.]:
				for bay in 7:
					for offset in [.37, 1.56, 1.74, 3.72]:
						var p := Vector3(wing + 2.075*side, 4.59, -79. - 4.41*bay - offset)
						var outwards := Vector3.RIGHT * side
						var lip := _top(p - .25*outwards)
						if absf(lip - 4.69) < .14 and _top(p + .18*outwards) < .35:
							_eaves.append(p)
	return _eaves
