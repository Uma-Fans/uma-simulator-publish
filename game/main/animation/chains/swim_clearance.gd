## Water drags the long locks back relative to the shoulders even when
## the head rolls to breathe. Keep roots attached at the temples.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const Binding := preload("res://game/main/animation/chains/binding.gd")


# Extra pitch (radians) when the arms scull beside the body and
# when they reach overhead. Z folds the two sides in opposite directions.
const TRIM := {
	"daiwa-scarlet": {"Hair0": Vector3(0, .33, 0)},
	"fenomeno": {"Hair3": Vector3(0, 0, -.25), "Hair5": Vector3(.38, 0, 0)},
	"hishi-akebono": {"Hair3": Vector3(.45, 0, 0)},
	"matikane-tanhauser": {"Hair0": Vector3(0, .32, 0), "Hair2": Vector3(0, .23, 0)},
	"narita-brian": {"Ribbon0": Vector3(0, .24, 0)},
	"rigantona": {"Hair1": Vector3(0, 0, -.24), "Hair3": Vector3(0, 0, -.22)},
	"silence-suzuka": {"Hair2": Vector3(.28, 0, 0)},
	"speed-symboli": {"Hair0": Vector3(0, 0, -.26)},
	"twin-turbo": {"Hair2": Vector3(.32, 0, 0)},
}
# Shoulder and chest ribbons need room around the elbow as the arms
# scull and brace. The trim fades before the overhead reach.
const DRAPE := {
	"admire-vega": {"Sp_So_Mantle0_FLL_00": Vector3(0, -.39, 0)},
	"darley-arabian": {"Sp_Hi_Ribbon0_L_00": Vector3(.27, 0, 0)},
	"fuji-kiseki": {
		"Sp_Wa_Jacket0_FR_00": Vector3(-.21, 0, 0),
		"Sp_Wa_Jacket0_FRR_00": Vector3(-.21, 0, 0),
	},
	"grass-wonder": {
		"Sp_Ch_Ribbon1_L_00": Vector3(.299, 0, -.24),
		"Sp_Ch_Ribbon1_R_00": Vector3(.299, 0, .24),
	},
	"tamamo-cross": {
		"Sp_Si_Jacket0_FL_00": Vector3(0, .37, 0),
		"Sp_Si_Jacket0_FR_00": Vector3(0, .37, 0),
	},
	"tm-opera-o": {"Sp_Ch_Mantle0_L_00": Vector3(.30, 0, 0)},
}
# While the torso straightens the wet ends lag behind the arms.
const RELEASE := {
	"hishi-amazon": {"Sp_Ch_Ribbon0_FL_00": Vector3(0, 0, -.106)},
	"tamamo-cross": {
		"Sp_Si_Jacket0_FL_00": Vector3(-.09, 0, 0),
		"Sp_Si_Jacket0_FR_00": Vector3(-.09, 0, 0),
	},
}
var wet := false
var _elapsed := 0.0
var _release: Dictionary[StringName, Vector3] = {}
var _ribbon_lag := 0.0
var _hem_room := 0.0
var _fringe: Dictionary[StringName, float] = {}
var _drape: Dictionary[StringName, Vector3] = {}
var _roots: Dictionary[StringName, Vector3] = {}


func bind(p: Pose, links: Array[Binding.Link], slug: String) -> void:
	_roots.clear()
	_release.clear()
	_fringe.clear()
	_drape.clear()
	var fit: Dictionary = TRIM.get(slug, {})
	var drape: Dictionary = DRAPE.get(slug, {})
	var release: Dictionary = RELEASE.get(slug, {})
	_ribbon_lag = .78 if slug == "grass-wonder" else 0.0
	# Only long hair can reach a flared rear skirt. Measure the current
	# outfit on rebind so a swimsuit never inherits that extra clearance.
	_hem_room = 0.0
	for i in 9:
		var panel := StringName("Sp_Hi_MSkirt0_B_%02d" % i)
		if not p.rest.has(panel):
			break
		var depth := (p.rest.Hip.z - p.rest[panel].z) / p.size
		_hem_room = maxf(_hem_room, .215 * smoothstep(.17, .295, depth))
	var heavy := slug in ["calstone-light-o", "hishi-amazon", "maruzensky", "twin-turbo"]
	for link in links:
		if release.has(link.bone):
			_release[link.bone] = release[link.bone]
		elif heavy and link.mane:
			_release[link.bone] = Vector3(.086, 0, 0)
		if drape.has(link.bone):
			_drape[link.bone] = drape[link.bone]
		if link.index != 0 or not link.head:
			continue
		if link.mane:
			_roots[link.bone] = Vector3(lerpf(.34, .57, link.span), 0, 0)
		elif not fit.is_empty():
			var group := String(link.bone).get_slice("_", 2)
			if fit.has(group):
				var trim: Vector3 = fit[group]
				if slug == "fenomeno" and group == "Hair3":
					_fringe[link.bone] = link.side
				trim.z *= link.side
				_roots[link.bone] = trim


func apply(p: Pose, links: Array[Binding.Link], head: Basis) -> void:
	_elapsed = 0.0
	wet = not _release.is_empty() and (wet or p.mix > .92)
	var reach := smoothstep(.0, .76, p.effort)
	var spread := smoothstep(.0, .62, p.mix)
	if reach > 0.0:
		_stream(p, links, p.mix * reach, head.transposed())
	for bone in _roots:
		var trim := _roots[bone]
		var axis := Vector3(lerpf(trim.x, trim.y, reach), 0, trim.z * reach)
		p.turns[bone] = Quaternion.from_euler(axis * spread) * p.turns[bone]
	for bone in _fringe:
		var side := _fringe[bone]
		var flow := reach * spread
		p.turns[bone] = Quaternion(Vector3.UP, -.215 * side * flow) * p.turns[bone]
		p.offsets[bone] = Vector3(-.029 * side, -.002, 0) * flow * p.size
	var swing := spread * (1.0 - reach) * (1.0 + _ribbon_lag * reach)
	for bone in _drape:
		p.turns[bone] = Quaternion.from_euler(_drape[bone] * swing) * p.turns[bone]


func settle(p: Pose, delta: float, placed: bool) -> void:
	_elapsed += delta
	if placed or p.motion != Pose.Motion.GROUND or _elapsed >= .84:
		wet = false
		return
	var amount := smoothstep(0, .164, _elapsed) * (1.0 - smoothstep(.56, .84, _elapsed))
	for bone in _release:
		p.turns[bone] = Quaternion.from_euler(_release[bone] * amount) * p.turns[bone]


func _stream(p: Pose, links: Array[Binding.Link], pressure: float, to_head: Basis) -> void:
	var sway := .052 * sin(TAU * p.progress - 1.0)
	for link in links:
		if not link.head or link.above:
			continue
		if link.kind == Binding.Kind.BACK or (link.kind == Binding.Kind.BOW and link.length > .24):
			_trail(p, link, pressure, to_head, sway)
			continue
		if link.index != 0:
			continue
		if link.kind == Binding.Kind.LOCK or link.kind == Binding.Kind.BOW:
			var gather := pressure * p.size
			p.offsets[link.bone] = Vector3(-link.side * .014, .009, -.008) * gather
		if link.kind == Binding.Kind.BANG:
			p.gathers[link.bone] = 1.0 - .12 * pressure
		elif link.kind == Binding.Kind.LOCK:
			var flow := smoothstep(-.09, .03, link.edge.z)
			var tilt := Vector3(.51 - .12 * flow, .209 * link.side, -.39 * link.side)
			p.gathers[link.bone] = 1.0 - .155 * pressure
			p.turns[link.bone] = Quaternion.from_euler(tilt * pressure) * p.turns[link.bone]


# The body is already prone. Aim each lock along the lane in facing space,
# so rolling the head to breathe doesn't swing the whole length out of the water.
func _trail(p: Pose, link: Binding.Link, pressure: float, to_head: Basis, sway: float) -> void:
	var bone := link.bone
	var target := Quaternion.IDENTITY
	if link.index == 0:
		var rest := link.rest_direction
		if rest.is_zero_approx():
			return
		# Short locks clear the neck. Longer ends flatten out beyond the shoulders.
		var rise := .19 - .22 * smoothstep(.18, .86, link.length)
		rise += _hem_room * smoothstep(.36, .58, link.length)
		var trail := Vector3(.32 * rest.x + .04 * link.side + sway * link.span, rise, -1.0)
		target = Quaternion(rest, to_head * trail.normalized())
	else:
		# Let the tips settle towards the surface. Retain a little of the
		# damped travelling wave without accumulating the dry lift at every joint.
		target = Quaternion(Vector3.RIGHT, -.049 * link.span)
		pressure *= .80
	p.turns[bone] = p.turns[bone].slerp(target, pressure)
