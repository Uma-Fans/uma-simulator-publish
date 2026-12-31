extends "res://game/main/activities/player_activity.gd"

const BoardingPath := preload("res://game/main/activities/cycling/boarding_path.gd")
const Cycle := preload("res://game/main/activities/cycling/cycle.gd")
const Clearance := preload("res://game/main/activities/cycling/ride_clearance.gd")
const RidePace := preload("res://game/main/activities/cycling/ride_pace.gd")
const Pace := RidePace.Pace
const Ground := preload("res://game/main/player/ground.gd")
const Pool := preload("res://game/main/activities/swimming/pool.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const RiderPose := preload("res://game/main/activities/cycling/rider_pose.gd")
const MOUNT_TIME := 0.68

enum Phase { OFF, BOARDING, RIDING, BRAKING, EXITING }

var active: bool:
	get: return _phase != Phase.OFF
var bike: Cycle
var speed := 0.0
var crank := 0.0
var mount := 0.0
var _phase := Phase.OFF
var _blocked := false
var _bank := 0.0
var _effort := 0.0
var _wind := 0.0
var _rise := 0.0
var _plant_time := 0.0
var _seated := 0.0
var dab := 0.0
const PLANT := .27
var _distance := 0.0
var _anchor: Vector3
var _heading: float
var _standing: Vector3
var _yaw: float
var _arc: Vector3
var _turn: float
var _side := 0.0
var _ground: Ground
var _pool: Pool
var _pace := RidePace.new()
var _clearance: Clearance


func _init(player: CharacterBody3D, facing: Node3D, gait: Gait, ground: Ground, pool: Pool) -> void:
	super(Mode.BIKE, player, facing, gait)
	_ground = ground
	_pool = pool
	_clearance = Clearance.new(player, pool)


func start(spot: Dictionary) -> bool:
	if active or spot.get("kind") != "bike":
		return false
	var target := spot.node as Cycle
	if not target or target.visible or not is_instance_valid(target.source) or not target.source.is_visible_in_tree():
		return false
	var parked := target.parked_transform()
	if not parked.origin.is_equal_approx(spot.point) or not BoardingPath.clear_path(_player, parked.origin, target.collider):
		return false
	bike = target
	bike.global_transform = parked
	_anchor = bike.global_position
	_heading = bike.global_rotation.y
	_standing = _player.global_position
	_yaw = _facing.rotation.y
	_approach(spot.arc)
	_player.velocity = Vector3.ZERO
	_facing.position.y = 0.0
	bike.take()
	bike.reparent(_facing)
	bike.global_transform = Transform3D(Basis(Vector3.UP, _heading + _turn), _anchor)
	_phase = Phase.BOARDING
	_blocked = false
	crank = bike.layout.rest_angle
	_distance = 0.0
	return true


func release() -> void:
	if _phase == Phase.BOARDING:
		# Back out to the original standing position if interrupted.
		_phase = Phase.EXITING
	elif _phase == Phase.RIDING:
		_phase = Phase.BRAKING


func reset() -> void:
	if active:
		# Keep the last supported position even if reset during a fall.
		bike.reparent(bike.source.get_parent())
		bike.global_transform = Transform3D(Basis(Vector3.UP, _heading), _anchor)
		bike.park()
	_phase = Phase.OFF
	_pace.reset()
	_bank = 0.0
	_effort = 0.0
	_wind = 0.0
	_rise = 0.0
	_seated = 0.0
	_plant_time = 0.0
	dab = 0.0
	_facing.rotation.z = 0.0
	speed = 0.0
	mount = 0.0


func mounted() -> bool:
	return _phase in [Phase.RIDING, Phase.BRAKING]


func tick(delta: float, _stick: Vector2, direction: Vector3) -> bool:
	var typing := _player.get_viewport().gui_get_focus_owner() is LineEdit
	var pace := Pace.CRUISE if typing else RidePace.controls()
	if typing or _phase != Phase.RIDING:
		direction = Vector3.ZERO
	var before := _player.global_position
	var prior := speed
	var driving := not direction.is_zero_approx()
	var yaw := _facing.rotation.y
	if mounted():
		if not bike.stationary:
			_pace.steer(_facing, direction, speed, delta)
		speed = _pace.advance(speed, delta, pace, driving, bike.stationary, _phase == Phase.BRAKING)
		if not bike.stationary and speed > RidePace.CRUISE:
			speed = minf(speed, _sprint_limit())
		if driving:
			_blocked = false
		_motion(delta, yaw)
	var distance := (_player.global_position - before).slide(Vector3.UP).length()
	# Rotate the common parent around the wheel contact line. Steering,
	# collision and parking continue to use the horizontal heading.
	var rate := angle_difference(yaw, _facing.rotation.y) / delta
	_bank = RiderPose.corner(_bank, 0.0 if bike.stationary else speed, rate, delta)
	_facing.rotation.z = _bank
	_load(delta, (speed - prior) / delta, pace, driving)
	_animate(delta, distance, driving)
	return active


# The server checks every timed split against the session's venue. Apply
# that envelope from approach through finish, including the first gate.
func _sprint_limit() -> float:
	var career := _player.get_node_or_null("../Career")
	if career and career.field and career.field.exercise:
		var exercise: RefCounted = career.field.exercise
		if exercise.kind == "Cycling":
			return minf(RidePace.SPRINT, exercise.layout.cycle.motion.speed)
	return RidePace.SPRINT


func _motion(delta: float, yaw: float) -> void:
	if _phase == Phase.BRAKING and speed == 0.0 and _player.is_on_floor() and (bike.stationary or _plant_time >= PLANT + .08):
		_dismount()
		if not mounted():
			return
	var travel := Vector3.ZERO
	if not bike.stationary and (speed > 0 or yaw != _facing.rotation.y):
		var forward := _facing.global_basis.z
		speed = _clearance.limit(speed, forward, _gait.pose.size, delta)
		if _clearance.turn_blocked:
			_facing.rotation.y = yaw
		travel = forward * speed
	var before := _player.global_position
	_ground.move(_player, travel, delta, _gait, false)
	if not bike.stationary:
		# A glancing slide can differ from the intended ray. Never carry
		# a blocked capsule's requested velocity into the next pull.
		var actual := (_player.global_position - before).slide(Vector3.UP).length() / delta
		if actual < speed - .05:
			speed = actual


func _load(delta: float, acceleration: float, pace: Pace, driving: bool) -> void:
	var demand := 0.0
	var drive := 0.0
	if driving:
		var cruise := RidePace.TRAINER_CRUISE if bike.stationary else RidePace.CRUISE
		var sprint := RidePace.TRAINER_SPRINT if bike.stationary else RidePace.SPRINT
		var push := smoothstep(0.0, RidePace.PULL, acceleration)
		var power := smoothstep(cruise, sprint, speed) if pace == Pace.SPRINT else 0.0
		demand = clampf(.45 * minf(1, speed / cruise) + .55 * power + .6 * push, 0.0, 1.0)
		if pace == Pace.EASY or acceleration < -.5:
			demand = .12 * smoothstep(0, 2, speed)
		elif pace == Pace.SPRINT:
			drive = maxf(push, .90 * power)
		elif not bike.stationary:
			drive = push * (1 - smoothstep(1.2, 4.8, speed))
	_effort = lerpf(_effort, demand, 1.0 - exp(-7.0 * delta))
	if mounted() and not bike.stationary:
		var stopped := speed < .01 and _distance > .36
		var stopping := _phase == Phase.BRAKING or stopped or (not driving and (_distance > .36 or pace == Pace.EASY))
		var plant := stopping and speed < 1.58 and _player.is_on_floor()
		_plant_time = move_toward(_plant_time, PLANT + .082 if plant else 0.0, delta)
		dab = smoothstep(0, PLANT, _plant_time)
	_rise = lerpf(_rise, drive * (1.0 - dab), 1 - exp(-8 * delta))


func _dismount() -> void:
	# Check both sides, then the space behind the rear wheel, before
	# restoring any collision belonging to the parking spot.
	var space := _player.get_world_3d().direct_space_state
	for step: Vector3 in [Vector3.LEFT * 0.6, Vector3.RIGHT * 0.6, Vector3.FORWARD * 1.12]:
		var foot := _player.global_position + _facing.global_basis * step
		var floor_ray := PhysicsRayQueryParameters3D.create(foot + Vector3.UP * 0.18,
				foot - Vector3.UP * 0.24, _player.collision_mask)
		var floor_hit := space.intersect_ray(floor_ray)
		if floor_hit and floor_hit.normal.y > 0.7 and not _pool.inside(floor_hit.position, .27) \
				and BoardingPath.clear_path(_player, floor_hit.position):
			var parked := Transform3D(Basis(Vector3.UP, _heading), _anchor)
			var arc := BoardingPath.boarding_arc(_player, floor_hit.position, parked, bike.collider)
			if not arc.is_finite():
				continue
			_standing = floor_hit.position
			_yaw = _heading
			_approach(arc)
			_phase = Phase.EXITING
			_player.velocity = Vector3.ZERO
			return
	_blocked = true
	_phase = Phase.RIDING


func _approach(arc: Vector3) -> void:
	_arc = arc
	_turn = 0.0
	_side = signf((_standing - _anchor).dot(Basis(Vector3.UP, _heading).x))
	if not arc.is_zero_approx():
		_side = signf(arc.dot(Basis(Vector3.UP, _heading).x))
	# A bike still pointing into the rack turns out away from the rider.
	if not bike.stationary and bike.racked and _anchor.distance_to(bike.source.global_position) < 0.04:
		var lateral := (_standing - _anchor).dot(Basis(Vector3.UP, _heading).x)
		_turn = PI if lateral < 0.0 else -PI


func _animate(delta: float, travel: float, drive: bool) -> void:
	if not active:
		return
	var size := _gait.pose.size
	var walking := 0.0
	if mounted():
		if _player.is_on_floor():
			_anchor = _player.global_position
			_heading = _facing.rotation.y
		_distance += travel / size
		if bike.stationary or (drive and dab == 0.0):
			var advance := speed * delta if bike.stationary else travel
			if bike.stationary:
				_distance += advance / size
			crank = fposmod(crank + TAU * advance / (RidePace.development(speed, bike.stationary) * size), TAU)
	else:
		var goal := 1.0 if _phase == Phase.BOARDING else 0.0
		mount = move_toward(mount, goal, delta / MOUNT_TIME)
		var align := smoothstep(0.0, 0.95, mount)
		var next := BoardingPath.step_around(_standing, _anchor, _arc, align)
		walking = minf(2.0, next.distance_to(_player.global_position) / delta)
		_player.global_position = next
		_facing.position.y = 0.0
		_facing.rotation.y = lerp_angle(_yaw, _heading, smoothstep(.0, .64, mount))
		# Leave the bicycle on its stand while the rider steps up or away.
		var yaw := _heading + _turn * (1.0 - smoothstep(0.0, 0.6, mount))
		bike.global_transform = Transform3D(Basis(Vector3.UP, yaw), _anchor)
		if mount == 1.0:
			bike.transform = Transform3D.IDENTITY
			_phase = Phase.RIDING
	var weight := smoothstep(0.12, 1.0, mount)
	# Finish adjusting the bars and crank while the rider is alongside.
	# On dismount keep them in place until the rider steps clear.
	var fit := smoothstep(.0, .48, mount)
	bike.scale = Vector3.ONE * lerpf(1.0, size, fit)
	bike.ride(_distance, crank, fit)
	var wind := .0 if bike.stationary else clampf(speed / RidePace.SPRINT, 0.0, 1.0)
	_wind = lerpf(_wind, wind, 1.0 - exp(-9.0 * delta))
	if mounted():
		_seated = minf(.38, _seated + delta)
	var seat := sin(PI * smoothstep(.0, .38, _seated))
	var foot := dab * smoothstep(.49, 1.0, mount)
	var ride := RiderPose.ride.bind(crank, weight, _wind, _effort, _bank, _side,
			minf(0.0, bike.position.z), _rise, foot, seat)
	var near := smoothstep(0, .17, mount) * (1.0 - smoothstep(.23, .53, mount))
	var support := Pose.Support.TRAINER if bike.stationary else Pose.Support.BIKE
	_gait.transfer(delta, walking, ride, weight, support, Vector2.ONE * near)
	if mount == 0.0:
		reset()


func hint(use_key := "E") -> String:
	if _blocked:
		return I18n.t("campus.hint.parking")
	if _phase in [Phase.BRAKING, Phase.EXITING]:
		return I18n.t("campus.hint.dismount")
	if bike.stationary:
		return I18n.t("campus.hint.pedal", [use_key])
	return I18n.t("campus.hint.steer", [use_key])
