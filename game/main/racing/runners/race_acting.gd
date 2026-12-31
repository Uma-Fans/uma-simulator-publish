## Presentation only. Retain scalar cues from the packet, never the field or
## a mutable runner record. The tape cue follows the interpolated display.
extends RefCounted

const RunnerSnapshot := preload("res://game/main/apis/race/models/RunnerSnapshot.gd")
const StridePose := preload("res://game/main/animation/stride/stride_pose.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const Reaction := preload("res://game/main/animation/actions/reaction.gd")

const THUMB_TIPS := [&"Thumb_03_L", &"Thumb_03_R"]

var place := 0
var drive := 0.0
var dip := 0.0
var glance := 0.0
var cheer := 0.0
var shift := 0.0
var phase := 0.0
var _neighbour := 0.0
var _length := INF
var _threat := 0.0
var _overlap := .0
var _pressure := .0
var _duel := .0
var _push := .0
var _beside := -1
var _lead := .0
var _exchange_age := INF
var _gained := false
var _burst_age := INF
var _racing := .0
var _margin_known := false
var _narrow := .0
var _winner_side := .0
var _sprinting := false
var _drive_weight := 0.0
var _rival := 0.0
var _look_time := 0.0
var _look_side := 0.0
var _gate_time := 0.0
var _gate_weight := 0.0
var _after := -INF
var _gaze := 0.0
var _extension := 0.0
var _blocked := false
var _traffic := .0
var _hold := .0
var _attack := .0
var _bend := .0
var _speed := -1.
var _acceleration := .0
var _stride := .0


func _init(identity: int, neighbour: float) -> void:
	phase = fposmod((identity + 1) * .618034, 1.0)
	_neighbour = neighbour


func observe(runner: RunnerSnapshot, field: Array[RunnerSnapshot], length: float, outside: float) -> void:
	_length = length
	_rival = 0.0
	_overlap = .0
	if runner.finishTime != null:
		# The race service owns the order, including photo finishes.
		place = runner.rank
		# A provisional second has no margin. Wait for both official
		# clocks, then blend from a photo finish to ordinary relief.
		if place == 2 and not _margin_known:
			for winner in field:
				if winner.rank == 1 and winner.finishTime != null:
					var margin := float(runner.finishTime) - float(winner.finishTime)
					if margin >= 0:
						_margin_known = true
						_narrow = 1. - smoothstep(.04, .16, margin)
						_winner_side = -signf(winner.lane - runner.lane) * outside
					break
		return
	_blocked = runner.blocked
	_sprinting = runner.spurt
	var nearest := INF
	var beside := -1
	var lead := .0
	for other in field:
		if other.runnerId == runner.runnerId or other.finishTime != null:
			continue
		var gap := absf(other.metres - runner.metres)
		var across: float = other.lane - runner.lane
		if gap > 2.0 or absf(across) < .5 or absf(across) > 1.85:
			continue
		var distance := gap * gap + across * across
		if distance < nearest:
			nearest = distance
			beside = other.runnerId
			lead = runner.metres - other.metres
			_rival = -signf(across) * outside
			_overlap = (1. - smoothstep(.48, 2., gap)) * (1. - smoothstep(1.12, 1.85, absf(across)))

	# Track one continuous pass. Neither a change of neighbour, a
	# packet jump nor centimetre-level jitter should throw the shoulders.
	if beside != _beside or absf(lead - _lead) > 1.0:
		_beside = beside
		_lead = .0
	if absf(lead) >= .12:
		if _lead * lead < 0 and _exchange_age >= (.69 if _gained else .88):
			_gained = lead > 0.
			_exchange_age = .0
		_lead = lead


func burst() -> void:
	# One breath even when two skill notices arrive on the same tick.
	if _burst_age >= .64:
		_burst_age = .0


func advance(delta: float, metres: float, speed: float, waiting: bool, set_weight: float,
		finished: bool, elapsed: float, duration: float, turn := .0, launch := .0) -> void:
	if waiting:
		_gate_time += delta
	_gate_weight = set_weight
	shift = sin(_gate_time * 3.2 + TAU * phase) * set_weight
	var left := maxf(0, _length - metres)
	var effort := smoothstep(6, 14, speed)
	# Pose sampling can be staggered. Integrate signed speed changes in
	# seconds and never infer an acceleration from a reconnect placement.
	var response := 1. - exp(-9. * delta)
	var rate := (speed - _speed) / delta if _speed >= 0 and delta > 0 else .0
	_speed = speed
	_acceleration = lerpf(_acceleration, clampf(rate, -7., 9.), response)
	_traffic = move_toward(_traffic, 1. if _blocked and not finished else .0, delta * 4.)
	var race := effort * smoothstep(15., 32., left) if not finished else .0
	_racing = race
	_exchange_age += delta
	_burst_age += delta
	_hold = race * maxf(_traffic, smoothstep(.5, 4., -_acceleration))
	_attack = maxf(launch * smoothstep(4., 9., speed), race * smoothstep(.3, 3.2, _acceleration) * (1. - _traffic))
	_bend = lerpf(_bend, clampf(turn * 2.4, -1., 1.) * race, response)
	_stride = effort
	# Unlike the brief, committed turn, a close pass can last several
	# strides. Let pressure build and relax independently of the eyes.
	_pressure = lerpf(_pressure, _overlap, response)
	_duel = _pressure * race
	_threat = move_toward(_threat, 1.0 if _rival else 0.0, 3.4 * delta)
	_look_time -= delta
	if _rival and _look_time <= 0 and effort > .6 and left > 29:
		# Commit to one side through a packet change or an overtake.
		_look_time = 3.45 + phase * 1.68
		_look_side = _rival
	var time := 3.45 + phase * 1.68 - _look_time - phase * .14
	var seek := _look_side * effort * smoothstep(12, 26, left)
	_gaze = seek * _pulse(time, 0, .085, .34, .52)
	if _duel > 0. and time > .90 and time < 1.36 and _rival == _look_side:
		# A second, smaller check out of the corner of the eye.
		_gaze += seek * .34 * _duel * _pulse(time, .90, 1.02, 1.14, 1.36)
	glance = seek * _pulse(time, .055, .24, .32, .67)
	_drive_weight = move_toward(_drive_weight, 1.0 if _sprinting else 0.0, 5.0 * delta)
	var spurt := maxf(_drive_weight, 1.0 - smoothstep(35, 285, left))
	var return_time := elapsed if finished else 0.0
	_push = effort * (1. - smoothstep(21., 100., left)) * (1. - smoothstep(.08, 1.18, return_time))
	drive = effort * (.74 * spurt + .26 * _threat) * (1.0 - smoothstep(.08, .94, return_time))
	dip = effort * (1 - smoothstep(.0, 15, left)) * (1 - smoothstep(.0, .56, return_time))
	_extension = smoothstep(10.5, 22, speed)
	_after = elapsed - duration if finished else -INF
	cheer = _pulse(_after, -.48, .19, 1.24, 2.21) if finished else 0.0


func apply(p: Pose) -> void:
	if _gate_weight > 0:
		_countdown(p)
	if _stride or _attack:
		_run(p)
	if drive > 0 or dip > 0 or glance or _gaze or _hold or _attack or _push > 0:
		_chase(p)
	if _racing > 0 and (_exchange_age < .88 or _burst_age < .64):
		_exchange(p)
	if place > 0 and _after > -1.08 and _after < .18:
		_portrait(p)
	if cheer > 0:
		_finish(p)


static func _pulse(t: float, a: float, b: float, c: float, d: float) -> float:
	return smoothstep(a, b, t) * (1 - smoothstep(c, d, t))


func _countdown(p: Pose) -> void:
	var t := _gate_time - .94 * phase
	var look := _neighbour * _gate_weight
	var tilt := look * _pulse(t, .18, .43, .64, 1.06)
	var focus := look * _pulse(t, .092, .26, .57, .89)
	p.turns.Neck *= Quaternion.from_euler(Vector3(.022 * shift, .17 * tilt, 0))
	p.turns.Head *= Quaternion.from_euler(Vector3(0, .23 * tilt, -.044 * tilt))
	p.attend(.93 * focus, -.14 * _gate_weight, _gate_weight)
	var inhale := .5 + .5 * sin(p.clock * p.style.gate_rate + TAU * phase - .43)
	p.jaw = (.19 + (.22 + .023 * p.style.energy) * inhale + .11 * p.effort) * _gate_weight
	p.grit = (.32 + .29 * p.effort) * _gate_weight
	p.shut = _gate_weight * _pulse(t, .73, .799, .82, .954)
	for side in StridePose.SIDES:
		var delay := .13 + .055 * p.style.balance if side == "L" else .0
		var flick := sin(TAU * smoothstep(.09, .46, t - delay)) * _gate_weight
		p.perk_ear(side, .14 * flick - .086 * p.style.energy * _gate_weight, .23 * flick)


# Look into a bend with the eyes slightly ahead of the head. The pelvis
# and legs already bank in StridePose. Counter-roll only above the waist.
func _run(p: Pose) -> void:
	var effort := maxf(drive, _attack)
	var breath := sin(5.64 * p.clock + TAU * phase)
	var load := effort - .65 * _hold
	var lead := _bend * (1. - absf(glance)) * (1. - dip)
	# Hold the fitted tape silhouette. Let the upper body lead only
	# during racing, leaving foot travel and cadence untouched.
	var press := (.011 * p.style.energy - .006 * p.style.poise) * _stride * (1. - dip)
	p.turns.Spine *= Quaternion.from_euler(Vector3(press, 0, .016 * lead))
	p.turns.Neck *= Quaternion.from_euler(Vector3(.009 * breath * _stride - press, .068 * lead, .022 * lead))
	p.turns.Head *= Quaternion(Vector3.UP, .035 * lead)
	p.attend(.43 * lead, .06 * effort)
	# A bend turns the head .103 rad, a full side glance .29 rad.
	# Carry the same fraction of the fitted hair clearance.
	p.rival_turn = .35 * lead
	var shrug := (.016 + .012 * p.style.energy) * effort + (.052 + .005 * breath) * _stride
	# A small bracing pulse across the collarbones, clear of the sleeves.
	shrug += (.009 + .004 * breath) * _duel + .008 * _push * (1. - dip)
	p.turns.Shoulder_L *= Quaternion(Vector3.BACK, shrug)
	p.turns.Shoulder_R *= Quaternion(Vector3.BACK, -shrug)
	# The tips lag the pinned roots. Release pressure when boxed in.
	var pin := (.067 - .045 * p.style.energy) * _stride - .151 * effort + .056 * _hold
	pin -= .083 * _duel + .055 * _push
	var flick := .025 * _stride * sin(4.2 * p.clock + TAU * phase)
	flick -= .067 * _duel * _gaze
	p.turns.Ear_01_L *= Quaternion(Vector3.RIGHT, pin + flick)
	p.turns.Ear_01_R *= Quaternion(Vector3.RIGHT, pin - flick)
	p.turns.Tail_Ctrl *= Quaternion.from_euler(Vector3(.048 * load, .054 * lead, .0))
	p.jaw = maxf(p.jaw, _stride * (.27 + .10 * breath + .08 * _hold))


# A lead change can overlap a local burst. Keep the strongest effort,
# with a brief set of the jaw before answering a rival who moved ahead.
func _exchange(p: Pose) -> void:
	var energy := p.style.energy
	var brace := .0
	var answer := .0
	var relief := .0
	if _exchange_age < .88:
		if _gained:
			relief = _racing * _pulse(_exchange_age, .02, .20, .31, .69)
		else:
			brace = _racing * _pulse(_exchange_age, .0, .09, .16, .34)
			answer = _racing * _pulse(_exchange_age, .15, .36, .48, .88)
	var surge := _racing * _pulse(_burst_age, .0, .11, .22, .64) if _burst_age < .64 else .0
	var push := maxf(answer, surge)
	var effort := maxf(brace, push)
	var shrug := (.025 + .005 * energy) * push + .012 * brace - .014 * relief
	p.turns.Shoulder_L *= Quaternion(Vector3.BACK, shrug)
	p.turns.Shoulder_R *= Quaternion(Vector3.BACK, -shrug)
	var pin := .097 * relief - (.128 + .032 * energy) * effort
	var ears := Quaternion(Vector3.RIGHT, pin)
	p.turns.Ear_01_L *= ears
	p.turns.Ear_01_R *= ears
	p.turns.Ear_02_L *= Quaternion(Vector3.RIGHT, .053 * surge)
	p.turns.Ear_02_R *= Quaternion(Vector3.RIGHT, .042 * answer)
	p.joy = maxf(p.joy, (.12 + .045 * energy) * relief)
	p.grit = minf(1., p.grit + (.49 + .045 * p.style.poise) * effort)
	p.clench = .68 * brace
	p.jaw = maxf(p.jaw * (1. - p.clench), (.63 + .066 * energy) * push + .058 * surge)
	p.blink_guard = maxf(p.blink_guard, .84 * effort)


# RaceCamera begins its .74 s arc with 1.08 s of coast left. Let the
# expression arrive before the fist. Hand over to the stationary gesture
# as the last step lands, without reacting to a predicted placing.
func _portrait(p: Pose) -> void:
	var energy := p.style.energy
	var ease := _pulse(_after, -1.08, -.51 - .10 * energy, -.26, .18)
	# A quick cheer leads with the forearm. A measured nod or a
	# long breath takes longer to settle, with the gaze following.
	var nod := maxf(0., p.style.poise) * _pulse(_after, -.93, -.61, -.53, -.24)
	var sigh := maxf(0., -energy) * _pulse(_after, -.90, -.64, -.42, -.04)
	var exhale := .5 - .5 * cos(8.1 * (_after + 1.08))
	var recover := _pulse(_after, -1.08, -.86, -.28, .16)
	var win := place == 1
	var proud := (.695 + .083 * energy if win else .405 + .049 * energy) if place <= 3 else 0.
	# From a rear follow shot a three-quarter face appears with .59 s
	# of runout left. Carry the held breath into that view, then let
	# the corner of the mouth answer as the lens comes round in front.
	var front := _pulse(_after, -.72, -.49 - .024 * energy, -.42, -.18)
	var catch := .0
	var release := .0
	if place == 2:
		# Look back toward the winner, briefly hold the breath, then
		# acknowledge the result while the coast is still in view.
		catch = _narrow * _pulse(_after, -1.08, -.87, -.59, -.39)
		proud *= 1. - _narrow * (1. - smoothstep(-.56, -.37, _after))
	if win:
		release = (.65 + .22 * energy) * _pulse(_after, -.81, -.54, -.45, -.19)
	else:
		sigh += (.43 - .21 * energy) * _pulse(_after, -.91, -.64, -.46, -.14) * (1. - _narrow)
	p.joy = proud * ease
	var breath := lerpf(exhale, 1., front)
	p.jaw = (.22 + .27 * breath + .07 * proud + .071 * sigh + .092 * release) * recover * (1. - .8 * catch)
	p.grit = maxf(p.grit, .38 * catch)
	var rise := (.084 * proud - .053 * exhale + .043 * energy) * ease - .043 * nod
	p.turns.Chest *= Quaternion(Vector3.LEFT, rise)
	p.turns.Neck *= Quaternion(Vector3.LEFT, .07 * proud * ease - .063 * nod - .045 * sigh)
	p.turns.Head *= Quaternion.from_euler(Vector3(.044 * exhale + .067 * nod, -.061 * proud, -.037 * proud + .071 * p.style.balance) * ease)
	p.attend(-.26 * proud * ease, (.12 * proud - .15 * exhale) * ease - .15 * nod)
	p.turns.Head *= Quaternion.from_euler(Vector3(.045 * catch - .036 * release + .023 * sigh, .061 * _winner_side * catch, 0))
	p.attend(.36 * _winner_side, -.11, catch)
	p.shut = (.27 if win else .19) * ease * exhale + .21 * nod + .29 * sigh
	p.shut *= 1. - .83 * catch
	p.shut += .11 * release
	p.blink_guard = maxf(ease * .72, front * .92)
	# Let the right forearm gather in front of the chest before the
	# salute. Rotate about the elbow in shoulder space, not a wrist axis.
	var gather := ease * (.22 + (.81 + .28 * energy) * proud + .13 * exhale)
	gather += .13 * release
	var arm := p.turns.Arm_R
	var fold := Quaternion.from_euler(Vector3(-gather, .33 * gather, .0))
	p.turns.Elbow_R = arm.inverse() * fold * arm * p.turns.Elbow_R
	p.turns.Shoulder_L *= Quaternion(Vector3.BACK, -.045 * ease)
	# Make room for the short jacket as the forearm crosses its side seam.
	p.turns.Shoulder_R *= Quaternion(Vector3.BACK, .028 * ease)
	var ear := (.25 * proud - .093 * exhale + .091 * energy) * ease + .124 * release - .164 * catch - .07 * sigh
	p.perk_ear("L", ear, .08 * ease)
	p.perk_ear("R", ear, .09 * ease * exhale)


func _chase(p: Pose) -> void:
	# Fold above the pelvis. The swinging and planted legs keep their
	# original parent, foot placement, cadence and velocity.
	var before := _torso(p)
	var pitch := .096 * drive + .307 * dip + .049 * _attack - .096 * _hold
	pitch += (.017 * _push + .009 * _duel) * (1. - dip)
	p.turns.Waist *= Quaternion(Vector3.RIGHT, .32 * pitch)
	p.turns.Spine *= Quaternion(Vector3.RIGHT, .39 * pitch)
	p.turns.Chest *= Quaternion(Vector3.RIGHT, .29 * pitch)
	if dip > .55:
		_set_chest(p)
	# On a check the chest pitches back. Preserve lateral clearance at
	# the descending fist instead of mirroring the forward drive inward.
	var room := .52 * maxf(.0, pitch) + (.026 + .27 * p.sleeve_room) * dip
	_carry(p, before, room + .038 * _hold, .32 * absf(pitch))
	p.turns.Neck *= Quaternion.from_euler(Vector3(-.46 * pitch, .13 * glance, 0))
	p.turns.Head *= Quaternion.from_euler(Vector3(-.32 * pitch, .16 * glance, -.041 * glance))
	p.attend(.96 * _gaze + p.gaze.x * (1. - absf(_gaze)), .15 * dip + .055 * _attack)
	p.rival_turn += glance
	p.race_hold = _hold
	p.tape_dip = dip
	p.grit = clampf(drive + .38 * dip + .35 * _hold + .46 * _attack, p.grit, 1.)
	p.grit = minf(1., p.grit + .17 * _push + .12 * _duel)
	var air := maxf(drive, _attack) * (.54 + .12 * sin(6.7 * p.clock + TAU * phase))
	if _duel > 0. or _push > 0.:
		var pulse := sin(9.2 * p.clock + TAU * phase)
		air += (.079 + .053 * pulse) * _duel + (.104 + .034 * pulse) * _push
	p.jaw = maxf(p.jaw, air + .19 * dip)
	# The eyes start before the neck. Keep the first part of the look
	# readable even when it coincides with a runner's automatic blink.
	p.blink_guard = maxf(dip, maxf(absf(_gaze), absf(glance)))


# Torso counter-rotation can put the actual neck furthest forward
# several ticks before peak effort. Guide the hip-to-neck line through
# the tape, relative to this rig's natural back curvature.
func _set_chest(p: Pose) -> void:
	var rest := p.rest
	var neutral := rest.Neck - rest.Hip
	var target := atan2(neutral.z, neutral.y) + deg_to_rad(30 + 15 * _extension - 9 * (1 - dip))
	var hip := p.turns.Hip
	var pelvis := hip * (rest.Waist - rest.Hip)
	var axes := hip * p.turns.Waist
	var trunk := axes * (rest.Spine - rest.Waist)
	axes *= p.turns.Spine
	trunk += axes * (rest.Chest - rest.Spine)
	axes *= p.turns.Chest
	trunk += axes * (rest.Neck - rest.Chest)

	# In side view only the waist-to-neck vector is free. Its projection
	# perpendicular to the desired line must cancel that of the pelvis.
	var span := Vector2(trunk.y, trunk.z).length()
	var offset := pelvis.y * sin(target) - pelvis.z * cos(target)
	var angle := target + asin(clampf(offset / maxf(.001, span), -1, 1)) - atan2(trunk.z, trunk.y)
	var tilt := Quaternion(Vector3.RIGHT, clampf(angle, -.04, .04) * smoothstep(.55, .97, dip))
	p.turns.Waist = hip.inverse() * tilt * hip * p.turns.Waist
	p.turns.Neck = axes.inverse() * tilt.inverse() * axes * p.turns.Neck


static func _torso(p: Pose) -> Quaternion:
	return p.turns.Hip * p.turns.Waist * p.turns.Spine * p.turns.Chest


# The chest can fall 5 cm at the tape. Carry the fists up and clear
# the rising knee without widening the gait or changing arm cadence.
static func _carry(p: Pose, before: Quaternion, room: float, lift: float) -> void:
	var after := _torso(p)
	var guide := Quaternion.from_euler(Vector3(-lift, 0, room))
	var left := after * p.turns.Shoulder_L
	p.turns.Arm_L = left.inverse() * guide * before * p.turns.Shoulder_L * p.turns.Arm_L
	guide = Quaternion.from_euler(Vector3(-lift, 0, -room))
	var right := after * p.turns.Shoulder_R
	p.turns.Arm_R = right.inverse() * guide * before * p.turns.Shoulder_R * p.turns.Arm_R


func _finish(p: Pose) -> void:
	var before := _torso(p)
	var t := _after
	var breath := .5 - .5 * cos(5.8 * t)
	p.arm_sweep = .72 * cheer
	p.attend(0, .06, cheer)
	if place == 1:
		_victory(p)
	elif place == 2 or place == 3:
		var nod := _pulse(t, -.08, .28, .32, .73)
		nod *= 1. + .17 * _narrow + .07 * p.style.poise
		p.turns.Spine *= Quaternion(Vector3.LEFT, .066 * (1 - breath) * cheer)
		p.turns.Neck *= Quaternion(Vector3.RIGHT, (.136 * nod - .048) * cheer)
		p.turns.Head *= Quaternion(Vector3.RIGHT, (.105 * nod - .05) * cheer)
		p.shut = maxf(p.shut, _pulse(t, .123, .205, .358, .52))
		_carry(p, before, .045 * cheer, .0)
		Reaction.smile(p, .78 * cheer, .19)
	else:
		var sag := (.043 + (.082 - .022 * p.style.energy) * breath) * cheer
		p.turns.Spine *= Quaternion(Vector3.RIGHT, .68 * sag)
		p.turns.Chest *= Quaternion(Vector3.RIGHT, .32 * sag)
		p.turns.Neck *= Quaternion(Vector3.RIGHT, .86 * sag)
		_carry(p, before, .064 * cheer, .04 * cheer)
		p.jaw = maxf(p.jaw, (.24 + .29 * breath) * cheer)


# Gather both hands before the last foot settles. Lead the salute with the
# shoulder and let the forearm catch up. One small recoil settles the weight
# without repeating the punch. The stance and planted feet belong to Gait.
func _victory(p: Pose) -> void:
	var t := _after + .034 * p.style.energy * cheer
	var brace := _pulse(t, -.48, -.06, 1.39, 2.18)
	var grip := _pulse(t, -.41, -.10, 1.46, 1.96)
	var support := _pulse(t, -.40, .02, 1.30, 2.08)
	var coil := _pulse(t, -.38, -.08, -.06, .17)
	var rise := _pulse(t, -.095, .30, 1.20, 1.80)
	var extend := _pulse(t, .004, .36, 1.23, 1.72)
	var settle := _pulse(t, .34, .57, .62, 1.24)
	var look := _pulse(t, -.17, .23, .73, 1.55)
	var drive_up := rise - .093 * settle
	var stretch := extend - .056 * settle
	var release := _pulse(t, .47, 1.03, 1.39, 1.95)
	p.arm_sweep = maxf(p.arm_sweep, brace)
	p.turns.Spine *= Quaternion.from_euler(Vector3(.083 * coil - .071 * rise, .077 * coil, -.067 * drive_up))
	p.turns.Chest *= Quaternion.from_euler(Vector3(-.065 * drive_up, -.128 * rise, -.052 * drive_up))
	p.turns.Neck *= Quaternion.from_euler(Vector3(-.063 * look, -.095 * look, .060 * rise))
	p.turns.Head *= Quaternion.from_euler(Vector3(.055 * coil + .053 * release, -.084 * look + .102 * release, .048 * release))
	p.attend(-.52 * look + .22 * release, -.32 * look + .08 * release, cheer)
	p.blink_guard = maxf(p.blink_guard, cheer)
	p.shut = maxf(p.shut, _pulse(t, .22, .34, .49, .67))
	Reaction.smile(p, cheer, .36 + .40 * rise - .19 * release)
	# Both arms use the same chest space. The elbow is the relative
	# rotation between the two segments, so the wrist never flips.
	var upper := Quaternion(Vector3.LEFT, .48 + 2.32 * drive_up) * Quaternion(Vector3.BACK, 1.08 - .31 * rise - .13 * sin(PI * rise))
	var lower := Quaternion(Vector3.LEFT, 2.40 + .68 * stretch) * Quaternion(Vector3.BACK, 1.66 - .45 * stretch)
	lower *= Quaternion(Vector3.LEFT, 1.07)
	p.turns.Shoulder_R = p.turns.Shoulder_R.slerp(Quaternion.from_euler(Vector3(.04, .124 - .18 * rise, -.19 * rise)), brace)
	p.turns.Arm_R = p.turns.Arm_R.slerp(upper, brace)
	p.turns.Elbow_R = p.turns.Elbow_R.slerp(upper.inverse() * lower, brace)
	p.turns.Wrist_R = p.turns.Wrist_R.slerp(Quaternion.from_euler(Vector3(-.04 - .14 * stretch, -.05, .03)), brace)
	# Pull the other hand towards the ribs, with the elbow behind the
	# fist, before releasing the shoulders back into the breathing pose.
	upper = Quaternion(Vector3.LEFT, .38 - .32 * rise) * Quaternion(Vector3.FORWARD, 1.13 + .055 * rise)
	lower = Quaternion(Vector3.LEFT, 2.47 - .24 * rise) * Quaternion(Vector3.FORWARD, 1.91 + .21 * rise)
	lower *= Quaternion(Vector3.LEFT, 1.04)
	p.turns.Shoulder_L = p.turns.Shoulder_L.slerp(Quaternion.from_euler(Vector3(.0, -.09 + .17 * rise, -.06)), support)
	p.turns.Arm_L = p.turns.Arm_L.slerp(upper, support)
	p.turns.Elbow_L = p.turns.Elbow_L.slerp(upper.inverse() * lower, support)
	p.turns.Wrist_L = p.turns.Wrist_L.slerp(Quaternion.from_euler(Vector3(-.09, .04, -.05)), support)
	_fist(p, 0, .98 * grip)
	_fist(p, 1, grip)
	for i in StridePose.TAIL.size():
		var wave := sin(6.6 * t - .62 * i)
		var bone: StringName = StridePose.TAIL[i]
		if p.turns.has(bone):
			p.turns[bone] *= Quaternion(Vector3.BACK, .118 * cheer * wave)


# The little and ring fingers fan out more at rest. Remove that fan before
# curling, or the fingertips stick out through the side of the closed hand.
static func _fist(p: Pose, side: int, weight: float) -> void:
	const FAN := [-.154, .049, .24, .39]
	const CURL := [1.49, 1.39, 1.32, 1.25]
	var keys := Pose.LEFT_FINGERS if side == 0 else Pose.RIGHT_FINGERS
	var sign_x := 1. if side == 0 else -1.
	for digit in 4:
		var start := digit * 3
		var bend := Quaternion(Vector3.FORWARD, CURL[digit] * sign_x)
		var spread := Quaternion(Vector3.DOWN, FAN[digit] * sign_x)
		var fold := bend * spread
		p.turns[keys[start]] = p.turns[keys[start]].slerp(fold, weight)
		for joint in [1, 2]:
			var key: StringName = keys[start + joint]
			var flex := Quaternion(Vector3.FORWARD, (1.68 if joint == 1 else 1.06) * sign_x)
			p.turns[key] = p.turns[key].slerp(spread.inverse() * flex * spread, weight)
	# Oppose the thumb across the first two knuckles.
	var base: StringName = StridePose.THUMB_01[side]
	var pad: StringName = StridePose.THUMB_02[side]
	p.turns[base] = p.turns[base].slerp(Quaternion.from_euler(Vector3(.0, .32, -.28) * sign_x), weight)
	p.turns[pad] = p.turns[pad].slerp(Quaternion(Vector3.UP, .91 * sign_x), weight)
	var tip: StringName = THUMB_TIPS[side]
	if p.rest.has(tip):
		p.turns[tip] = Quaternion(Vector3.UP, .78 * sign_x * weight) * Quaternion(Vector3.BACK, .78 * sign_x * weight)
