## Dynamic visibility, reach and occupancy checks. Never mutate the indexed spot.
extends RefCounted

const SeatPath := preload("res://game/main/activities/furniture/seat_path.gd")


static func has_meal(spot: Dictionary) -> bool:
	return is_instance_valid(spot.tray) and spot.tray.is_visible_in_tree() \
			and spot.tray.global_transform.is_equal_approx(spot.tray_frame) \
			and spot.tray.mesh == spot.serving and not spot.tray.get_meta("eaten", false)


static func approach(player: CharacterBody3D, spot: Dictionary, preview := {}) -> Dictionary:
	var space := player.get_world_3d().direct_space_state
	var eye := player.global_position + Vector3.UP * 1.27
	var point: Vector3 = spot.marker
	# Test visibility to the exposed book, and above the backrest for a
	# seat. The selected approach must also pass its own body sweep.
	if spot.kind != "read":
		point.y = spot.floor + 1.21
	var end := point.move_toward(eye, .065)
	var ray := PhysicsRayQueryParameters3D.create(eye, end, player.collision_mask)
	if space.intersect_ray(ray):
		return {}
	var found := spot.duplicate()
	match spot.kind:
		"read":
			if not spot.book.available() or not _reach_book(player, found, not preview.is_empty()):
				return {}
		"rest":
			var offset: Vector3 = player.global_position - spot.point
			var lateral := Vector3.UP.cross(spot.forward)
			var width := offset.dot(lateral)
			if absf(offset.dot(spot.forward)) > .86 or absf(width) < .61:
				return {}
			# Walk along the free aisle before backing up to the mattress.
			var side := lateral * signf(width)
			var aisle: Vector3 = spot.point + side * minf(absf(width), .90)
			aisle.y = player.global_position.y
			if player.test_move(player.global_transform.translated(Vector3.UP * .03), aisle - player.global_position):
				return {}
			found.stance = aisle
		"eat", "sit":
			if spot.kind == "eat":
				if not has_meal(spot):
					found.kind = "sit"
				else:
					found.node = spot.tray
					found.marker = spot.tray.global_position + Vector3.UP * .065
			var route := SeatPath.plan(player, found, preview)
			if not route:
				return {}
			found.route = route
			found.forward = route.forward
	return found


static func _reach_book(player: CharacterBody3D, place: Dictionary, preview: bool) -> bool:
	var motion: Vector3 = (place.marker - player.global_position).slide(Vector3.UP)
	if not place.book.upright:
		var radius: float = minf(place.book.size.z * .35, .09)
		motion -= motion.normalized() * minf(radius, motion.length() * .28)
	var facing := motion.normalized()
	if motion.length() < .125:
		return false
	# A prompt needs only the minimum step to reach the cover. The actual
	# pickup rechecks the entire sweep and selects the final reading stance.
	if preview:
		if motion.length() <= .648:
			return true
		return not player.test_move(player.global_transform.translated(Vector3.UP * .015),
				facing * (motion.length() - .648))
	var step := facing * maxf(0.0, motion.length() - .414)
	var hit := KinematicCollision3D.new()
	var start := player.global_transform.translated(Vector3.UP * .015)
	if player.test_move(start, step, hit):
		step = hit.get_travel()
	place.stance = player.global_position + step
	place.forward = facing
	return (motion - step).length() <= .648
