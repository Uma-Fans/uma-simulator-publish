extends MultiMeshInstance3D

## Four independent envelopes share one small batch, including when several
## passives fire on the grid. The parent athlete faces local +Z in either rig.
const Art := preload("res://game/main/ui/skills/skill_icon.gd")
const RIVAL_SPARKS := 8
var _count := 0
var _aura := 0.0
var _recovery := 0.0
var _impact := 0.0
var _trails := 0.0
var _tint := Color.WHITE
var _time: Dictionary[Node3D, float] = {}
var _colour: Dictionary[Node3D, Color] = {}


func _init() -> void:
	name = "SkillFX"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var spark := BoxMesh.new()
	spark.material = paint
	var batch := MultiMesh.new()
	batch.mesh = spark
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.instance_count = 18 + 12 + 8 + 10
	batch.visible_instance_count = 0
	multimesh = batch
	set_process(false)


# A single world-space batch for the whole field. Camera visibility is
# checked at onset and while playing, so entering the view never starts FX.
func configure_rivals(limit: int) -> void:
	name = "RivalSkillFX"
	multimesh.instance_count = limit * RIVAL_SPARKS
	multimesh.visible_instance_count = 0


func announce(actor: Node3D, skill_id: int) -> void:
	if not _time.has(actor) and _time.size() * RIVAL_SPARKS >= multimesh.instance_count:
		return
	_time[actor] = 0.0
	_colour[actor] = Art.tint(skill_id).lightened(.25)


func animate_rivals(delta: float, camera: Camera3D, origin: Vector3) -> void:
	if _time.is_empty():
		return
	_count = 0
	for actor: Node3D in _time.keys():
		var age := _time[actor] + delta / .62
		if age >= 1.0 or actor.position.distance_squared_to(origin) > 22.0 * 22.0 \
				or not camera.is_position_in_frustum(actor.global_position + Vector3.UP):
			_time.erase(actor)
			_colour.erase(actor)
			continue
		_time[actor] = age
		for i in RIVAL_SPARKS:
			var orbit := Basis(Vector3.UP, TAU * i / RIVAL_SPARKS + age * 1.6)
			var at := actor.position + orbit.z * (.39 + age * .25)
			at.y += .24 + age * 1.24 + .2 * (i % 2)
			_spark(at, Vector3(.036, .21, .036), Color(_colour[actor], 1.0 - age * age), orbit)
	multimesh.visible_instance_count = _count


func flash(id: int, kind: int, incoming: bool) -> void:
	if incoming:
		_impact = 1.0
	else:
		if kind == Art.Kind.SIGNATURE:
			_aura = 1.0
		if kind == Art.Kind.RECOVERY or Art.effect(id) == Art.Kind.RECOVERY:
			_recovery = 1.0
		else:
			_trails = 1.0
			_tint = Art.tint(id).lightened(.24)
	set_process(true)


func _process(delta: float) -> void:
	_count = 0
	if _aura > 0.0:
		_halo(1.0 - _aura)
		_aura -= delta / 1.15
	if _recovery > 0.0:
		_heal(1.0 - _recovery)
		_recovery -= delta / .94
	if _impact > 0.0:
		_hit(1.0 - _impact)
		_impact -= delta / .48
	if _trails > 0.0:
		_speed(1.0 - _trails)
		_trails -= delta / .64
	multimesh.visible_instance_count = _count
	if _count == 0:
		set_process(false)


func _spark(at: Vector3, span: Vector3, colour: Color, turn := Basis.IDENTITY) -> void:
	var pose := Transform3D(turn * Basis.from_scale(span), at)
	multimesh.set_instance_transform(_count, pose)
	multimesh.set_instance_color(_count, colour)
	_count += 1


func _halo(t: float) -> void:
	for i in 18:
		var a := TAU * i / 18 + t * 3.0
		var orbit := Basis(Vector3.UP, a)
		var point := orbit.z * (.48 + t * .27) + Vector3.UP * (.12 + t * .7 + .11 * sin(a))
		var hue := Color.from_hsv(float(i) / 18, .56, 1.0, 1.0 - t * t)
		_spark(point, Vector3(.155, .034, .035), hue, orbit)


func _heal(t: float) -> void:
	for i in 6:
		var a := TAU * i / 6 + t * 1.7
		var point := Vector3(cos(a) * .6, .15 + t * 1.5 + (i % 3) * .12, sin(a) * .45)
		var green := Color(.23, 1, .57, 1.0 - t * t)
		_spark(point, Vector3(.04, .15, .04), green)
		_spark(point, Vector3(.15, .04, .04), green)


func _hit(t: float) -> void:
	for i in 8:
		var turn := Basis(Vector3.BACK, i * TAU / 8 + .3)
		var point := Vector3(0, 1.02, -.36) + turn.y * (.38 + t * .63)
		_spark(point, Vector3(.04, .31, .04), Color(1, .09, .2, 1.0 - t), turn)


func _speed(t: float) -> void:
	for i in 10:
		var side := -1.0 if i % 2 else 1.0
		var u := fposmod(t * 2.0 + i * .31, 1.0)
		var point := Vector3(side * (.33 + u * .32), .18 + .126 * i, .25 - u * 1.5)
		var length := .14 + .86 * sin(PI * u)
		_spark(point, Vector3(.022, .022, length), Color(_tint, 1.0 - t * t), Basis(Vector3.UP, -.21 * side))
