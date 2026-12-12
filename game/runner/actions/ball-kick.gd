extends "res://game/runner/actions/timed-action.gd"

const TimedAction := preload("res://game/runner/actions/timed-action.gd")
const REACH := 0.78
const BALL_RADIUS := 0.11
const IMPULSE := 3.0
const STRIKE_WINDOW := 0.14

var _ball: RigidBody3D
var _contact := Vector3.ZERO


static func try_start(body: CharacterBody3D, facing: Node3D, motion: RunnerPose, ball: RigidBody3D) -> TimedAction:
	if not is_instance_valid(ball) or not ball.is_inside_tree() or ball.is_queued_for_deletion():
		return null
	var offset := ball.global_position - body.global_position
	var flat := offset.slide(Vector3.UP)
	if offset.y < -0.02 or offset.y > 0.26 or flat.length() > REACH or flat.length() < 0.30:
		return null
	if body.velocity.length_squared() > 1.0 or facing.global_basis.z.dot(flat.normalized()) < 0.65:
		return null
	var query := PhysicsRayQueryParameters3D.create(body.global_position + Vector3.UP * 0.16,
		ball.global_position, body.collision_mask, [body.get_rid(), ball.get_rid()])
	if not body.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return null
	var kick := new(motion._clips.period(&"kick", 0.70), motion._clips.contact_phase(&"kick", 0.72), STRIKE_WINDOW)
	kick._ball = ball
	return kick


func advance(delta: float) -> bool:
	return is_instance_valid(_ball) and _ball.is_inside_tree() and not _ball.is_queued_for_deletion() and super(delta)


func pose(body: CharacterBody3D, facing: Node3D, motion: RunnerPose, delta: float) -> void:
	var ball := _ball.global_position
	var direction := (ball - body.global_position).slide(Vector3.UP).normalized()
	if not contacted:
		_contact = ball - direction * BALL_RADIUS
		if phase <= contact_phase:
			var yaw := atan2(direction.x, direction.z)
			facing.rotation.y = lerp_angle(facing.rotation.y, yaw, 1.0 - exp(-16.0 * delta))
	motion.kick(phase, _contact, contact_phase, delta)
	if try_contact(motion.kick_toe_position().distance_to(ball) <= BALL_RADIUS + 0.075):
		_ball.apply_central_impulse(direction * IMPULSE + Vector3.UP * 0.22)
