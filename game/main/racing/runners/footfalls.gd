extends MultiMeshInstance3D

# One bounded pool for the whole pack. Each instance contains a shoe print
# and a handful of fragments launched at that same point of contact.
const Athlete := preload("res://game/main/racing/runners/athlete.gd")
const Line := preload("res://game/main/racing/course/course_line.gd")
const CAPACITY := 240
enum Ground { DIRT, TURF, PATH, TRANSFER }

var sample_weather: Callable
var paused := false
var local_wear := false:
	set(value):
		local_wear = value
		_paint.set_shader_parameter(&"local_wear", value)
var _paint := ShaderMaterial.new()
var _batch := MultiMesh.new()
var _clock := 0.0
var _next := 0
var _expiry := 0.0


func _ready() -> void:
	name = "Footfalls"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_paint.shader = preload("res://game/main/racing/shaders/footfalls.gdshader")
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.set_material(_paint)
	for i in 11:
		mesh.set_uv2(Vector2(i,0))
		for p: Vector2 in [Vector2(-1,-1),Vector2(-1,1),Vector2(1,-1),
				Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
			mesh.set_uv(p)
			mesh.add_vertex(Vector3(p.x*0.092,0,p.y*0.173))
	_batch.mesh = mesh.commit()
	_batch.transform_format = MultiMesh.TRANSFORM_3D
	_batch.use_custom_data = true
	_batch.instance_count = CAPACITY
	_batch.visible_instance_count = 0
	multimesh = _batch
	extra_cull_margin = 1.5


func _process(delta: float) -> void:
	if paused or _batch.visible_instance_count == 0:
		return
	_clock += delta
	if _clock >= _expiry:
		clear_marks()
	_paint.set_shader_parameter(&"clock", _clock)


func clear_marks() -> void:
	_next = 0
	_expiry = 0.
	_batch.visible_instance_count = 0


func contact(actor: Athlete, line: Line, previous: Vector2, current: Vector2, old_phase: float, speed: float) -> void:
	var gait := actor.gait
	var strike := gait.touchdown()
	var phase := fposmod(gait.phase + strike.x, 1.)
	old_phase = fposmod(old_phase + strike.x, 1.)
	if paused or (old_phase < 0.5) == (phase < 0.5):
		return
	# Sample between rendered frames at the instant the left or right foot lands.
	var fraction := 1.0 - fmod(phase,0.5)/maxf(0.00001,fposmod(phase-old_phase,1.0))
	var at := previous.lerp(current,fraction)
	var index := clampi(line.stations.bsearch(at.x)-1,0,line.stations.size()-2)
	var base := line.sample(at.x,at.y)
	var grade := (line.centres[index+1].y-line.centres[index].y)/(line.stations[index+1]-line.stations[index])
	var normal := (Vector3.UP+grade*base.basis.z).normalized()
	var facing := actor.basis.z.slide(normal).normalized()
	var side := normal.cross(facing)
	var foot := gait.pose.rest.Ankle_L if phase < 0.5 else gait.pose.rest.Ankle_R
	var pose := Transform3D(Basis(side, normal, facing),
			base.origin + side * foot.x + facing * strike.y + normal * .006)
	var ground := Ground.TURF if line.turf[index] else Ground.DIRT
	var state := Vector2.ZERO
	if sample_weather.is_valid():
		state = sample_weather.call(pose, speed, ground, actor.runner_id, phase < .5)
	stamp(pose, speed, ground, actor.runner_id, state, phase < .5)


func stamp(pose: Transform3D, speed: float, ground: Ground, runner_id: int, state: Vector2, left: bool) -> void:
	if paused:
		return
	_batch.set_instance_transform(_next,pose)
	var variation := fposmod(runner_id*0.357 + _next*0.618,1.0)
	# Ten exact bits even on half precision renderers. Keep dry turf/dirt
	# values unchanged. Moisture belongs to this print, not the next frame.
	var wet := roundi(state.x * 15.)
	var snow := roundi(state.y * 15.)
	var surface := ground + 4 * wet + 64 * snow
	# Mirror the inner arch by foot. Leave the old dry pack data unchanged.
	var force := minf(1., speed / 23.)
	if left and (wet or snow):
		force = -force
	_batch.set_instance_custom_data(_next, Color(_clock, variation, surface, force))
	var settles := local_wear and (snow > 0 or (ground == Ground.DIRT and wet >= 2))
	var lifetime := 1.25 if settles else (10. if snow else (4. if wet else 2.4))
	_expiry = maxf(_expiry, _clock + lifetime)
	_next = (_next+1)%CAPACITY
	if _batch.visible_instance_count < CAPACITY:
		_batch.visible_instance_count += 1
