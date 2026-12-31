## A sparse, player-centred map of loaded shoe prints, one draw per world.
## Positions stay in world space. Bins only accelerate nearby contact queries.
extends MultiMeshInstance3D

const LIMIT := 512
const CELL := .24
const RADIUS := [26., 20., 14.]
const SURFACE_GAP := .075

class Print:
	var pose: Transform3D
	var ground: int
	var pressure: float
	var filled_at: float
	var snowy: bool
	var bin: Vector2i
	var slot: int
	var data: Color

var _cells: Dictionary[Vector2i, Array] = {}
var _prints: Array[Print] = []
var _next := 0
var _fill := 0.
var _focus := Vector3.ZERO
var _radius := 0.
var _sweep := 0
var _paint := ShaderMaterial.new()


func _ready() -> void:
	name = "GroundWear"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shader = preload("res://game/main/racing/shaders/ground_wear.gdshader")
	var tile := PlaneMesh.new()
	tile.size = Vector2(.32, .46)
	tile.material = _paint
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = tile
	multimesh.instance_count = LIMIT
	multimesh.visible_instance_count = 0


func clear() -> void:
	_cells.clear()
	_prints.clear()
	_next = 0
	_sweep = 0
	_fill = 0.
	multimesh.visible_instance_count = 0


func advance(centre: Vector3, tier: int, elapsed: float, snowfall: float, ground: Vector4) -> void:
	_focus = centre
	_radius = RADIUS[tier]
	if maxf(ground.x, maxf(ground.y, ground.z)) < .01:
		clear()
		return
	# New snow fills depressions even when total cover is already saturated.
	_fill += maxf(0., elapsed) * snowfall * .058
	_paint.set_shader_parameter(&"observer", Vector4(centre.x, centre.y, centre.z, _radius))
	_paint.set_shader_parameter(&"conditions", ground)
	_paint.set_shader_parameter(&"refill", _fill)
	# Edge fade happens every frame on the GPU. Retire in small batches so
	# old marks cannot reappear on a second lap or after weather changes.
	for i in mini(16, _prints.size()):
		if _prints.is_empty():
			break
		_sweep %= _prints.size()
		var mark := _prints[_sweep]
		if mark.pose.origin.distance_squared_to(centre) > _radius * _radius \
				or _fill - mark.filled_at >= 1. or (not mark.snowy and ground.z < .01) \
				or (mark.snowy and maxf(ground.x, ground.y) < .005):
			_remove(mark)
		else:
			_sweep += 1


func _remove(mark: Print) -> void:
	var bucket := _cells[mark.bin]
	bucket.erase(mark)
	if bucket.is_empty():
		_cells.erase(mark.bin)
	var last: Print = _prints.pop_back()
	if mark != last:
		last.slot = mark.slot
		_prints[last.slot] = last
		multimesh.set_instance_transform(last.slot, last.pose)
		multimesh.set_instance_custom_data(last.slot, last.data)
	multimesh.visible_instance_count = _prints.size()


# Return the pressure already present before this step. Never move a print
# from a different floor or a different surface onto the current ground.
func press(pose: Transform3D, ground: int, snow: float, shade: float, left: bool) -> float:
	var p := pose.origin
	if p.distance_squared_to(_focus) > _radius * _radius:
		return 0.
	var bin := Vector2i((Vector2(p.x, p.z) / CELL).floor())
	var old := 0.
	var snowy := snow >= .034
	var mark: Print
	for x in range(-1, 2):
		for z in range(-1, 2):
			var key := bin + Vector2i(x, z)
			if not _cells.has(key):
				continue
			for other: Print in _cells[key]:
				var diff := p - other.pose.origin
				if other.ground != ground or other.snowy != snowy or absf(diff.y) > SURFACE_GAP:
					continue
				var d := diff.length_squared()
				var depth := other.pressure * maxf(0., 1. - (_fill - other.filled_at))
				old = maxf(old, depth * (1. - smoothstep(.0016, CELL * CELL, d)))
				if d < .0036:
					mark = other
	if not mark:
		if _prints.size() == LIMIT:
			_remove(_prints[_next])
			_next = (_next + 1) % LIMIT
		mark = Print.new()
		mark.slot = _prints.size()
		mark.pose = pose
		mark.bin = bin
		mark.ground = ground
		mark.snowy = snowy
		_prints.append(mark)
		if not _cells.has(bin):
			_cells[bin] = []
		_cells[bin].append(mark)
		multimesh.set_instance_transform(mark.slot, pose)
		multimesh.visible_instance_count = _prints.size()
	mark.pressure = minf(1., old + .46)
	mark.filled_at = _fill
	mark.data = Color(-mark.pressure if left else mark.pressure, shade, _fill, snow if snowy else 0.)
	multimesh.set_instance_custom_data(mark.slot, mark.data)
	return old
