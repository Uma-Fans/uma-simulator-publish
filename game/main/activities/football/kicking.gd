extends "res://game/main/activities/player_activity.gd"

const Football := preload("res://game/main/activities/football/football.gd")
const KickPose := preload("res://game/main/activities/football/kick_pose.gd")
const PLANT_TIME := .217
const TURN_RATE := 10.0

# The practice shot uses the camera heading for one specific ball only.
var practice_ball: Football
var practice_aim := Vector3.ZERO
var ball: Football
var pose_sampler := KickPose.new()
var _kick_time := 0.0
var _lead := 0.0
var _start: Vector3
var _plant: Vector3
var _yaw: float
var _aim: float


func _init(player: CharacterBody3D, facing: Node3D, gait: Gait) -> void:
	super(Mode.KICK, player, facing, gait)


func reset() -> void:
	_kick_time = 0.0


func release() -> void:
	# The shot plays through contact even if E is pressed again.
	pass


func hint(_use_key := "E") -> String:
	return I18n.t("campus.hint.shot")


func start(spot: Dictionary) -> void:
	_start = _player.global_position
	_yaw = _facing.rotation.y
	ball = spot.node
	# The target was checked for this exact shot direction, including
	# camera aim in practice. Keep it fixed through the approach.
	var direction: Vector3 = spot.forward
	_aim = atan2(direction.x, direction.z)
	_plant = ball.global_position - Basis(Vector3.UP, _aim) * KickPose.ball_position(_gait.pose)
	_plant.y = _start.y
	var hit := KinematicCollision3D.new()
	if _player.test_move(_player.global_transform, _plant - _start, hit):
		_plant = _start + hit.get_travel()
	_player.velocity = Vector3.ZERO
	# smoothstep's peak derivative is 1.5. Extend only the approach to
	# oblique shots, preserving the timing of the strike and recovery.
	_lead = maxf(0.0, 1.5 * absf(angle_difference(_yaw, _aim)) / TURN_RATE - PLANT_TIME)
	_kick_time = -_lead


func tick(delta: float, _stick: Vector2, _direction: Vector3) -> bool:
	var before := _kick_time
	_kick_time += delta
	var plant := smoothstep(-_lead, PLANT_TIME, _kick_time)
	_player.global_position = _start.lerp(_plant, plant)
	_facing.rotation.y = lerp_angle(_yaw, _aim, plant)
	if before < KickPose.CONTACT and _kick_time >= KickPose.CONTACT:
		# Split a tick that straddles contact. The instep can already
		# have passed the ball at the next ordinary physics sample.
		_gait.update(KickPose.CONTACT - before, 0.0, pose_sampler.sample.bind(KickPose.CONTACT), 1.0)
		_strike()
		delta = _kick_time - KickPose.CONTACT
	if delta > .000001:
		_gait.update(delta, 0.0, pose_sampler.sample.bind(_kick_time), KickPose.blend(_kick_time))
	return _kick_time < KickPose.DURATION


func _strike() -> void:
	# A displaced ball (e.g. on a slope) must not be kicked at a distance.
	if not is_instance_valid(ball) or not is_instance_valid(ball.skin) or not ball.skin.is_visible_in_tree():
		return
	var pose := _gait.pose
	var rig := pose.rig
	var id := rig.find_bone("Ankle_R")
	var ankle := rig.global_transform * rig.get_bone_global_pose(id)
	var rest := rig.global_transform * rig.get_bone_global_rest(id)
	var boot := ankle * (rest.basis.inverse() * (_facing.global_basis * KickPose.INSTEP * pose.size))
	if boot.distance_to(ball.global_position) <= Football.RADIUS + 0.025:
		ball.kick(_facing.global_basis.z + Vector3.UP * 0.23, 12.0)
