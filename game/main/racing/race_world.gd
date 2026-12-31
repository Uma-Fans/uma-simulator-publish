extends Node3D

const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const RunnerSnapshot := preload("res://game/main/apis/race/models/RunnerSnapshot.gd")
const CourseSummary := preload("res://game/main/apis/catalog/models/CourseSummary.gd")
const RaceEntry := preload("res://game/main/apis/race/models/RaceEntry.gd")
const StartingProfile := preload("res://game/main/apis/catalog/models/StartingProfile.gd")
const Weather := preload("res://game/main/apis/race/models/Weather.gd")
const RunnerLight := preload("res://game/main/rendering/runner_light.gd")
const RegionIndex := preload("res://game/main/campus/region_index.gd")
const RaceCamera := preload("res://game/main/racing/race_camera.gd")
const PlaybackClock := preload("res://game/main/racing/playback_clock.gd")
const RaceCues := preload("res://game/main/racing/race_cues.gd")
const MotionPreview := preload("res://game/main/racing/motion_preview.gd")
const Gate := preload("res://game/main/racing/course/starting_gate.gd")
const Footfalls := preload("res://game/main/racing/runners/footfalls.gd")
const Arena := preload("res://game/main/racing/course/course_mesh.gd")
const Athlete := preload("res://game/main/racing/runners/athlete.gd")
const Line := preload("res://game/main/racing/course/course_line.gd")
const GameSettings := preload("res://game/main/settings/game_settings.gd")

const WeatherController := preload("res://game/main/rendering/weather/weather_controller.gd")

var weather_system: WeatherController
var weather_environment: Environment
var weather_sun: DirectionalLight3D
var settings := GameSettings.new()
var line: Line
var actors: Dictionary[int, Athlete] = {}
var controlled := 0
var arena := Arena.new()
var gate := Gate.new()
var marks := Footfalls.new()
var manual := false
var _turns: Dictionary[int, float] = {}
var _heading: Dictionary[int, float] = {}
var camera := RaceCamera.new()
var _targets: Dictionary[int, RunnerSnapshot] = {}
var _seen: Dictionary[int, Vector2] = {}
var _last_tick := -1
var cues := RaceCues.new()
var _playback := PlaybackClock.new()
var _preview := MotionPreview.new()
var _resuming := false
var _track_basis := Basis.IDENTITY
var _pose_frame := 0
var _frustum := Vector2.ZERO


func build(course_line: Line, course: CourseSummary, field: Array[RaceEntry],
		profiles: Dictionary[int, StartingProfile], player: int, weather: Weather.Value,
		visual_model: Node3D = null, condition := "Firm") -> void:
	line = course_line
	controlled = player
	var fill := _daylight()
	add_child(arena)
	arena.build(line, course)
	add_child(marks)
	add_child(camera)
	camera.setup(line, gate)
	var player_index := 0
	for i in field.size():
		var entry := field[i]
		var actor := Athlete.new()
		actor.pose_slot = i
		add_child(actor)
		actor.build(entry.runnerId, profiles[entry.profileId], true, null,
				visual_model if entry.runnerId == controlled else null)
		fill.bind_runner(actor)
		var inward := i == field.size() - 1 or (i > 0 and i % 2 == 1)
		actor.stage((line.outside if inward else -line.outside) if field.size() > 1 else 0.0)
		actors[actor.runner_id] = actor
		if actor.runner_id == controlled:
			player_index = i
			_preview.setup(line, entry.stats.power)
		var lane := line.width*0.5 + (i - (field.size()-1)*0.5)*Gate.PITCH
		_position(actor, 0.0, lane, 0.0, 0.0)
	add_child(gate)
	gate.transform = line.sample(0, line.width*0.5)
	gate.build(field.size(), line.outside, player_index, course.venue)
	cues.setup(self, field, controlled, settings.quality)
	weather_system = WeatherController.new()
	weather_system.name = "Weather"
	add_child(weather_system)
	weather_system.bind_race(self, weather, condition)
	_follow(0.0, true)


func countdown(number: int, seconds: float) -> void:
	gate.signal_lights(4 - number)
	camera.countdown(number, seconds)
	_follow(0, true)


func wait_for_grid(resuming: bool) -> void:
	_resuming = resuming
	camera.phase = RaceCamera.Phase.WAITING_FOR_GRID
	if resuming:
		gate.hide()
		hide()


func skill_feedback(id: int, kind: int, incoming: bool) -> void:
	cues.skill(id, kind, incoming)
	actors[controlled].skill_feedback(id, kind, incoming)


func local_intent(intent: Vector3) -> void:
	if not manual or _last_tick < 0 or player_finished():
		return
	cues.driving = intent.x > .05
	cues.pushing = intent.z > 0.0
	_preview.hold(intent)


func mark_sent(sequence: int) -> void:
	if manual and not player_finished():
		_preview.submit(_last_tick, sequence)


func buffer_frame(snapshot: RaceSnapshot) -> void:
	if _last_tick >= 0 and snapshot.tick > _last_tick:
		_playback.receive(snapshot, false)


func apply_frame(snapshot: RaceSnapshot) -> void:
	cues.observe(snapshot, line.length)
	_playback.receive(snapshot, _last_tick < 0)
	if _last_tick < 0:
		_preview.reset()
		var resuming := _resuming or snapshot.tick > 8
		for actor: Athlete in actors.values():
			actor.motion.release(resuming)
		if resuming:
			gate.hide()
		else:
			gate.release()
	for record in snapshot.field:
		var runner := record.runnerId
		if runner == controlled:
			var elapsed := snapshot.tick - _last_tick if _last_tick >= 0 else 0
			_preview.reconcile(snapshot.accepted, elapsed, record, _targets.get(runner))
		_targets[runner] = record
		actors[runner].observe(record, snapshot.field, line.length, line.outside)
		if _last_tick < 0:
			var pace := actors[runner].motion.coast(0.0, record.speed, record.finishTime != null)
			_position(actors[runner], record.metres, record.lane, pace, 0.0)
	var first := _last_tick < 0
	_last_tick = snapshot.tick
	if first:
		camera.release(_track_yaw())
		_follow(0, true)
	if snapshot.finished:
		camera.phase = RaceCamera.Phase.FINISH_REVIEW
	arena.update_clock(_last_tick, camera.position)
	arena.finish_line.update(line.length - _targets[controlled].metres, line.period)


func _process(delta: float) -> void:
	if _last_tick < 0 and not _resuming:
		for runner: Athlete in actors.values():
			runner.animate(delta, 0.0)
	_playback.advance(delta)
	if weather_system:
		weather_system.active = is_visible_in_tree()
		weather_system.playing = weather_system.active and _last_tick >= 0
		if _playback.current:
			weather_system.display_race(lerpf(_playback.previous.tick, _playback.current.tick, _playback.weight))
	_pose_frame += 1
	var pixels := camera.get_viewport().get_visible_rect().size
	_frustum.y = tan(deg_to_rad(camera.fov * .5))
	_frustum.x = _frustum.y * pixels.x / maxf(pixels.y, 1)
	for id: int in _targets:
		var runner := _targets[id]
		var location := _seen[id]
		var a := _playback.previous.runners[id]
		var b := _playback.current.runners[id]
		var m := lerpf(a.metres, b.metres, _playback.weight)
		var lane := lerpf(a.lane, b.lane, _playback.weight)
		var actor := actors[id]
		var speed := actor.motion.speed
		if runner.finishTime == null:
			var recorded := lerpf(a.speed, b.speed, _playback.weight)
			if manual and id == controlled:
				_preview.display(delta, Vector2(m, lane), recorded, runner, _targets, _playback,
						_last_tick, cues.normal, cues.efficiency, camera.track_relative)
				m += _preview.offset.x
				lane += _preview.offset.y
				recorded = _preview.speed
			speed = actor.motion.coast(delta, recorded, false)
		else:
			# A packet can end partway through a step. Spend the
			# time to the tape once, then integrate only the rest beyond it.
			var gap := maxf(0, runner.metres - location.x)
			var to_line := gap / maxf(.01, speed)
			if to_line > delta and speed > .01:
				m = location.x + speed * delta
			else:
				m = runner.metres
				speed = actor.motion.coast(maxf(0, delta - to_line), runner.speed, true)
		var phase := actor.gait.phase if actor.gait else 0.0
		var footing := actor.last_footing
		_position(actor, m, lane, speed, delta)
		if actor.gait and actor.gait.pose.rig and speed > 3.0 and not footing.is_equal_approx(actor.last_footing) \
				and camera.position.distance_squared_to(actor.position) < 45*45:
			marks.contact(actor,line,footing,actor.last_footing,phase,speed)
	if actors.has(controlled):
		gate.retire(_seen[controlled].x, _last_tick)
		_follow(delta, false)
	cues.animate(delta, camera, actors)
	if weather_system:
		weather_system.present(delta, 1.)


func _position(actor: Athlete, m: float, lane: float, speed: float, delta: float) -> void:
	var id := actor.runner_id
	# Facing and gait use the same displacement the eye sees, including local
	# steering. Never add a second root bank to the stride rig's turn lean.
	var anchor := line.sample(m, lane)
	if id == controlled:
		_track_basis = anchor.basis
	var predicting := manual and id == controlled and _preview.visible and not player_finished()
	if predicting:
		# When a packet is late the only apparent movement can be the
		# correction itself. Never cache its direction as a physical turn.
		_turns[id] = _preview.heading * line.outside
	elif delta > 0:
		var travel := anchor.origin - actor.position
		if travel.length_squared() > 0.00000001:
			_turns[id] = atan2(travel.dot(anchor.basis.x), travel.dot(-anchor.basis.z))
	else:
		_turns[id] = 0.0
	_seen[id] = Vector2(m, lane)
	# Draw the coast along the finish straight. Authoritative metres and
	# lanes in _seen still end at the tape, including during replay.
	if actor.motion.runout > 0.0:
		anchor.origin -= anchor.basis.z * actor.motion.runout
	# The existing campus rigs face their local +Z. The camera looks down -Z.
	var climb := (anchor.origin.y - actor.position.y) / delta if delta > 0 else 0.0
	var target := _turns[id]
	if actor.motion.runout > 0.0:
		target = 0.0
	elif manual and id == controlled and speed < 0.01 and _last_tick >= 0:
		target = -camera.steering_angle(_track_yaw())
	var previous: float = _heading.get(id, 0.0) if delta > 0 else target
	var turn := rotate_toward(previous, target, 16.0*delta)
	if predicting:
		# The preview has already integrated its turn. A second rotation
		# filter here would add a frame of latency and lean the rig twice.
		turn = target
	_heading[id] = turn
	actor.transform = anchor.rotated_local(Vector3.UP, PI - turn)
	# Auto/replay grids can advertise a nonzero seed speed at tick zero.
	var pace := 0.0 if _last_tick < 8 and m == 0 else speed
	actor.sample_pose(delta, pace, _seen[id], climb, _pose_frame, _pose_period(actor, delta))


func _pose_period(actor: Athlete, delta: float) -> int:
	if actor.runner_id == controlled or _last_tick < 8 or delta <= 0:
		return 1
	# Test the next pose against a padded view to promote a rival before
	# their centre enters the frame. Root motion always runs at display rate.
	var eye := (actor.position + Vector3.UP - camera.position) * camera.basis
	var depth := -eye.z
	var offscreen := depth < -1.5 or absf(eye.x) > depth * _frustum.x + 2.5 \
			or absf(eye.y) > depth * _frustum.y + 2.5
	var distance := eye.length_squared()
	if not offscreen and distance < 15.0 * 15.0:
		return 1
	var hz := 15.0 if offscreen else 20.0 if distance > 35.0 * 35.0 else 30.0
	return maxi(1, roundi(1.0 / (delta * hz)))


func _track_yaw() -> float:
	return RaceCamera.track_yaw(_track_basis)


func course_bearing() -> float:
	return angle_difference(_track_yaw(), camera.view_yaw())


func player_marker() -> Vector2:
	if _last_tick < 0:
		return Vector2(-1, -1)
	var top := actors[controlled].global_position + Vector3.UP * 2.12
	return camera.unproject_position(top) / get_viewport().get_visible_rect().size


func player_finished() -> bool:
	return _targets.has(controlled) and _targets[controlled].finishTime != null


func finish_hold() -> float:
	# Show the controlled runner all the way through the stop. Escape
	# can still leave immediately with the final authoritative result.
	return maxf(1.4, actors[controlled].motion.remaining() + 1.4)


# The follow camera may look into the next bend or over the runner's shoulder.
# Neither affects input. Free steering projects at the predicted application
# station, never against the delayed pack. The panel applies the outside sign.
func track_axes(stick: Vector2) -> Vector2:
	var heading := 0.0
	if not camera.track_relative:
		var m := _targets[controlled]
		heading = line.camera_yaw(_preview.application_station(m))
	return camera.project_input(stick, heading)


func _follow(delta: float, snap: bool) -> void:
	camera.follow(actors[controlled], _seen[controlled], _track_basis, manual, delta, snap, player_finished(), cues)


func _daylight() -> RunnerLight:
	# A race and its replay share the academy's 14:00 light, independent of
	# the player's walking clock. Never mutate the live campus environment.
	var world := WorldEnvironment.new()
	var daylight := RegionIndex.environment()
	var env := daylight.duplicate() as Environment
	env.sky = daylight.sky.duplicate()
	env.sky.radiance_size = Sky.RADIANCE_SIZE_128
	world.environment = env
	weather_environment = env
	add_child(world)
	# Frame 1 of tools/tracen/lookbook.py, converted from Blender Z-up
	# and linear RGB as in tools/walk/pack/pack_campus.gd. Use live cascades
	# along the course because the shadow bake covers the school alone.
	var sun := DirectionalLight3D.new()
	sun.basis = Basis.looking_at(-Vector3(-52, 82, 53))
	sun.light_color = Color(1.0, 0.932, 0.824).linear_to_srgb()
	sun.light_energy = 3.2 * 1.48 / PI
	sun.light_angular_distance = 0.66
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.shadow_enabled = true
	sun.shadow_bias = 0.028
	sun.shadow_normal_bias = 0.55
	sun.directional_shadow_max_distance = 110.0
	add_child(sun)
	weather_sun = sun
	var fill := RunnerLight.new()
	add_child(fill)
	fill.install_fill()
	fill.set_fill(RunnerLight.OUTDOORS, Color.WHITE)
	return fill
