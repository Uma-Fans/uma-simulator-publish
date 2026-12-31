## Cosmetic state for one campus or race viewport. Neither stance nor
## simulation speed depends on this observer.
extends Node

const Materials := preload("res://game/main/rendering/character_materials.gd")
const Drips := preload("res://game/main/rendering/weather/runners/runner_drips.gd")
const Tips := preload("res://game/main/rendering/weather/runners/drip_tips.gd")
const Footfalls := preload("res://game/main/racing/runners/footfalls.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const SurfaceWater := preload("res://game/main/rendering/weather/runners/surface_water.gd")
const GroundWear := preload("res://game/main/rendering/weather/runners/ground_wear.gd")
const NPC_RANGE := [22., 16., 10.]

var _weather
var _player
var _focus: Node3D
var _life
var _marks: Footfalls
var _controlled := 0
var _last: Dictionary[int, Vector4] = {}
var _soles: Dictionary[int, Vector4] = {} # water on L/R, expiry of L/R
var _time := 0.
var _wear: GroundWear
var _damp := false
var _drips: Drips
var _resample := true
var _trainee := -1
var _player_strands := Vector2.ZERO
var _contacts := false


func bind_campus(player) -> void:
	_player = player
	_focus = player
	_life = player.get_node_or_null("../CampusLife")
	player.movement_changed.connect(_on_movement)


func bind_race(marks: Footfalls, controlled := 0, focus: Node3D = null) -> void:
	_marks = marks
	_focus = focus
	_controlled = controlled
	_marks.sample_weather = _sample
	_marks.local_wear = focus != null


func reset_contacts() -> void:
	reset_drips()
	_last.clear()
	_soles.clear()
	if _wear:
		_wear.clear()
	if _marks:
		_marks.clear_marks()


func update_weather(controller, delta: float) -> void:
	_weather = controller
	var running: bool = controller.active and controller.playing
	if running:
		_time += delta
	if _wear:
		_wear.visible = controller.active
		if running and is_instance_valid(_focus) and _wear.multimesh.visible_instance_count:
			_advance_wear(controller.surface_delta)
	if _marks:
		_marks.paused = not running
		if not controller.is_race:
			_marks.visible = controller.active
	var powder: float = maxf(controller.cover, controller.shade_cover)
	_contacts = running and maxf(controller.wetness, maxf(controller.mud, powder)) >= .034
	if not _contacts and not _last.is_empty():
		_last.clear()
		_soles.clear()
	if _drips:
		if running:
			_drips.advance(delta)
		else:
			_drips.reset()
	if not controller.active or (not controller.playing and not controller.is_race):
		return
	if not _damp and controller.rain == 0. and controller.snow == 0.:
		return
	_update_runners(controller, delta, running)


func _update_runners(controller, delta: float, running: bool) -> void:
	_damp = false
	var camera := controller.get(&"camera") as Camera3D
	var previous_trainee := _trainee
	_trainee = -1
	for model: Node3D in get_tree().get_nodes_in_group(Materials.RUNNERS):
		if model.get_viewport() != get_viewport() or model.is_queued_for_deletion():
			continue
		var player: bool = _player != null and model.get_parent() == _player.facing
		var point := model.global_position + Vector3.UP * 1.2
		var exposure: float = controller.exposure_at(point)
		var target := Vector2(controller.rain, controller.snow) * exposure
		var state := target
		var strands := Vector2.ONE * target.x
		if camera and controller.rain > .0 and camera.global_position.distance_squared_to(point) < 196.:
			# The head and trailing tail cross an eave at different times.
			strands.x = controller.rain * controller.exposure_at(point + Vector3.UP * .35)
			strands.y = controller.rain * controller.exposure_at(point - model.global_basis.z * .32)
		if not controller.is_race or (running and not _resample and delta > 0. and exposure < .999):
			# Sheltered runners keep drying. Resumes and seeks instead use
			# the sampled event immediately, without replaying old drips.
			var previous: Vector2 = model.get_meta(Materials.MOISTURE, Vector2.ZERO)
			state.x = move_toward(previous.x, target.x, delta * (.34 if target.x > previous.x else .042))
			state.y = move_toward(previous.y, target.y, delta * (.22 if target.y > previous.y else .11))
			state.x = minf(1., state.x + .62 * maxf(0., previous.y - state.y))
			var old: Vector2 = model.get_meta(Materials.STRANDS, Vector2.ZERO)
			if player and _player.selected == previous_trainee:
				old = _player_strands
			strands.x = move_toward(old.x, strands.x, delta * (.46 if strands.x > old.x else .072))
			strands.y = move_toward(old.y, strands.y, delta * (.39 if strands.y > old.y else .056))
		if player:
			# Only a successful swap changes the bound model. Fresh fabric
			# starts dry, while the same trainee keeps wet hair and tail.
			_trainee = _player.selected
			_player_strands = strands
		Materials.set_weather(model, state, strands)
		_damp = _damp or state != Vector2.ZERO or strands != Vector2.ZERO
		if running and camera and delta > .0 and maxf(state.x, maxf(strands.x, strands.y)) > Drips.MIN_WATER \
				and model.has_meta(Tips.META) and not (player and _player.activity.mode == _player.Mode.SWIM):
			if not _drips:
				_drips = Drips.new()
				add_child(_drips)
			_drips.follow(model, camera, controller.quality, player or model.get_parent() == _focus,
					Vector3(state.x, strands.x, strands.y), delta)
	_resample = false


func reset_drips() -> void:
	_resample = true
	if _drips:
		_drips.reset()


func _advance_wear(elapsed: float) -> void:
	_wear.advance(_focus.global_position, _weather.quality, elapsed, _weather.snow,
			Vector4(_weather.cover, _weather.shade_cover, _weather.mud, _weather.wetness))


func _sample(pose: Transform3D, speed: float, ground: Footfalls.Ground, id: int, left: bool) -> Vector2:
	if not _contacts:
		return Vector2.ZERO
	var point := pose.origin
	var open: float = _weather.exposure_at(point + .08 * Vector3.UP)
	if open <= .001:
		return Vector2.ZERO
	var shade := 0.
	if not _weather.is_race:
		var sky: float = _weather.sky_at(point)
		shade = 1. - smoothstep(.27, .94, sky)
		if point.y < .4:
			open *= .66 + .34 * smoothstep(.10, .61, sky)
	var dirt := ground == Footfalls.Ground.DIRT
	var water: float = (_weather.mud if dirt else _weather.wetness) * open
	if ground == Footfalls.Ground.TURF:
		# Wet grass retains moisture, but does not pool like stone.
		water *= .6
	else:
		water = SurfaceWater.amount(point, pose.basis.y.y, _weather.pools * open, water, dirt)
	var powder := lerpf(_weather.cover, _weather.shade_cover, shade) * open
	if is_instance_valid(_focus) and (powder >= .034 or (dirt and water >= .1)):
		if not _wear:
			_wear = GroundWear.new()
			add_child(_wear)
		if not _wear.multimesh.visible_instance_count:
			_advance_wear(0.)
		var pressure := _wear.press(pose, ground, powder, shade, left)
		# Compacted snow throws less powder. Meltwater and churned earth
		# give subsequent steps a heavier, wetter sound in that same spot.
		var slush := smoothstep(.01, .38, powder) * (1. - smoothstep(.25, .63, powder))
		powder *= 1. - .72 * pressure
		water = minf(1., water + pressure * (.23 * slush + (.18 * water if dirt else 0.)))
	var state := Vector2(water, powder)
	if maxf(state.x, state.y) < .034:
		return Vector2.ZERO
	_weather.contact(point, state.x, state.y, speed, dirt, id == _controlled)
	return state


func _on_movement(speed: float) -> void:
	if not _contacts:
		return
	if _player.activity.mode != _player.Mode.GROUND or _player.ground.airborne or not _player.is_on_floor():
		_last.erase(0)
		_soles.erase(0)
	else:
		_follow(_player, _player.facing, _player.gait, speed, 0)
	# The same physics tick provides a safe place to raycast the preceding
	# sampled poses of nearby classmates. No ray is needed between plants.
	if not _life:
		return
	var radius: float = NPC_RANGE[_weather.quality]
	for walker in _life.walkers.values():
		if not walker.visual or not walker.is_visible_in_tree() or not walker.is_on_floor() \
				or walker.global_position.distance_squared_to(_player.global_position) > radius * radius:
			_last.erase(walker.runner_id)
			_soles.erase(walker.runner_id)
			continue
		var gait: Gait = walker.visual.gait
		if gait:
			_follow(walker, walker.visual, gait, gait.speed, walker.runner_id)


func _follow(body: CharacterBody3D, facing: Node3D, gait: Gait, speed: float, id: int) -> void:
	if not gait.pose.rig or speed < .1 or gait.pose.motion != Gait.Pose.Motion.GROUND:
		_last.erase(id)
		return
	var p := body.global_position
	var strike := gait.touchdown()
	var phase := fposmod(gait.phase + strike.x, 1.)
	var old: Vector4 = _last.get(id, Vector4.INF)
	if phase == old.w:
		# A distant walker's rig can sample less often than its capsule.
		return
	_last[id] = Vector4(p.x, p.y, p.z, phase)
	var previous := Vector3(old.x, old.y, old.z)
	# Warps, resets and model re-entry must never draw a line across the map.
	if previous.distance_squared_to(p) > 1.:
		_soles.erase(id)
		return
	if (old.w < .5) == (phase < .5) or previous.is_equal_approx(p) or fposmod(phase - old.w, 1.) > .5:
		return
	var fraction := 1. - fmod(phase, .5) / maxf(.00001, fposmod(phase - old.w, 1.))
	var foot := gait.pose.rest.Ankle_L if phase < .5 else gait.pose.rest.Ankle_R
	var point := previous.lerp(p, fraction) + facing.global_basis.x * foot.x + facing.global_basis.z * strike.y
	var ray := PhysicsRayQueryParameters3D.create(point + Vector3.UP * .23, point - Vector3.UP * .34, 1)
	var hit := body.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < .65:
		return
	var ground := _ground(hit.collider, hit.position)
	var normal: Vector3 = hit.normal
	var forward := facing.global_basis.z.slide(normal).normalized()
	var pose := Transform3D(Basis(normal.cross(forward), normal, forward), hit.position + normal * .006)
	var state := _sample(pose, speed, ground, id, phase < .5)
	# Residual water travels a few steps under cover. It cannot produce
	# a second impact sound, spray or another source of standing water.
	var soles: Vector4 = _soles.get(id, Vector4.ZERO)
	var side := 0 if phase < .5 else 1
	if state == Vector2.ZERO:
		if _time >= soles[side + 2] or soles[side] < .08:
			return
		ground = Footfalls.Ground.TRANSFER
		state.x = soles[side]
		soles[side] *= .46
	else:
		soles[side] = state.x * .50
		soles[side + 2] = _time + 3.
	_soles[id] = soles
	if not _marks:
		_marks = Footfalls.new()
		add_child(_marks)
		_marks.local_wear = true
	_marks.stamp(pose, speed, ground, id, state, phase < .5)


func _ground(body: Node, point: Vector3) -> Footfalls.Ground:
	# pack_campus places each collision body immediately after its prop.
	if body.get_index() > 0:
		var prop := body.get_parent().get_child(body.get_index() - 1)
		var label := String(prop.get_meta(&"source_name", "")).to_lower()
		if label.begins_with("main oval") and prop is MeshInstance3D:
			# One collider spans the entire oval. Match the concentric
			# strips built by tools/tracen/sports/track.py on bends too.
			var bounds: AABB = prop.get_aabb()
			var offset: Vector3 = prop.to_local(point) - bounds.get_center()
			var half := .5 * (bounds.size.x - bounds.size.z)
			var r := Vector2(maxf(0., absf(offset.x) - half), offset.z).length()
			if (r >= 32. and r < 38.) or (r >= 41. and r < 51.) or (r >= 74. and r < 84.):
				return Footfalls.Ground.DIRT
			return Footfalls.Ground.TURF
		if label.begins_with("six warmup circuits"):
			return Footfalls.Ground.DIRT
		if "harrowed" in label or "cinder" in label or "clay border" in label or "river sand" in label:
			return Footfalls.Ground.DIRT
		if "lawn" in label or "turf" in label or "grass" in label or "rye" in label:
			return Footfalls.Ground.TURF
	return Footfalls.Ground.PATH
