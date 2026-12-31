## Passive chains use the final blended body pose. The drive is continuous
## through a change of activity or a low-frequency NPC animation update.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const SwimClearance := preload("res://game/main/animation/chains/swim_clearance.gd")
const SupportDrape := preload("res://game/main/animation/chains/support_drape.gd")
const SwingClearance := preload("res://game/main/animation/chains/swing_clearance.gd")
const Binding := preload("res://game/main/animation/chains/binding.gd")
const Kind := Binding.Kind
const Link := Binding.Link

var _head := preload("res://game/main/animation/chains/head_clearance.gd").new()
var _torso := preload("res://game/main/animation/chains/torso_clearance.gd").new()
var _support := SupportDrape.new()
var _swim := SwimClearance.new()
var _clearance := SwingClearance.new()
var links: Array[Link] = []
var ground := Vector3.ZERO  # phase, wind, lateral airflow
var action := Vector3.ZERO
var _last_height := 0.0
var _last_yaw := 0.0
var _heave := 0.0
var _swing := 0.0
var _first := true
# A wave has one phase per chain depth and side, shared across materials.
var _lags := PackedFloat64Array()
var _flutter := PackedFloat64Array()
var _ripple := PackedFloat64Array()


func bind(p: Pose, slug: String) -> void:
	links = Binding.collect(p, slug)
	_lags.clear()
	var waves := {}
	for link in links:
		var key := 3 * link.index + int(link.side)
		if not waves.has(key):
			waves[key] = _lags.size()
			_lags.append(.67 * link.index + .3 * link.side)
		link.wave = waves[key]
	_flutter.resize(_lags.size())
	_ripple.resize(_lags.size())
	_clearance.bind(slug)
	_swim.bind(p, links, slug)
	_support.bind(p, slug, _clearance.short_jacket)
	_torso.bind(p, slug)
	_head.bind(p, slug)
	reset()


func drape(p: Pose, support: Pose.Support, pressure: Vector2, delta: float) -> void:
	_support.apply(p, links, support, pressure, delta)
	if p.motion == Pose.Motion.EAT:
		_torso.seated(p)


func reset() -> void:
	_first = true
	_clearance.reset()
	_swim.wet = false
	for link in links:
		link.fold = Quaternion.IDENTITY
	_last_height = 0.0
	_last_yaw = 0.0
	_heave = 0.0
	_swing = 0.0
	ground = Vector3.ZERO
	action = Vector3.ZERO


func sample(p: Pose, delta: float, acceleration: float, yaw_rate: float,
		recovery := 0.0, pivot := 0.0, placed := false) -> void:
	if links.is_empty():
		return
	var wet := p.mix * p.immersion
	var pillow := p.mix * p.effort if p.motion == Pose.Motion.REST else .0
	var flow := lerpf(ground.y, action.y, p.mix)
	var sway := lerpf(ground.z, action.z, p.mix)
	var beat := lerp_angle(ground.x, action.x, p.mix)
	var frame := p.head_frame()
	var top := frame.origin.y / p.size
	var yaw := atan2(frame.basis.z.x, frame.basis.z.z)
	if placed:
		_first = true
	if not _first and delta > 0.0:
		var lift := clampf((top - _last_height) / delta, -2.5, 2.5)
		var turn := clampf(angle_difference(_last_yaw, yaw) / delta + yaw_rate, -6, 6)
		_heave = lerpf(_heave, lift, 1.0 - exp(-16.0 * delta))
		_swing = lerpf(_swing, turn, 1.0 - exp(-12.0 * delta))
	_last_height = top
	_last_yaw = yaw
	# Signed input keeps the direction of the lag when braking or
	# crossing from one side of a bend to the other.
	var drag := flow + .012 * acceleration * (1 - p.mix) + wet * smoothstep(.0, 3.35, p.water_speed) * .19
	# At a run the upper arm comes level with the head. Carry the
	# wake through a bound, then let the tips fall first on braking.
	var gust := ground.y * (1.0 - p.mix)
	if p.motion == Pose.Motion.LEAP:
		gust += action.y * p.mix
	var draft := smoothstep(.16, .66, gust) * (.67 + .33 * smoothstep(.46, 1.0, gust))
	_clearance.track(p, delta, gust, ground.y, pivot, _first)
	# Pressure builds on the drive. Modulate the existing travelling
	# wave so the tips follow their roots even through a pace change.
	var surge := p.grit * draft if p.motion == Pose.Motion.GROUND else .0
	var amplitude := .006 + .042 * flow + surge * (.009 + .005 * sin(p.clock * 5.64))
	var cross := sway - .042 * _swing
	var gravity := frame.basis.z.y * (1.0 - wet)
	for wave in _lags.size():
		var lag := _lags[wave]
		_flutter[wave] = amplitude * sin(beat * 2 - lag - .88) + .012 * _heave
		_ripple[wave] = sin(beat - lag)
	var bend_base := .015 + .083 * drag
	var open_base := .014 + .12 * flow
	var back_pitch := .41 * drag + .052 * gravity - .51 * pillow
	var back_fan := .047 * flow + .178 * pillow
	var damping := 1.0 - .27 * wet
	var prime := _first or delta == 0.0
	# Contacts and body dimensions stay fixed during this spring pass.
	var stride_room := _clearance.stride_room
	var lock_room := _clearance.lock_room
	var jump_lift := _clearance.jump_lift
	var yoke_lift := _clearance.yoke_lift
	var edge_limit := .017 * p.size
	var turns := p.turns
	for link in links:
		var i := link.index
		var s := link.side
		var wave := link.wave
		var ripple := _ripple[wave]
		var flutter := _flutter[wave]
		var tension := link.tension
		var target := Vector3.ZERO
		match link.kind:
			Kind.BANG, Kind.LOCK:
				# Keep the fringe on the outside of its fitted socket.
				# Side locks open at the temple as speed rises. A tuft
				# pointing upwards needs the opposite pitch.
				var bend := clampf(bend_base + flutter + .036 * pillow, .009, .156)
				var open := clampf(open_base - .076 * s * cross + .46 * flutter, .005, .21)
				if link.kind == Kind.BANG:
					open *= .35
				target = Vector3(-bend, 0, s * open) * (.94 if i == 0 else .39)
				if link.above:
					target *= -1
			Kind.BACK:
				var pitch := back_pitch
				# Lift above the returning elbow at the root. The next link
				# curves back down, with less compensation on short locks.
				if not link.above and link.edge.y < edge_limit:
					var span := link.span
					if i == 0:
						pitch += draft * link.lift
					else:
						pitch -= draft * span * (.63 if i == 1 else .21)
				var fan := s * back_fan
				target = Vector3((pitch + flutter) * tension, cross * .78 * tension + .018 * ripple,
					fan * tension + .017 * ripple * flow)
				if i == 0:
					target.y += .211 * s * draft
			Kind.CAPE, Kind.HEM, Kind.BOW:
				var span := link.span
				var flex := link.flex
				var drop := .08 + .42 * span
				var stream := drop * drag if link.rear else -.084 * flow
				if link.rear:
					# Let long free ends fall on deceleration. A fast cape
					# catches more air at the leading edge than at its hem.
					stream -= span * (.128 * (1 - flow) + (.115 * flow if link.kind == Kind.CAPE else .046 * flow))
				var sweep := tension * (.15 + .43 * span) * cross
				var fan := s * (.074 * drag + .025 * ripple)
				var fold := (.56 + span) * flutter + .027 * ripple * flow
				if link.long_tie > 0:
					var long := link.long_tie * (1.0 - flow)
					# The long twin ties hang down at the knot and curl
					# outwards near the hem. Leave the bind scale intact.
					stream -= .204 * long
					if i >= 2:
						stream += 1.04 * long
						fan += .86 * long * s
					fan -= .029 * long * s
				target = Vector3(tension * stream + fold, sweep + .26 * fold, (fan + .2 * sweep) * tension) * flex
				if not link.rear:
					target.z += s * flow * .063 * flex * tension
				if i == 0 and link.kind == Kind.CAPE:
					target += link.shoulder_room * draft
			Kind.ORNAMENT:
				target = Vector3(-.085 * flow + flutter, .14 * cross, s * .031 * ripple) * tension
		# Exact damped step even for a skipped NPC sample. Keep the
		# recurrence local to avoid a script call for every single link.
		if prime:
			link.velocity = Vector3.ZERO
			link.angle = target
		else:
			var rate := link.rate * damping
			var gap := link.angle - target
			var tangent := link.velocity + rate * gap
			var decay := exp(-rate * delta)
			link.angle = target + decay * (gap + delta * tangent)
			link.velocity = decay * (link.velocity - delta * rate * tangent)
		var rotation := Quaternion.from_euler(link.angle)
		var space := lock_room if link.head else stride_room
		if space > .00001 and link.swing_room != Vector3.ZERO:
			var bend := link.swing_room
			if link.kind == Kind.BACK:
				# At a sprint, airflow has already lifted the back pieces.
				bend.x *= 1.0 - .65 * draft
			rotation = Quaternion.from_euler(space * bend) * rotation
		if jump_lift > 0.0 and link.mane:
			rotation = Quaternion.from_euler(Vector3(.215, .06 * s, -.156 * s) * jump_lift) * rotation
		# The short shoulder yoke rises over the trailing elbow on a bound.
		# Give back that pitch at the next link so the hem streams behind.
		if link.kind == Kind.CAPE and yoke_lift > 0:
			if i == 0:
				rotation = Quaternion.from_euler(Vector3(.405, -.061 * s, .076 * s) * yoke_lift) * rotation
				p.offsets[link.bone] = Vector3(-.005 * s, .024, 0) * yoke_lift
			elif i == 1:
				rotation = Quaternion(Vector3.RIGHT, -.29 * yoke_lift) * rotation
		turns[link.bone] = rotation
	if p.motion == Pose.Motion.READ:
		_support.reading(p)
	_clearance.apply(p, delta, gust, ground.y, recovery, _first)
	_torso.apply(p, flow, delta, _first)
	if p.motion == Pose.Motion.SWIM:
		_swim.apply(p, links, frame.basis)
	elif _swim.wet:
		_swim.settle(p, delta, placed)
	_first = false


# Supported hair can still move when a seat or bed gathers it.
func finish_head(p: Pose, delta: float) -> void:
	if _head.active:
		_head.apply(p, delta)
