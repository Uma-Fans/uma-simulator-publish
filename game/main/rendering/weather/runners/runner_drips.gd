## One small world-space pool. Read the selected tip twice around release,
## without forcing a pose update, and never follow the rig after detachment.
extends MultiMeshInstance3D

const Tips := preload("res://game/main/rendering/weather/runners/drip_tips.gd")
const CAPACITY := 12
const REACH := [14., 11., 8.]
const MIN_WATER := .55

class Drop:
	var point: Vector3
	var velocity: Vector3
	var floor_y: float
	var opacity: float

var _drops: Array[Drop] = []
var _count := 0
var _frame := 1


func _init() -> void:
	name = "RunnerDrips"
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water := StandardMaterial3D.new()
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.vertex_color_use_as_albedo = true
	water.roughness = .12
	var bead := SphereMesh.new()
	bead.radial_segments = 6
	bead.rings = 3
	bead.material = water
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = bead
	multimesh.instance_count = CAPACITY
	multimesh.visible_instance_count = 0
	for i in CAPACITY:
		_drops.append(Drop.new())


func reset() -> void:
	_frame += 2
	if _count:
		_count = 0
		multimesh.visible_instance_count = 0


func advance(delta: float) -> void:
	_frame += 1
	if not _count:
		return
	var drag := exp(-2.4 * delta)
	for i in range(_count - 1, -1, -1):
		var drop := _drops[i]
		drop.point += drop.velocity * delta - Vector3.UP * (4.905 * delta * delta)
		drop.velocity.y -= 9.81 * delta
		drop.velocity.x *= drag
		drop.velocity.z *= drag
		if drop.point.y <= drop.floor_y:
			_count -= 1
			_drops[i] = _drops[_count]
			_drops[_count] = drop
		if i < _count:
			_draw_drop(i)
	multimesh.visible_instance_count = _count


func _draw_drop(index: int) -> void:
	var drop := _drops[index]
	var length := .011 + .0025 * absf(drop.velocity.y)
	var axes := Basis.from_scale(Vector3(.012, length, .012))
	var alpha := drop.opacity * smoothstep(.0, .08, drop.point.y - drop.floor_y)
	multimesh.set_instance_transform(index, Transform3D(axes, drop.point))
	multimesh.set_instance_color(index, Color(.68, .82, .95, alpha))


func follow(model: Node3D, camera: Camera3D, tier: int, priority: bool, water: Vector3, delta: float) -> void:
	var reach: float = REACH[tier]
	var centre := model.global_position + Vector3.UP
	var distance := centre.distance_to(camera.global_position)
	if distance >= reach or not camera.is_position_in_frustum(centre) or not model.is_visible_in_tree():
		return
	var source: Tips = model.get_meta(Tips.META)
	if not is_instance_valid(source.rig) or not source.rig.is_visible_in_tree():
		return
	if source.frame != _frame - 1:
		source.previous = Vector3.INF
		source.delay = .15 + .45 * (String(model.name).hash() % 197) / 197.
		source.next = 0
	source.frame = _frame
	source.delay -= delta
	if source.delay > .0:
		return
	var tip := source.tips[source.next]
	var wet := water[tip.part]
	if wet > MIN_WATER and _count < (CAPACITY if priority else CAPACITY - 2):
		var point := tip.position(source.rig)
		if source.previous == Vector3.INF:
			source.previous = point
			return
		var speed := (point - source.previous) / maxf(.001, delta)
		# A reset or teleport between samples cannot launch a bead.
		if speed.length_squared() < 45. * 45. and point.y > model.global_position.y + .06:
			var drop := _drops[_count]
			drop.point = point
			drop.floor_y = model.global_position.y + .015
			drop.velocity = speed.limit_length(12.)
			drop.velocity.y = clampf(drop.velocity.y, -2., .65) - .28
			drop.opacity = .86 * smoothstep(MIN_WATER, .74, wet) * (1. - smoothstep(reach*.55, reach, distance))
			_draw_drop(_count)
			_count += 1
			multimesh.visible_instance_count = _count
	source.next = (source.next + 1) % source.tips.size()
	source.previous = Vector3.INF
	# Damp tips shed fewer beads. A nearby rival contributes less than the player.
	source.delay = lerpf(1.65, .47, smoothstep(MIN_WATER, .96, wet)) * (1. if priority else 1.55)
