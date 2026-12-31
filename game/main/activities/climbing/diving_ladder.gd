## W/S follow the uninterrupted outer ladder. A at the junction steps
## around the left upright onto the middle board's side landing.
extends "res://game/main/activities/player_activity.gd"

const Motion := preload("res://game/main/activities/climbing/ladder_motion.gd")
const Tower := preload("res://game/main/activities/climbing/diving_tower.gd")
const Ground := preload("res://game/main/player/ground.gd")

enum Phase { FREE, APPROACH, CLIMB, ALIGN, CROSS, RELEASE }
enum Landing { DECK, MIDDLE, TOP }
const ACTIONS := ["ladder", "ladder_middle", "ladder_down"]
const MIDDLE := 11.0 # The low foot is on the last rung of the first flight.
const LAST := Tower.RUNG_COUNT - 1
const GAP := .318
const LAND := .57

var tower := Tower.new()
var _phase := Phase.FREE
var _motion := Motion.new()
var _start: Vector3
var _yaw := .0
var _from_platform := false
var _weight := .0
var _progress := .0
var _transfer := .0
var _approach := .0


func _init(player: CharacterBody3D, facing: Node3D, gait: Gait) -> void:
	super(Mode.LADDER, player, facing, gait)


func reset() -> void:
	_phase = Phase.FREE
	_weight = 0.
	_approach = 0.
	_progress = 0.
	_transfer = 0.


func hint(use_key := "E") -> String:
	if _phase == Phase.ALIGN or (_phase == Phase.CROSS and _progress == MIDDLE):
		return I18n.t("campus.hint.ladder_cross")
	if _phase == Phase.CLIMB and _at_junction():
		return I18n.t("campus.hint.ladder_middle")
	if _phase == Phase.CROSS:
		return I18n.t("campus.hint.mantle")
	return I18n.t("campus.hint.ladder", [use_key])


func nearby() -> Dictionary:
	if _phase != Phase.FREE or not _gait.pose.rig or not is_instance_valid(tower.host) \
			or not tower.host.is_visible_in_tree():
		return {}
	var at := tower.host.to_local(_player.global_position)
	if absf(at.y - Tower.MIDDLE) < .06:
		# The landing is beside the upright. Never pull a character through
		# the rungs from the board on the far side of the ladder.
		if absf(at.x - (Tower.X - GAP)) > .74 or not (Tower.Z - at.z > .36 and Tower.Z - at.z < 1.68):
			return {}
		var grip := Vector3(Tower.X, Tower.rung(14), Tower.Z - Tower.HALF)
		return _spot(Landing.MIDDLE, grip, _path(MIDDLE, 1.))
	var top := absf(at.y - Tower.TOP) < .06
	if not top and absf(at.y - Tower.DECK) > .06:
		return {}
	var offset := (at.x - Tower.X) * (1. if top else -1.)
	if offset < .05 or offset > 1.0 or absf(at.z - Tower.Z) > .56:
		return {}
	var point := Vector3(Tower.X, Tower.TOP + .64 if top else Tower.rung(3), Tower.Z)
	var forward := tower.host.global_basis.inverse() * _facing.global_basis.z
	# The upper landing is only a few steps deep. Offer the return trip
	# immediately while standing between the rails, even facing the pillar.
	var on_landing := top and offset < .80 and absf(at.z - Tower.Z) < Tower.HALF
	if not on_landing and forward.dot((point - at).slide(Vector3.UP).normalized()) < .25:
		return {}
	var entry := _path(LAST, 1.) if top else _path(0., 0.)
	return _spot(Landing.TOP if top else Landing.DECK, point, entry)


func _spot(slot: Landing, point: Vector3, entry: Vector3) -> Dictionary:
	if _player.test_move(_player.global_transform, entry - _player.global_position):
		return {}
	return {"kind": "ladder", "node": tower.host, "slot": slot, "point": tower.host.to_global(point)}


func _at_junction() -> bool:
	# A generous window allows choosing the exit while moving in either direction.
	return absf(_progress - MIDDLE) <= 2.5


func start(spot: Dictionary) -> void:
	reset()
	_from_platform = spot.slot != Landing.DECK
	_progress = [0., MIDDLE, LAST][spot.slot]
	_transfer = 1.0 if _from_platform else .0
	_start = _player.global_position
	_yaw = _facing.rotation.y
	_phase = Phase.APPROACH
	_player.velocity = Vector3.ZERO


func release() -> void:
	if _phase in [Phase.RELEASE, Phase.FREE]:
		return
	_phase = Phase.RELEASE
	_player.velocity = -tower.host.global_basis.x * .85 if _transfer < .5 else Vector3.ZERO


func tick(delta: float, stick: Vector2, _direction: Vector3) -> bool:
	match _phase:
		Phase.APPROACH:
			_approach = minf(1., _approach + delta / .42)
			var blend := smoothstep(0., 1., _approach)
			var forward := tower.host.global_basis.x
			_facing.rotation.y = lerp_angle(_yaw, atan2(forward.x, forward.z), blend)
			_weight = .0 if _from_platform else blend
			if not _move(_start.lerp(_path(_progress, _transfer), blend)):
				release()
			elif _approach >= 1.:
				_phase = Phase.CROSS if _from_platform else Phase.CLIMB
		Phase.CLIMB, Phase.ALIGN:
			if _phase == Phase.CLIMB and stick.x < -.5 and _at_junction():
				_phase = Phase.ALIGN
			var step := move_toward(_progress, MIDDLE, delta * 2.65) if _phase == Phase.ALIGN \
					else clampf(_progress - stick.y * delta * 2.65, .0, LAST)
			if _move(_path(step, .0)):
				_progress = step
				if (_phase == Phase.ALIGN and step == MIDDLE) or (step == LAST and stick.y < 0.):
					_phase = Phase.CROSS if _can_land() else Phase.CLIMB
					_from_platform = false
				elif step <= .0 and stick.y > 0.:
					_player.velocity = Vector3.ZERO
					_phase = Phase.RELEASE
			elif _phase == Phase.ALIGN:
				_phase = Phase.CLIMB
		Phase.CROSS:
			var duration := 1.38 if _progress == MIDDLE else 1.08
			var next := move_toward(_transfer, 0. if _from_platform else 1., delta / duration)
			if _move(_path(_progress, next)):
				_transfer = next
				_weight = 1. - smoothstep(.58 if _progress == MIDDLE else .48, .95, next)
				if next == .0:
					_phase = Phase.CLIMB
				elif next == 1.:
					_player.velocity = Vector3.DOWN * .55
					_player.move_and_slide()
					_player.velocity = Vector3.ZERO
					_phase = Phase.FREE
			else:
				# Reverse a blocked transfer without dropping through the deck.
				_from_platform = not _from_platform
		Phase.RELEASE:
			_weight = maxf(0., _weight - delta / .21)
			_player.velocity.y -= Ground.GRAVITY * delta
			_player.move_and_slide()
			if _weight == .0:
				_phase = Phase.FREE
	_motion.step = _progress
	_motion.transfer = _transfer if _progress == LAST else 0.
	_motion.sidestep = _transfer if _progress == MIDDLE else 0.
	var at := tower.host.to_local(_player.global_position)
	_motion.gap = GAP if _phase == Phase.APPROACH else Tower.X - at.x
	_motion.height = at.y
	_gait.update(delta, 0., _motion.sample, _weight)
	return _phase != Phase.FREE


func _move(target: Vector3) -> bool:
	var collision := _player.move_and_collide(target - _player.global_position)
	return not collision or _player.global_position.distance_to(target) < .004


func _can_land() -> bool:
	# Check the rise, crossing and floor before letting go. CROSS also
	# sweeps each tick in case a new obstacle arrives during the transfer.
	var sweep := _player.global_transform
	for t in [.22, .42, .86, 1.]:
		var target := _path(_progress, t)
		if _player.test_move(sweep, target - sweep.origin):
			return false
		sweep.origin = target
	return _player.test_move(sweep, Vector3.DOWN * .04)


func _path(progress: float, transfer: float) -> Vector3:
	if progress == MIDDLE and transfer > 0.:
		# Lift the capsule above the lip before moving sideways. Stay on
		# the outside of the upright for the entire transfer, in both directions.
		var side := Motion.side_travel(transfer)
		var h := lerpf(Motion.root_height(MIDDLE), Tower.MIDDLE + .042, smoothstep(.0, .22, transfer))
		h -= .04 * smoothstep(.38, .54, transfer)
		return tower.host.to_global(Vector3(Tower.X - GAP, h, Tower.Z - side))
	var x := Tower.X + lerpf(-GAP, LAND, smoothstep(.42, 1., transfer))
	var y := lerpf(Motion.root_height(progress), Tower.TOP + .055, smoothstep(.0, .44, transfer))
	y -= .053 * smoothstep(.86, 1., transfer)
	return tower.host.to_global(Vector3(x, y, Tower.Z))
