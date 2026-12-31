extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const SeatPath := preload("res://game/main/activities/furniture/seat_path.gd")

# One reversible clock moves the character and the real chair. At no point
# does the standing body translate directly through the seat to its centre.
const LOWER := .72
const SLIDE := .41
const PULL := .81
var duration := 0.0
var bend := 0.0
var walked := 0.0
var seated := 0.0
var compression := 0.0
var _contact := 0.0
var route: Dictionary
var _stop := 0.0
var _chair: MeshInstance3D
var _collider: StaticBody3D
var _frame: Transform3D
var _back: Vector2
var _rail: Vector3
var _walk_time: float
var _slide_time: float
var _pickup: float
var _feet_y: float
var aisle: float
var _handle := 0.0


func begin(place: Dictionary) -> void:
	route = place.route
	_chair = place.host
	_frame = _chair.global_transform
	_collider = null
	if not route.pull.is_zero_approx():
		var i := _chair.get_index() + 1
		if i < _chair.get_parent().get_child_count():
			var node := _chair.get_parent().get_child(i)
			if node is StaticBody3D and node.global_transform.is_equal_approx(_frame):
				_collider = node
	aisle = 1.0 if route.side >= 0 else -1.0
	var axes := Transform3D(Basis.looking_at(-route.forward), route.seat)
	var box: AABB = (axes.affine_inverse() * _frame) * _chair.get_aabb()
	_back = Vector2(box.end.y, -box.position.z)
	_rail = axes * Vector3(aisle * minf(.172, box.size.x * .38), box.end.y - .053, box.position.z + .043)
	_walk_time = maxf(.55, route.length / 1.65 + .15)
	if not route.pause and not route.pull.is_zero_approx():
		_walk_time = maxf(_walk_time, 1.42)
	_stop = _walk_time * route.pull_at.x
	if route.pause:
		# On a wider approach the extra travel belongs to the turn around
		# the seat. Reach the rail at the same pace as the narrow route.
		_stop = maxf(.0, _stop - .46 * route.get("room", 0.0))
		_walk_time += PULL
	_slide_time = SLIDE if not route.pull.is_zero_approx() else 0.0
	_pickup = 1.42 if place.kind == "eat" else 0.0
	duration = _walk_time + LOWER + _slide_time + _pickup
	_feet_y = route.path[-1].y
	walked = 0.0
	bend = 0.0
	seated = 0.0
	compression = 0.0


func _move_chair(offset: Vector3) -> void:
	if route.pull.is_zero_approx() or not is_instance_valid(_chair):
		return
	_chair.global_transform = _frame.translated(offset)
	if is_instance_valid(_collider):
		_collider.global_transform = _chair.global_transform


func restore() -> void:
	if route:
		_move_chair(Vector3.ZERO)
	route = {}
	_chair = null
	_collider = null


func move(player: CharacterBody3D, facing: Node3D, yaw: float, weight: float) -> void:
	var time := duration * weight
	var walking := clampf(time / _walk_time, 0.0, 1.0)
	var fraction: Vector2 = route.pull_at
	_handle = 0.0
	if route.pause:
		var stop := (time - _stop) / PULL
		var reach := smoothstep(-.075, .26, stop)
		_handle = reach * (1.0 - smoothstep(.74, 1.085, stop))
		if stop < 0.0:
			walked = fraction.x * smoothstep(0.0, _stop, time)
		elif stop <= 1.0:
			walked = lerpf(fraction.x, fraction.y, clampf((stop - .26) / .48, 0, 1))
		else:
			var go := smoothstep(_stop + PULL, _walk_time, time)
			walked = lerpf(fraction.y, 1.0, go)
	else:
		# Ease the step alongside a moving rail. Recover speed only
		# after the wrist is clear, using the same curve on exit.
		if not route.pull.is_zero_approx():
			walking *= lerpf(.70, 1., smoothstep(.46, 1., walking))
		walked = lerpf(walking, smoothstep(0.0, 1.0, walking), .34)
		if not route.pull.is_zero_approx():
			# On a moving pull the backrest rapidly passes behind the hip.
			# Let go before the elbow would have to reverse its bend. On
			# the way out this gives the hand time to catch the rail again.
			var reach := smoothstep(fraction.x - .12, fraction.x + .06, walked)
			var pull := inverse_lerp(fraction.x, fraction.y, walked)
			_handle = reach * (1.0 - smoothstep(.15, .61, pull)) * smoothstep(0, .44, time)
	_contact = time - _walk_time - LOWER
	var lower := clampf((time - _walk_time) / LOWER, 0.0, 1.0)
	bend = smoothstep(0.0, 1.0, lower)
	var settled := duration - _pickup
	seated = smoothstep(duration - .24 - _pickup, duration, time)
	var slide := smoothstep(settled - _slide_time, settled, time) if _slide_time > 0 else 0.0
	var pull := smoothstep(fraction.x, fraction.y, walked)
	var offset: Vector3 = route.pull * pull
	offset = offset.lerp(route.get("rest_pull", Vector3.ZERO), slide)
	_move_chair(offset)
	var stage := SeatPath.at(route, walked)
	var seat: Vector3 = route.seat + offset
	if route.scoot:
		var settle := smoothstep(.24, 1.0, lower)
		stage.x = lerpf(stage.x, seat.x, settle)
		stage.z = lerpf(stage.z, seat.z, settle)
		stage.y = lerpf(stage.y, seat.y, bend)
		player.global_position = stage
	else:
		player.global_position = stage.lerp(seat, bend)
	var goal := atan2(route.forward.x, route.forward.z)
	var aligned := clampf(fraction.x + .08, .28, .8) if not route.pull.is_zero_approx() else .84
	var turn := smoothstep(0.0, aligned, walked)
	if route.pause:
		turn = smoothstep(0.0, _stop + .15, time)
	facing.rotation.y = lerp_angle(yaw, goal, turn)


func grip_weight() -> float:
	return _handle if route and _rail.y - _frame.origin.y >= .68 else 0.0


func reach_chair(pose: Pose, facing: Node3D) -> void:
	var contact := facing.to_local(_rail + _chair.global_position - _frame.origin)
	var side := "R" if aisle > 0 else "L"
	var dip := clampf(1.1 * pose.size - contact.y - .15, 0, .185)
	var reach := smoothstep(.242, .329, -aisle * contact.x) * aisle
	pose.motion = Pose.Motion.SIT
	pose.lateral = -aisle
	pose.progress = _handle
	pose.shift = Vector3((aisle * .071 - .071 * reach) * pose.size, -dip - .041 * pose.size, 0)
	pose.turns.Hip = Quaternion.from_euler(Vector3(.03, -aisle * .09, .035 * aisle))
	pose.turns.Waist = Quaternion.from_euler(Vector3(.046, -aisle * .24, aisle * .061 + .205 * reach))
	pose.turns.Spine = Quaternion.from_euler(Vector3(.024, -aisle * .15, aisle * .04))
	pose.turns.Chest = Quaternion.from_euler(Vector3(0, -aisle * .11, aisle * .024))
	pose.turns.Neck = Quaternion.from_euler(Vector3(.13, -aisle * .18, -.12 * reach))
	pose.turns.Head = Quaternion.from_euler(Vector3(.09, -aisle * .22, 0))
	pose.sculpt(&"pull", _handle)
	for leg in ["L", "R"]:
		pose.leg(leg, pose.rest["Ankle_" + leg], Quaternion.IDENTITY)
	var free := "L" if aisle > 0 else "R"
	pose.turns["Arm_" + free] = Quaternion(Vector3.RIGHT, -.22) * Quaternion(Vector3.BACK, -(1.02 - .89 * pose.sleeve_room) * aisle)
	pose.turns["Elbow_" + free] = Quaternion(Vector3.UP, -.55 * aisle)
	pose.fingers(free, aisle, .36)
	# Keep the bend plane behind the backrest as the rail passes under
	# the shoulder. A downward pole becomes collinear at that instant.
	pose.grasp(side, -aisle, contact, .93, Vector3(1.24, -.31, -1.1))
	var arc := sin(PI * _handle)
	var arm := "Arm_" + side
	pose.turns[arm] = Quaternion(Vector3.BACK, -aisle * arc * (.75 + pose.sleeve_room)) * pose.turns[arm]


func pose_base(pose: Pose, spot: Dictionary, root_y: float, elapsed := 0.0) -> Vector3:
	var h: float = spot.point.y - spot.floor
	pose.support_height = h
	pose.seat_back = _back + Vector2(route.seat.y - root_y, 0)
	var size := pose.size
	var hip := Vector3(0, h + .131 * size, .016 * size)
	var transfer := sin(PI * bend)
	# Absorb the last few millimetres before the cushion rebounds.
	# Use the actual seat clock even on seats without a sliding phase.
	compression = sin(PI * smoothstep(-.125, .31, _contact + elapsed)) * bend
	hip.y -= .0065 * size * compression
	var rise := transfer * .022
	pose.motion = Pose.Motion.SIT
	pose.progress = bend
	pose.effort = bend
	pose.lateral = -aisle
	pose.turns.Hip = Quaternion.from_euler(Vector3(.074, .048 * aisle, -.04 * aisle) * transfer)
	hip.x -= .032 * size * aisle * transfer
	hip.z += .058 * size * transfer
	pose.shift = pose.rest.Hip.lerp(hip, bend) + Vector3.UP * rise - pose.rest.Hip
	var floor_offset := _feet_y - root_y
	var stance: float = (route.path[-1] - route.seat - route.pull).dot(route.forward)
	for side in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var ankle := pose.rest["Ankle_" + side]
		var foot_z := clampf(stance + ankle.z, .292, .373)
		var foot := Vector3(s * .103 * size, ankle.y + floor_offset, foot_z)
		# For taller chairs allow the heels to rise when the knees would
		# otherwise pass through the front edge of the cushion.
		var shin := pose.rest["Knee_" + side].distance_to(ankle)
		var lift := maxf(0.0, h + .055 * size - shin - foot.y)
		foot.y += lift
		var reach := smoothstep(0.0, .77, bend) if route.scoot else bend
		var goal := ankle.lerp(foot, reach)
		if route.scoot:
			goal.y += .11 * size * sin(PI * reach)
		# Rest one heel, then rock a few degrees over the planted toe.
		var t := fposmod(elapsed + (3.4 if s < 0 else 0.0), 8.9)
		var rock := (.089 if spot.kind == "sit" else .018) * seated * sin(PI * smoothstep(1.12, 2.58, t))
		var boot := Quaternion(Vector3.RIGHT, bend * minf(.52, lift * 6.1))
		var toe := .076 * transfer + .43 * bend * minf(.52, lift * 6.1)
		var base := pose.toe_anchor(side, ankle, boot, toe)
		boot *= Quaternion(Vector3.RIGHT, rock)
		toe += .66 * rock
		goal += pose.toe_anchor(side, ankle, boot, toe) - base
		pose.leg(side, goal, boot, s * .067)
		pose.turns["Toe_" + side] = Quaternion(Vector3.LEFT, toe)
	return pose.rest.Hip + pose.shift
