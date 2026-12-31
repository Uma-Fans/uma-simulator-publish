extends RigidBody3D

signal struck

const RADIUS := 0.105

var skin: MeshInstance3D


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	mass = 0.43
	continuous_cd = true
	linear_damp_mode = DAMP_MODE_REPLACE
	linear_damp = 0.16
	angular_damp_mode = DAMP_MODE_REPLACE
	angular_damp = 0.65
	max_contacts_reported = 1
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.bounce = 0.62
	physics_material_override.friction = 0.62
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	var hit := CollisionShape3D.new()
	hit.shape = sphere
	add_child(hit)


# The caller supplies the shot's elevation and speed in world metres per second.
func kick(direction: Vector3, speed: float) -> void:
	if direction.is_zero_approx() or speed <= 0.0:
		return
	sleeping = false
	linear_velocity = direction.normalized() * speed
	angular_velocity = Vector3.UP.cross(linear_velocity) * (0.40 / RADIUS)
	struck.emit()


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	# A perfect sphere would roll indefinitely. Resist both translation and spin
	# on the pitch, leaving airborne motion and rebounds to the physics engine.
	if state.get_contact_count() == 0 or state.get_contact_local_normal(0).y <= 0.7:
		return
	# Avoid waking a settled body by continually assigning near-zero velocities.
	var loss := 0.65 * state.step
	if state.linear_velocity.length_squared() > 0.0001:
		state.linear_velocity = state.linear_velocity.move_toward(Vector3.ZERO, loss)
	if state.angular_velocity.length_squared() > 0.0001:
		state.angular_velocity = state.angular_velocity.move_toward(Vector3.ZERO, loss / RADIUS)
