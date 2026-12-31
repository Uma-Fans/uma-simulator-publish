## Keep free ornaments outside the locks they sit on. Never rotate the ears,
## scalp or face, or move the knot away from its authored attachment point.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const LEFT := &"Sp_He_Ribbon0_L_00"
const RIGHT := &"Sp_He_Ribbon0_R_00"
# Small hinge biases in head space, measured on independent skinned panels.
# The two tails of an offset knot do not start at mirror-image clearances.
const FIT := {
	"admire-vega": {&"Sp_He_Acce0_R_00": Vector3(0, 0, -.06)},
	"calstone-light-o": {&"Sp_He_Acc0_R_00": Vector3(.20, 0, -.29)},
	"matikane-tanhauser": {RIGHT: Vector3(0, 0, -.10)},
	"meisho-doto": {&"Sp_He_Acc0_R_00": Vector3(0, 0, -.055)},
	"narita-brian": {LEFT: Vector3(0, 0, .125), RIGHT: Vector3(-.145, 0, 0)},
	"satono-diamond": {&"Sp_He_Acc1_R_00": Vector3(0, 0, -.125)},
	"special-week": {LEFT: Vector3(.21, 0, 0), RIGHT: Vector3(.21, 0, 0)},
	"tamamo-cross": {LEFT: Vector3(.30, 0, -.06), RIGHT: Vector3(.43, 0, -.06)},
	"vodka": {&"Sp_He_Acc0_L_00": Vector3(.06, 0, 0)},
}

# A seated forearm can pass behind a temple lock or under a long mane.
# Carry the strand clear with the shoulder, then release it on standing.
const TEMPLE := &"Sp_He_Hair2_R_00"
const BACK := &"Sp_He_Hair4_L_00"
const SEATED := {
	"agnes-digital": {BACK: Vector3(.14, 0, 0), &"Sp_He_Hair4_C_00": Vector3(.07, 0, 0),
			&"Sp_He_Hair3_L_00": Vector3(.07, 0, 0)},
	"calstone-light-o": {TEMPLE: Vector3(0, 0, .20)},
	"grass-wonder": {TEMPLE: Vector3(.189, 0, .105)},
	"hishi-akebono": {&"Sp_He_Hair3_L_00": Vector3(.15, 0, 0)},
	"matikane-tanhauser": {TEMPLE: Vector3(.212, .122, .069)},
	"mayano-top-gun-halloween": {BACK: Vector3(0, 0, -.14), TEMPLE: Vector3(.10, 0, 0)},
	"narita-brian": {TEMPLE: Vector3(.12, 0, 0)},
	"still-in-love": {BACK: Vector3(0, 0, -.066)},
	"twin-turbo": {TEMPLE: Vector3(.189, 0, .105)},
}

var active := false
var _gain := 1.0
var _seated: Dictionary = {}
var _pins: Array[StringName] = []
var _trim: Array[Quaternion] = []
var _paired := false
var _offset := false
var _mane := false


func bind(p: Pose, slug: String) -> void:
	_seated = SEATED.get(slug, {})
	_pins.clear()
	_trim.clear()
	if FIT.has(slug):
		for pin in FIT[slug]:
			if p.rest.has(pin):
				_pins.append(pin)
				_trim.append(Quaternion.from_euler(FIT[slug][pin]))
	_paired = slug == "maruzensky" and p.rest.has(LEFT) and p.rest.has(RIGHT) \
			and p.rest.has(&"Sp_He_Hair4_L_00") and p.rest.has(&"Sp_He_Hair4_R_00")
	_offset = slug == "matikane-tanhauser" and p.rest.has(LEFT) and p.rest.has(&"Sp_He_Hair4_C_00")
	_mane = slug == "hishi-amazon" and p.rest.has(&"Sp_He_Hair4_R_00")
	active = _mane or _paired or _offset or not _pins.is_empty() or not _seated.is_empty()


func apply(p: Pose, delta: float) -> void:
	if not _seated.is_empty() and (p.motion == Pose.Motion.SIT or p.motion == Pose.Motion.EAT):
		var pressure := smoothstep(.0, .50, p.mix)
		for lock in _seated:
			if p.turns.has(lock):
				p.turns[lock] = Quaternion.from_euler(_seated[lock] * pressure) * p.turns[lock]
	# The left lock on the asymmetric cut reaches the rising cheek
	# during a call. Clear the smile without moving the painted brow.
	if _offset and p.joy > 0 and p.motion == Pose.Motion.GROUND:
		var lock := &"Sp_He_Hair2_L_00"
		if p.turns.has(lock):
			var smile := smoothstep(.08, .68, p.joy)
			p.turns[lock] = Quaternion(Vector3.RIGHT, .016 * smile) * p.turns[lock]
	# When the cheek turns towards a rival, the near lock swings into
	# the advancing elbow. Give that side room before the head arrives.
	if (_mane or _paired) and p.rival_turn != 0.0:
		var look := smoothstep(.20, .76, absf(p.rival_turn))
		if _paired:
			var side := TEMPLE if p.rival_turn > 0.0 else &"Sp_He_Hair2_L_00"
			if p.turns.has(side):
				p.turns[side] = Quaternion(Vector3.RIGHT, .052 * look) * p.turns[side]
		elif p.rival_turn > 0.0:
			var mane := &"Sp_He_Hair4_R_00"
			p.turns[mane] = Quaternion(Vector3.UP, -.015 * look) * p.turns[mane]
	var gain := 1.0
	match p.motion:
		Pose.Motion.GROUND, Pose.Motion.SET, Pose.Motion.SIT, Pose.Motion.EAT, Pose.Motion.READ:
			pass
		Pose.Motion.REST:
			gain -= p.mix * p.effort
		_:
			gain -= p.mix
	# A jump can hand off to water with a brand-new mix ramp.
	# Follow that ramp down, never up. A rebind during a full stroke
	# must release the dry bow lift immediately, even on the first frame.
	if p.motion == Pose.Motion.SWIM and not p.resume_stride:
		_gain = minf(gain, _gain)
	else:
		_gain = move_toward(_gain, gain, 5.5 * delta) if delta > 0 else gain
	gain = _gain
	if gain <= 0.0:
		return
	for i in _pins.size():
		var turn := _trim[i]
		if gain < 1.0:
			turn = Quaternion.IDENTITY.slerp(turn, gain)
		var pin := _pins[i]
		p.turns[pin] = turn * p.turns[pin]
	# The centre bow sits above the hair pivot. The cloth must lift faster
	# than the lower lock as it streams back. Keep the chain's own flutter.
	if _paired:
		_follow(p, LEFT, &"Sp_He_Ribbon0_L_01", BACK, gain)
		_follow(p, RIGHT, &"Sp_He_Ribbon0_R_01", &"Sp_He_Hair4_R_00", gain)
	elif _offset:
		_follow(p, LEFT, &"Sp_He_Ribbon0_L_01", &"Sp_He_Hair4_C_00", gain)


func _follow(p: Pose, pin: StringName, fold: StringName, lock: StringName, gain: float) -> void:
	var turn := p.turns[pin]
	var lift := p.turns[lock].get_euler().x
	var pitch := lift * 1.12 + .20 if _paired else lift + .55 - .29 * smoothstep(.65, .96, lift)
	var room := maxf(.17, pitch - turn.get_euler().x)
	p.turns[pin] = Quaternion(Vector3.RIGHT, room * gain) * turn
	# Let the free end trail instead of pointing the whole ribbon skyward.
	if p.turns.has(fold):
		var bend := -.38 * smoothstep(.82, 1.28, pitch)
		p.turns[fold] = Quaternion(Vector3.RIGHT, bend * gain) * p.turns[fold]
