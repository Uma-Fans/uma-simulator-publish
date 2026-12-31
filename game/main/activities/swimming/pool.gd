extends "res://game/main/activities/player_activity.gd"

const SwimPose := preload("res://game/main/activities/swimming/swim_pose.gd")
const Pose := preload("res://game/main/animation/pose.gd")
# tools/tracen/sports/pool.py, pool_hall. The generated basin is a single mesh,
# including water, raised coping, four ladder rails and six starting blocks.
const HALF := Vector3(7.496, 0, 12.49)
const VENUE: Dictionary = preload("res://game/main/career/workouts/venue_data.gd").CURRENT.pool
const WATER: float = VENUE.marks[0].y
const DECK: float = VENUE.edge.y
const Entry := preload("res://game/main/activities/swimming/water_entry.gd")
const Spray := preload("res://game/main/activities/swimming/entry_spray.gd")
const COPING := 1.733
const EXIT_TIME := .80
const LADDER_Z := 11.16
const TRAIN_REACH := 1.76
# Leave room for the full outward sweep, not just the player's capsule.
# The handrail is .382 m from the ladder centre and a board is .335 m wide per side.
const SIDE_LIMIT := LADDER_Z - 1.20

enum Stage { ENTRY, TREAD, GLIDE, CRAWL, ALIGN, BRACE, LIFT }

var basin: MeshInstance3D
var active := false
# A timed swim can request extra strokes. Free swimming keeps its original speed.
var fast_stroke := false
var entry := Entry.new()
var _from: Vector3
var _to: Vector3
var _weight := 0.0
var stage := Stage.ENTRY
var _exit: bool:
	get: return stage in [Stage.ALIGN, Stage.BRACE, Stage.LIFT]
var _outward := Vector3.ZERO
var _exit_yaw := .0
var _trim := .0
var _speed := 0.0
var _time := 0.0
var _distance := 0.0
var _approach := 0.0
var _turn_room := Vector3.ZERO
var _spray: Spray


func _init(player: CharacterBody3D, facing: Node3D, gait: Gait) -> void:
	super(Mode.SWIM, player, facing, gait)


func bind(campus: Node3D) -> void:
	for child in campus.get_children():
		if child is MeshInstance3D and str(child.get_meta("source_name", "")).begins_with("Pool • mosaic basin"):
			basin = child
			return


func reset() -> void:
	if is_instance_valid(_spray):
		_spray.reset()
	active = false
	fast_stroke = false
	_weight = 0.0
	_time = 0.0
	_distance = 0.0
	_approach = 0.0
	_turn_room = Vector3.ZERO
	_speed = 0.0
	stage = Stage.ENTRY
	_trim = .0


func swimming() -> bool:
	return active and _weight == 1.0 and not _exit


func inside(point: Vector3, margin := 0.0) -> bool:
	if not is_instance_valid(basin) or not basin.is_visible_in_tree():
		return false
	var p := basin.to_local(point)
	return p.y > 0.1 and p.y <= DECK + 0.13 and absf(p.x) < HALF.x + margin and absf(p.z) < HALF.z + margin


# The outside posts of the ladders have no solid collision mesh. Make
# room for sleeves and trailing cloth before the turn, including when
# stopped facing away. Return an offset in the same axes as Pose.shift.
func rail_room() -> Vector3:
	if not is_instance_valid(basin):
		return Vector3.ZERO
	var p := basin.to_local(_player.global_position)
	# The overhanging top of a starting block sits above the capsule's
	# first contact. Leave a little space for a full hem during recovery.
	if p.z > 13.0 and p.z < 13.8 and absf(p.y - DECK) < .32:
		var lane := clampf((floorf(p.x / Entry.LANE) + .5) * Entry.LANE, -6.25, 6.25)
		var apron := smoothstep(13.0, 13.2, p.z) * (1.0 - smoothstep(13.23, 13.8, p.z))
		apron *= (1.0 - smoothstep(.34, .65, absf(p.x - lane))) * (1.0 - smoothstep(.15, .32, absf(p.y - DECK)))
		return _facing.global_basis.inverse() * basin.global_basis.z.normalized() * (.055 * apron)
	var x := absf(p.x)
	var gap := absf(absf(p.z) - LADDER_Z)
	if x < 7.64 or x > 9 or gap > 1.0 or absf(p.y - DECK) > .32:
		return Vector3.ZERO
	var side := basin.global_basis.x.normalized() * signf(p.x)
	# A heading-dependent offset would slide the support foot when the
	# player pivots in place. Keep this displacement fixed in deck space.
	var room := _gait.pose.rail_space
	room *= smoothstep(7.64, 8.12, x) * (1.0 - smoothstep(8.09, 9.0, x))
	room *= (1.0 - smoothstep(.45, 1.0, gap)) * (1.0 - smoothstep(.11, .32, absf(p.y - DECK)))
	return _facing.global_basis.inverse() * side * room


func nearby() -> Dictionary:
	if not available():
		return {}
	var p := basin.to_local(_player.global_position)
	var rim := p.clamp(-HALF, HALF)
	if HALF.x - absf(p.x) < HALF.z - absf(p.z):
		rim.x = signf(p.x) * HALF.x
	else:
		rim.z = signf(p.z) * HALF.z
	rim.y = 1.732
	return {"kind": "swim", "node": basin, "point": basin.to_global(rim)}


func available() -> bool:
	if not is_instance_valid(basin) or not basin.is_visible_in_tree():
		return false
	var p := basin.to_local(_player.global_position)
	if p.y < DECK - 0.08 or p.y > DECK + 0.69 or edge_distance(p) >= 0.84:
		return false
	if (p - p.clamp(-HALF, HALF)).slide(Vector3.UP).length() > 0.84:
		return false
	# The packed collision mesh omits the thin ladder tubes. Need room
	# for the arms to swing out and the train to follow the first step.
	# Near the arch, face inwards. Further up the deck there is
	# enough room to turn in place before walking around the post.
	if absf(p.x) > HALF.x - .1 and absf(absf(p.z) - LADDER_Z) < .89:
		var gap := absf(absf(absf(p.z) - LADDER_Z) - .343)
		var inward := -signf(p.x) * (basin.global_basis.inverse() * _facing.global_basis.z).x
		if gap < .30 or absf(p.x) < 7.95 or (absf(p.x) < 8.12 and inward < .83):
			return false
	# A board extends .335 m on either side of its centre. Allow a
	# further .55 m for the arm sweep and the widest flared costumes.
	# The same condition leaves the top of the board usable.
	if p.z > 12.3 and p.y < COPING + .42:
		var centre := absf(fposmod(p.x, Entry.LANE) - .5 * Entry.LANE)
		if centre < .885:
			return false
	# Clear the low coping but reject a path through a starting block.
	var raised := _player.global_transform.translated(Vector3.UP * 0.14)
	return not _player.test_move(raised, basin.global_basis * (_entry(p) - p).slide(Vector3.UP))


static func edge_distance(p: Vector3) -> float:
	return minf(HALF.x - absf(p.x), HALF.z - absf(p.z))


func _limit(p: Vector3) -> Vector3:
	# Hair trails the turn before the shoulders come round. The five
	# submerged rungs project another .284 m into each outside lane.
	var bounds := HALF - Vector3(.813, 0, .74)
	var gap := absf(absf(p.z) - LADDER_Z)
	bounds.x = lerpf(HALF.x - 1.22, bounds.x, smoothstep(.42, 1.24, gap))
	p.x = clampf(p.x, -bounds.x, bounds.x)
	p.z = clampf(p.z, -bounds.z, bounds.z)
	p.y = WATER - 1.23 * _gait.pose.size
	return p


func _entry(p: Vector3) -> Vector3:
	var target := _limit(p)
	# Five ropes run the full length on 2.5 m spacing. Enter alongside
	# one when approaching directly over its end.
	var rope := snappedf(target.x, 2.5)
	if absf(target.x - rope) < 0.73:
		target.x = rope + (0.73 if target.x >= rope else -0.73)
	return target


func enter(dive := false) -> void:
	reset()
	var jumping := _gait.pose.motion in [Pose.Motion.JUMP, Pose.Motion.LEAP] or _gait.speed > 5.8
	if dive or jumping or _gait.speed > .1:
		_gait.capture_departure()
	active = true
	_from = basin.to_local(_player.global_position)
	_to = _entry(_from)
	var approach := basin.global_basis.inverse() * _facing.global_basis.z
	var style := Entry.Style.DIVE if dive else (Entry.Style.SPLASH if jumping else Entry.Style.STEP)
	if style == Entry.Style.SPLASH:
		# Carry a short run-in into the water. Limit it before the far wall
		# and recover in a lane even for an oblique jump over a rope.
		var coast := clampf(_gait.speed * .105, .85, 2.08)
		_to = _entry(_from + approach * coast)
	entry.plan(_from, _to, approach, style, HALF, WATER, COPING, basin.global_basis.inverse() * _player.velocity)
	if entry.approach_time > 0:
		entry.start.y = DECK
		_turn_room = _facing.global_basis * rail_room()
	_to = entry.finish
	_player.velocity = Vector3.ZERO


func release() -> void:
	var plan := plan_exit()
	if plan.is_empty():
		return
	_from = plan.deck
	_to = _limit(basin.to_local(_player.global_position))
	_outward = plan.normal
	_exit_yaw = _facing.rotation.y
	stage = Stage.ALIGN
	if is_instance_valid(_spray):
		_spray.reset()


# Use the same landing test for the prompt and for E. At a corner the
# farther edge can have a free landing even if a rail blocks the near one.
func plan_exit() -> Dictionary:
	if not swimming():
		return {}
	var p := basin.to_local(_player.global_position)
	var nearest := HALF.x - absf(p.x) < HALF.z - absf(p.z)
	for side: bool in [nearest, not nearest]:
		var gap := HALF.x - absf(p.x) if side else HALF.z - absf(p.z)
		if gap > 1.45:
			continue
		var normal := Vector3.RIGHT * signf(p.x) if side else Vector3.BACK * signf(p.z)
		var deck := _landing(p, side)
		if deck.is_finite():
			return {"deck":deck, "normal":normal}
	return {}


func _landing(p: Vector3, side: bool) -> Vector3:
	# At a ladder only the inward gap clears both the posts and the
	# corner. At the six blocks aim for one of the five gaps between them.
	var boards := not side and p.z > 0
	if side:
		p.z = clampf(p.z, -SIDE_LIMIT, SIDE_LIMIT)
	elif boards:
		p.x = clampf(snappedf(p.x, Entry.LANE), -2 * Entry.LANE, 2 * Entry.LANE)
	for offset: float in [0.0, 0.72, -0.72, 1.26, -1.26]:
		if boards and offset != 0.0:
			break
		var deck := Vector3(p.x, DECK + 0.015, p.z)
		if side:
			deck.x = signf(p.x) * (HALF.x + 0.91)
			deck.z += offset
			if absf(deck.z) > SIDE_LIMIT:
				continue
		else:
			deck.z = signf(p.z) * (HALF.z + 0.91)
			deck.x += offset
		var landing := _player.global_transform
		landing.origin = basin.to_global(deck)
		if _player.test_move(landing, Vector3.UP * 0.12, null, 0.001, true):
			continue
		if not _player.test_move(landing, Vector3.DOWN * 0.1):
			continue
		if absf(deck.z if side else deck.x) > (HALF.z if side else HALF.x) - .42:
			continue
		return deck
	return Vector3.INF


func _remaining_room() -> Vector3:
	return _turn_room * pow(1.0 - clampf(_approach / Entry.BACKSTEP, 0, 1), 1.25)


func _sidestep(delta: float, p: Vector3) -> void:
	var previous_room := _remaining_room()
	_approach = minf(_approach + delta, entry.approach_time)
	var to := entry.sidestep(_approach, DECK)
	var turn := basin.global_basis * entry.approach_facing(_approach)
	_player.global_position = basin.to_global(to)
	_facing.rotation.y = rotate_toward(_facing.rotation.y, atan2(turn.x, turn.z), delta * 7.8)
	var gather := 1.0 - smoothstep(.08, .37, _approach)
	# Fade the lateral clearance in world space, so it doesn't swing
	# back across the posts as the shoulders turn. Walk the distance
	# the feet actually travel rather than the longer capsule path.
	var room := _remaining_room()
	var travel := to - p + basin.global_basis.inverse() * (room - previous_room)
	var speed := travel.slide(Vector3.UP).length() / delta
	_gait.transfer(delta, speed, Callable(), 0, Pose.Support.NARROW_AISLE,
			Vector2(.35, .19) * gather, _facing.global_basis.inverse() * room)
	if _approach == entry.approach_time:
		_gait.capture_departure()


# Turn and gather during the unloaded reach. The palms can take weight
# only once the chest is square with the edge. At racing speed allow
# extra time to recover from the prone position before starting to lift.
func _climb_out(p: Vector3, delta: float) -> Vector3:
	_trim = move_toward(_trim, 0.0, delta * 2.25)
	if _trim > .46:
		return p
	_weight = move_toward(_weight, 0.0, delta / EXIT_TIME)
	var out := 1.0 - _weight
	var normal := basin.global_basis * _outward
	var aligned := smoothstep(.0, .282, out)
	_facing.rotation.y = lerp_angle(_exit_yaw, atan2(normal.x, normal.z), aligned)
	if aligned == 1.0:
		stage = Stage.BRACE if out < .425 else Stage.LIFT
	var brace := _from.clamp(-HALF, HALF) - _outward * .45 * _gait.pose.size
	# Slip sideways first. A straight diagonal cuts through the inner
	# rail with the trailing hand even when the landing itself is clear.
	var reach := (brace - _to).dot(_outward)
	p = _to.lerp(brace, aligned)
	p += _outward * reach * (smoothstep(.126, .282, out) - aligned)
	# With a six-link front panel, keep the hips back as the arms
	# unload. The leading knee draws the train forward on the next beat.
	if _gait.pose.rest.has(&"Sp_Hi_MSkirt0_FL_05"):
		p -= _outward * .112 * smoothstep(.425, .55, out) * (1.0 - smoothstep(.55, .69, out))
	p = p.lerp(_from, smoothstep(.606, 1.0, out))
	p.y = lerpf(_to.y, _from.y, smoothstep(.16, .86, out)) + .158 * sin(PI * out)
	# Keep long feet above the tile floor through the first kick,
	# then carry both heels over the raised lip after releasing the hands.
	p.y += maxf(0.0, _gait.pose.size - 1.0) * .25 * smoothstep(.04, .15, out) * (1.0 - smoothstep(.20, .282, out))
	p.y += .187 * smoothstep(.43, .68, out) * (1.0 - smoothstep(.68, .946, out))
	return p


func tick(delta: float, _stick: Vector2, direction: Vector3) -> bool:
	var p := basin.to_local(_player.global_position)
	if _approach < entry.approach_time:
		_sidestep(delta, p)
		return true
	if _exit or _weight < 1.0:
		if _exit:
			p = _climb_out(p, delta)
			direction = Vector3.ZERO
		else:
			_weight = move_toward(_weight, 1.0, delta / entry.duration)
			var t := _weight * entry.duration
			p = entry.position(t)
			if entry.style != Entry.Style.STEP:
				var glide := .0 if direction.is_zero_approx() else .52
				_trim = move_toward(_trim, glide, delta * 1.4 * smoothstep(.61, .82, _weight))
			if entry.style != Entry.Style.STEP or direction.is_zero_approx():
				direction = basin.global_basis * entry.direction(t)
			if _weight == 1.0:
				stage = Stage.GLIDE if _trim > 0.0 else Stage.TREAD
		_speed = move_toward(_speed, 0.0, delta * 5.0)
		if _weight == 0.0:
			active = false
			_gait.gesture.settle(true)
	else:
		var target := 0.0 if direction.is_zero_approx() else (3.35 if fast_stroke else 2.1)
		var forward := _facing.global_basis.z
		# Feather the stroke on a reversal. Preserve the ordinary acceleration
		# and coasting distance on straight lengths, including timed drills.
		var alignment := forward.dot(direction)
		var brake := smoothstep(.0, .92, -alignment)
		var previous_speed := _speed
		_speed = move_toward(_speed, target * (1.0 - brake), delta * (3.7 + 6.5 * brake))
		var before := p
		p = _limit(p + basin.global_basis.inverse() * forward * _speed * delta)
		_speed = minf(_speed, (p - before).slide(Vector3.UP).length() / maxf(delta, .00001))
		if _speed < .001:
			_speed = 0.0
		# The dive has already pitched the body forward. Keep that glide
		# while accelerating into the first stroke, even at low speed.
		var trim_target := minf(_speed / 1.8, 1.0)
		if _speed > previous_speed:
			trim_target = maxf(trim_target, _trim)
		_trim = move_toward(_trim, trim_target, delta * (1.38 if _speed > 0.0 else 2.0))
		if _trim == 0.0:
			stage = Stage.TREAD
		elif _trim < 1.0:
			stage = Stage.GLIDE
		else:
			stage = Stage.CRAWL
	if not direction.is_zero_approx():
		var align := not _exit and entry.style == Entry.Style.DIVE and _time < .385
		_facing.rotation.y = rotate_toward(_facing.rotation.y, atan2(direction.x, direction.z), delta * (8.5 if align else 4.3))
	_time += delta
	_distance += delta * _speed
	_player.global_position = basin.to_global(p)
	var transition := .43 if _exit else minf(.55, .33 / entry.duration)
	var blend := smoothstep(0, transition, _weight)
	_gait.update(delta, 0.0, _sample, blend)
	if not _exit and _gait.pose.rig:
		if not is_instance_valid(_spray):
			_spray = Spray.new()
			basin.add_child(_spray)
			_spray.position.y = WATER
		if entry.style != Entry.Style.STEP:
			_spray.advance(delta, _gait.pose.rig, entry.heading, entry.style == Entry.Style.DIVE)
		if swimming():
			_spray.stroke(delta, _gait.pose.rig, stage == Stage.CRAWL)
	return active


func hint(use_key := "E") -> String:
	if _exit:
		return I18n.t("campus.hint.exit_pool")
	if _weight < 1.0:
		return I18n.t("campus.hint.dive") if entry.style == Entry.Style.DIVE else I18n.t("campus.hint.surface")
	if not plan_exit().is_empty():
		return I18n.t("campus.hint.swim", [use_key])
	return I18n.t("campus.hint.edge")


func _sample(p: Pose) -> void:
	var crawl := smoothstep(0.0, 1.0, _trim)
	var floating := smoothstep(.736, .99, _weight) if _exit or entry.style == Entry.Style.STEP else 1.0
	SwimPose.stroke(p, SwimPose.phase_at(_time, _distance), _time, crawl, floating)
	p.water_speed = _speed
	var at := basin.to_local(_player.global_position)
	p.immersion = smoothstep(.0, .46 * p.size, WATER - at.y)
	# During a back-to-wall turn leave room for the wet train. Fade
	# back to the capsule centre before the palms take weight.
	if _weight > .72 and edge_distance(at) < TRAIN_REACH:
		var end := basin.to_local(_facing.to_global(Vector3.FORWARD * TRAIN_REACH))
		var offset := (end.clamp(-HALF, HALF) - end).slide(Vector3.UP).limit_length(.24)
		p.shift += _facing.global_basis.inverse() * (basin.global_basis * offset) * smoothstep(.72, .96, _weight)
	if _weight >= 1.0:
		return
	if not _exit and entry.style != Entry.Style.STEP:
		entry.sample(p, _weight * entry.duration, basin.global_basis.inverse() * _facing.global_basis.z)
		return
	var edge := _from.clamp(-HALF, HALF)
	edge.y = DECK + .051
	var rim := _facing.to_local(basin.to_global(edge))
	if stage == Stage.ALIGN:
		# Prepare the hands in the eventual facing frame, independent of
		# initial yaw or sidestepping around a block. At brace the predicted
		# and world targets coincide, without a discontinuous pole flip.
		rim = Vector3(0, rim.y, .45 * p.size)
	SwimPose.cross_rim(p, _weight, _exit, rim)
