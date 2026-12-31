## Head-local expression targets. Time belongs to the gait sampler, including
## on low-frequency NPCs. No random state, timers or independent animation tree.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const Socket := preload("res://game/main/animation/eye_socket.gd")
const Profiles := preload("res://game/main/animation/baked/face_profiles.tres")
const Motion := Pose.Motion
const SIDES := ["L", "R"]
const INTERVALS := [3.72, 4.86, 3.28, 5.31, 4.04, 3.51, 4.63]
const PERIOD := 29.35
const EYES := [&"Eye_L", &"Eye_R"]
const BROWS := [&"Eyebrow_offset_L", &"Eyebrow_offset_R"]
const ARCHES := [&"Eyebrow_02_L", &"Eyebrow_02_R"]
const TOP_L := [&"Mouth_up_01_L", &"Mouth_up_02_L", &"Mouth_up_03_L"]
const TOP_R := [&"Mouth_up_01_R", &"Mouth_up_02_R", &"Mouth_up_03_R"]
const BOTTOM_L := [&"Mouth_bottom_01_L", &"Mouth_bottom_02_L", &"Mouth_bottom_03_L"]
const BOTTOM_R := [&"Mouth_bottom_01_R", &"Mouth_bottom_02_R", &"Mouth_bottom_03_R"]
const WIDTH := [.75, 2.4, 4.1]
const RISE := [.4, 1.85, 4.]
const GAP := [.96, .79, .47]

var active := false
var lids := Vector2.ZERO
var focus := 0.0
var opening := 0.0
var smile := 0.0
var eyes := Vector2.ZERO
var _blinks := 0.0
var _turn := 4.0
var _turning := false
var _metre := .001
var _width := .001
# Bone names and measured displacements share a slot in each lid.
# The sparse fit is fixed per model, only its weight changes in flight.
var _upper: Array[Array] = [[], []]
var _lower: Array[Array] = [[], []]
var _rise: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _fall: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _planes := [Vector2.ZERO, Vector2.ZERO]


static func mouth_unit(p: Pose) -> float:
	return clampf((p.rest.Mouth_up_01_C.y - p.rest.Chin.y) / 34, .00084, .00116)


# The mouth opens before contact, so the rate-limited jaw has caught up
# by delivery. Use the midpoint of both displaced lips in this tick's FK.
static func lips(p: Pose) -> Vector3:
	if not p.rest.has("Mouth_up_01_C") or not p.rest.has("Mouth_bottom_01_C") or not p.rest.has("Chin"):
		return p.head_frame() * (Vector3(0, .01, .095) * p.size)
	var center := p.rest.Mouth_up_01_C.lerp(p.rest.Mouth_bottom_01_C, .5)
	center += Vector3(0, -3.1 * p.jaw + .56 * p.joy, .7 * p.jaw) * mouth_unit(p)
	return p.head_frame() * (center - p.rest.Head)


func bind(model: Node3D, p: Pose, slug: String) -> void:
	reset()
	active = p.rest.has(&"Eye_L") and p.rest.has(&"Eye_R") and p.rest.has(&"Mouth_middle_L") and p.rest.has(&"Mouth_up_01_C") and p.rest.has(&"Chin")
	if not active:
		return
	_blinks = float(slug.hash() % 1487) * .001
	# Mouth proportions are quite different even on rigs of the same height.
	_width = clampf(p.rest.Mouth_middle_L.x * .094, .00071, .00125)
	_metre = mouth_unit(p)
	var fitted := Socket.fit(model, p.rest.Head, slug)
	for i in 2:
		_upper[i].clear()
		_lower[i].clear()
		_rise[i].clear()
		_fall[i].clear()
		_planes[i] = Vector2.ZERO
		if not fitted:
			continue
		var data: Array = Profiles.FIT[slug][i]
		var plane: Vector3 = data[0]
		_planes[i] = Vector2(plane.x, plane.y)
		for j in Profiles.LIDS.size():
			var name: String = Profiles.LIDS[j]
			var bone: StringName = name + "_" + SIDES[i]
			var dy: float = data[5][j]
			if not p.rest.has(bone) or is_zero_approx(dy):
				continue
			var lower := name.begins_with("Eye_bottom")
			var relief := 0.0 if lower else (1.2 if name.begins_with("Eye_up_1") else 2.0)
			var step := Vector3(0, dy, plane.y * dy + relief) * .001
			if lower:
				_lower[i].append(bone)
				_fall[i].append(step)
			else:
				_upper[i].append(bone)
				_rise[i].append(step)


func reset() -> void:
	_turn = 4.0
	_turning = false
	lids = Vector2.ZERO
	eyes = Vector2.ZERO
	focus = 0.0
	opening = 0.0
	smile = 0.0


static func _blink(t: float) -> float:
	return smoothstep(0, .070, t) * (1 - smoothstep(.101, .231, t))


func _cadence(clock: float) -> float:
	var time := fposmod(clock + _blinks, PERIOD)
	for span: float in INTERVALS:
		if time < span:
			return time
		time -= span
	return time


func sample(p: Pose, delta: float, speed: float, turn_rate: float, launch: float, recovery: float) -> void:
	if not active:
		return
	_turn += delta
	var turning := absf(turn_rate) > 2.18
	if turning and not _turning and _turn > 1.75 and p.mix < .05:
		_turn = 0
	_turning = turning
	var natural := _cadence(p.clock)
	var drive := maxf(smoothstep(6, 19, speed), launch)
	var exertion := drive
	match p.motion:
		Motion.SET:
			exertion = .92
		Motion.CLIMB:
			exertion = .62 + .32 * p.effort
		Motion.KICK:
			exertion = .61 + .39 * p.effort
		Motion.JUMP, Motion.LEAP:
			exertion = .38 + .62 * p.effort
		Motion.BIKE:
			exertion = .41 * p.effort + .24 * p.impact
		Motion.SWIM:
			exertion = .34 * p.effort
		_:
			exertion = 0.0
	var target := lerpf(drive, exertion, p.mix)
	var breath := .5 - .5 * cos(p.clock * 5.64)
	var air := target * (.23 + .145 * breath) + .46 * recovery * (.6 + .4 * breath)
	if p.motion == Motion.SWIM:
		air *= 1.0 - p.mix
	var step := delta if delta > 0 else 1.0
	focus = move_toward(focus, clampf(target + .29 * recovery, 0, 1), step * 4.4)
	opening = move_toward(opening, clampf(maxf(p.jaw, air * (1. - p.clench)), 0, 1), step * 7.7)
	smile = move_toward(smile, p.joy, step * 5.7)
	eyes = eyes.move_toward(p.gaze.limit_length(), step * 16.0)
	for i in 2:
		var delay := .007 * i
		var automatic := maxf(_blink(natural - delay), _blink(_turn - delay))
		# A sleeping or submerged face keeps the authored wake-up timing.
		var closed := maxf(p.shut, automatic * (1.0 - maxf(p.calm, p.blink_guard)))
		lids[i] = closed
		_eye(p, i, closed)
	_mouth(p)


func _eye(p: Pose, i: int, closed: float) -> void:
	var lower := lerpf(.34 * smile + .08 * focus + .095 * p.grit, 1, closed)
	var upper := lerpf(.085 * smile + .16 * focus + .085 * p.grit, 1, closed)
	if upper > 0:
		var keys := _upper[i]
		var travel := _rise[i]
		for j in keys.size():
			p.features[keys[j]] = travel[j] * upper
	if lower > 0:
		var keys := _lower[i]
		var travel := _fall[i]
		for j in keys.size():
			p.features[keys[j]] = travel[j] * lower
	# Travel along the actual plane of each iris rather than through it.
	var look := eyes * (.00365 * (1.0 - closed))
	p.features[EYES[i]] = Vector3(look.x, look.y, _planes[i].dot(look))
	var quiet := p.calm * (1 - focus)
	var brow := 3.4 * smile - 2.3 * focus - 1.9 * quiet - .48 * p.grit
	var arch := .172 * focus - .051 * smile - .026 * quiet + .061 * p.grit
	# Tilt the carrier as a rigid unit. The two sets of painted brow
	# strokes use different weight maps and must stay registered.
	p.turns[BROWS[i]] = Quaternion(Vector3.BACK, arch if i == 0 else -arch)
	if not is_zero_approx(brow) or not is_zero_approx(arch):
		var offset := (.75 * focus + .32 * smile) * _metre
		# Draw the carrier medially with the frown so the outer tip
		# stays tucked under the fringe while the arch steepens.
		var inward := (-.93 if i == 0 else .93) * p.grit
		p.features[BROWS[i]] = Vector3(inward * _metre, brow * _metre, offset)
		p.features[ARCHES[i]] = Vector3.UP * (.36 * smile + .16 * quiet) * _metre


func _mouth(p: Pose) -> void:
	if opening == 0 and smile == 0:
		return
	var drop := opening * _metre
	p.features.Chin = Vector3(0, -5.6, -.7) * drop
	p.features.Mouth_Root = Vector3.UP * (.56 * smile * _metre)
	p.features.Mouth_In = Vector3.DOWN * (2.9 * drop)
	p.features.Tooth_bottom = Vector3.DOWN * (8.0 * drop)
	p.features.Tooth_up = Vector3.UP * (1.8 * drop)
	p.features.Tongue = Vector3(0, -4, 1.2) * drop
	p.features.Mouth_up_01_C = Vector3(0, 2.9, .7) * drop
	p.features.Mouth_bottom_01_C = Vector3(0, -9.1, .7) * drop
	# Compute the symmetric contour only once. Keep the carriers'
	# contributions separate from the two outer joints they drive.
	var spread := smile + .2 * opening
	for j in 3:
		var wide: float = WIDTH[j] * spread
		var lift: float = RISE[j] * smile
		var up: float = lift + GAP[j] * 2.9 * opening
		var down: float = lift + GAP[j] * -9.1 * opening
		if j > 0:
			wide -= 1.5 * smile
			up -= 1.3 * smile
			down -= 1.3 * smile
		var x := wide * _width
		p.features[TOP_L[j]] = Vector3(x, up * _metre, .4 * drop)
		p.features[TOP_R[j]] = Vector3(-x, up * _metre, .4 * drop)
		p.features[BOTTOM_L[j]] = Vector3(x, down * _metre, .4 * drop)
		p.features[BOTTOM_R[j]] = Vector3(-x, down * _metre, .4 * drop)
	const MIRROR := Vector3(-1, 1, 1)
	var corner := Vector3(1.5 * _width, 1.3 * _metre, 0) * smile
	var middle := Vector3((3.1 * smile + opening) * _width, 4.7 * smile * _metre - drop, -.35 * smile * _metre)
	var cheek := Vector3(.24, 2.43, .61) * smile * _metre
	p.features.Mouth_L = corner
	p.features.Mouth_R = corner * MIRROR
	p.features.Mouth_middle_L = middle
	p.features.Mouth_middle_R = middle * MIRROR
	p.features.Cheek_L = cheek
	p.features.Cheek_R = cheek * MIRROR
