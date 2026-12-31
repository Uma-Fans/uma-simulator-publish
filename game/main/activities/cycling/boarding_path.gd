extends RefCounted

const ARC_STEPS := 8


static func step_around(standing: Vector3, seat: Vector3, arc: Vector3, t: float) -> Vector3:
	return standing.lerp(seat, t) + arc * sin(PI * t)


# At a rack the direct path may be clear while an outward step catches
# the next bike or a stand. Sweep the path used by the animation, trying a
# shorter side step in a tight spot. Reject an unreachable bike before E.
static func boarding_arc(player: CharacterBody3D, standing: Vector3, parked: Transform3D, own: StaticBody3D) -> Vector3:
	if not clear_path(player, parked.origin, own, standing):
		return Vector3.INF
	var offset := standing - parked.origin
	if absf(offset.dot(parked.basis.z)) <= 0.5:
		return Vector3.ZERO
	var lateral := offset.dot(parked.basis.x)
	var side := -1.0 if lateral < 0.0 else 1.0
	for radius: float in [0.42, 0.34, 0.29]:
		if absf(lateral) * 0.5 >= radius:
			return Vector3.ZERO
		var arc := parked.basis.x * side * (radius - 0.5 * absf(lateral))
		var prior := standing
		for i in range(1, ARC_STEPS + 1):
			var next := step_around(standing, parked.origin, arc, float(i) / ARC_STEPS)
			if not clear_path(player, next, own, prior):
				break
			if i == ARC_STEPS:
				return arc
			prior = next
	return Vector3.INF


static func clear_path(player: CharacterBody3D, target: Vector3, own: StaticBody3D = null, from := Vector3.INF) -> bool:
	var space := player.get_world_3d().direct_space_state
	var capsule: CollisionShape3D = player.get_node("Capsule")
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = capsule.shape
	# Allow for the slight bow between the swept segments of the step.
	fit.margin = 0.012
	fit.collision_mask = player.collision_mask
	fit.exclude = [own.get_rid()] if own else []
	fit.transform = capsule.global_transform
	fit.transform.origin += Vector3.UP * 0.025 + (target - player.global_position)
	if not space.intersect_shape(fit, 1).is_empty():
		return false
	fit.motion = (player.global_position if from == Vector3.INF else from) - target
	return space.cast_motion(fit)[0] >= 0.999
