# Sample the same diffuse field used by the architecture. The two soft lobes
# only illuminate the selected model. Layer 20 belongs to the mirror surfaces.
extends "res://game/main/rendering/runner_light.gd"

const Player := preload("res://game/main/player/player.gd")
const Clock := preload("res://game/main/campus/academy_clock.gd")
const SolarCycle := preload("res://game/main/rendering/solar_cycle.gd")
const CharacterMaterials := preload("res://game/main/rendering/character_materials.gd")

const PROBE := &"_academy_light_probe"

@onready var player: Player = $"../Player"
@onready var daylight: WorldEnvironment = $"../Daylight"
@onready var clock: Clock = $"../Clock"
var cycle := SolarCycle.new()
var field: PackedByteArray
var light := OUTDOORS
var exterior_exposure: float
var last_eye := Vector3.INF
var _bound: Node3D
var _sample_point := Vector3.INF
var _player_probe: Color


func _ready() -> void:
	var campus := $"../Campus".get_child(0)
	field = campus.get_meta("light_samples", PackedByteArray())
	if field.size() != 256 * 256 * 32 * 4:
		push_error("Rebuild art/academy.scn to install the campus light probes.")
		set_process(false)
		return
	install_fill()
	daylight.environment = daylight.environment.duplicate()
	cycle.install(campus, daylight.environment)
	cycle.update(clock.minutes)
	exterior_exposure = daylight.environment.tonemap_exposure
	player.character_changed.connect(_sync_player.unbind(3))
	player.appearance_changed.connect(_sync_player.unbind(2))
	_sync_player()


# A world swap can emit both signals. Gallery previews and rescans can
# also notify portraits while the same world model is still in use.
func _sync_player() -> void:
	if _bound != player.model:
		bind_character(player.model)


## Call again on the same root after replacing clothing meshes. The runner
## group also contains NPCs, so only own the player's extra light layer here.
func bind_character(model: Node3D) -> void:
	unbind_character()
	if not is_instance_valid(model):
		return
	_bound = model
	if model.has_meta(&"_character_materials") and not model.is_in_group(CharacterMaterials.RUNNERS):
		model.add_to_group(CharacterMaterials.RUNNERS)
	bind_runner(model)
	_sample_point = Vector3.INF
	light = _player_sample()


func unbind_character() -> void:
	if is_instance_valid(_bound):
		for part: MeshInstance3D in _bound.find_children("*", "MeshInstance3D", true, false):
			part.layers &= ~CHARACTER
		if _bound.is_in_group(CharacterMaterials.RUNNERS):
			_bound.remove_from_group(CharacterMaterials.RUNNERS)
		_bound.remove_meta(PROBE)
		if _bound.has_meta(&"_character_materials"):
			CharacterMaterials.set_lighting(_bound, Vector4.ZERO)
	_bound = null


func _player_sample() -> Color:
	var point := player.global_position + Vector3.UP
	if point != _sample_point:
		_sample_point = point
		_player_probe = sample(point)
	return _player_probe


func _texel(at: int) -> Color:
	return Color8(field[at], field[at+1], field[at+2], field[at+3])


func _plane(at: int, fraction: Vector3) -> Color:
	var a := _texel(at).lerp(_texel(at+4), fraction.x)
	var b := _texel(at+1024).lerp(_texel(at+1028), fraction.x)
	return a.lerp(b, fraction.z)


func sample(point: Vector3) -> Color:
	var cell := (point + Vector3(192, 0, 272)) / Vector3(1.5, 0.75, 1.5) - Vector3.ONE * 0.5
	var edge := maxf(maxf(absf(cell.x - 127.5), absf(cell.z - 127.5)) / 128., point.y / 24.)
	if edge >= 1.0:
		return OUTDOORS
	cell = cell.clamp(Vector3.ZERO, Vector3(255, 31, 255))
	var origin := cell.floor().min(Vector3(254, 30, 254))
	var at := 4 * int(origin.x + 256 * origin.z + 65536 * origin.y)
	var fraction := cell - origin
	var a := _plane(at, fraction)
	var b := _plane(at + 262144, fraction)
	return a.lerp(b, fraction.y).lerp(OUTDOORS, smoothstep(0.956, 1., edge))


func _process(delta: float) -> void:
	cycle.update(clock.minutes)
	light = light.lerp(_player_sample(), 1. - exp(-10. * delta))
	set_fill(light, cycle.tint, 1. - cycle.twilight)
	_light_runners()
	var camera := get_viewport().get_camera_3d()
	if camera:
		_adapt(camera.global_position, delta)


func _light_runners() -> void:
	# Each GLB gets its own material overrides. A race or a portrait can
	# show the same character in another viewport at the same time.
	var grey := cycle.tint.g
	var sky_tint := cycle.tint.lerp(Color(grey, grey, grey), .28 * cycle.twilight)
	for model: Node3D in get_tree().get_nodes_in_group(CharacterMaterials.RUNNERS):
		if model.get_viewport() != get_viewport():
			continue
		if cycle.twilight <= 0.:
			CharacterMaterials.set_lighting(model, Vector4.ZERO)
			continue
		var point := model.global_position + Vector3.UP * 1.2
		# The baked volume and floor plan are invariant under time changes.
		# Cache on the model so despawning never retains a runner or its rig.
		var cached: Array = model.get_meta(PROBE) if model.has_meta(PROBE) else []
		if cached.is_empty():
			cached = [point, sample(point), cycle.rooms.at(point)]
			model.set_meta(PROBE, cached)
		elif cached[0] != point:
			cached[0] = point
			cached[1] = sample(point)
			cached[2] = cycle.rooms.at(point)
		var probe: Color = cached[1]
		var room: float = cached[2]
		# Broad, indirect fill only. The actual lights supply their own
		# gradients, colours and occlusion in the character light shader.
		var open := smoothstep(.02, .84, probe.a)
		var reflected := Color(probe.r, probe.g, probe.b)
		var tint := sky_tint * (Color.WHITE * (.185 + .21 * open) + reflected * .15)
		var indoor := Color(.19, .15, .12) + reflected * .34
		var ambient := tint.lerp(indoor, room * cycle.lamps.strength)
		CharacterMaterials.set_lighting(model, Vector4(ambient.r, ambient.g, ambient.b, cycle.twilight))


func _adapt(eye: Vector3, delta: float) -> void:
	# Meter the space around the eye so a white wall or a passing character
	# cannot pump exposure. A camera cut can enter a new room instantly.
	var ambient := sample(eye)
	var indoors := 1. - smoothstep(.015, .24, ambient.a)
	var gain := indoors * lerpf(.44, .24, smoothstep(.08, .37, ambient.g))
	var room := cycle.rooms.at(eye)
	cycle.lamps.update_view(eye, room)
	var night_gain := lerpf(.08, .23, room)
	gain = lerpf(gain, night_gain, cycle.twilight)
	var goal := exterior_exposure * (1. + gain)
	var factor := 1. if eye.distance_squared_to(last_eye) > 36. else 1. - exp(-2.8 * delta)
	var scene := daylight.environment
	scene.tonemap_exposure = lerpf(scene.tonemap_exposure, goal, factor)
	last_eye = eye
