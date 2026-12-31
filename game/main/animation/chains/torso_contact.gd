## Keep the free edges out of the chest as the shoulder rolls forward.
## All inputs are relative to the chest, independent of the track bank.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const RIBBON := &"Sp_Ch_Ribbon0_R_00"
const SLEEVE := &"Sp_Ao_Sleeve0_R_00"
const RIGHT := &"Sp_Ch_Collar0_R_00"
const LEFT := &"Sp_Ch_Collar0_L_00"

var active := false
var _air := false
var _sleeve := false
var _right := Quaternion.IDENTITY
var _left := Quaternion.IDENTITY


func bind(p: Pose, slug: String) -> void:
	_air = slug == "air-groove" and p.rest.has(RIBBON)
	_sleeve = _air and p.rest.has(SLEEVE)
	active = _air or (slug == "fuji-kiseki" and p.rest.has(RIGHT) and p.rest.has(LEFT))
	if _sleeve:
		_right = _arc(Vector3(.125, .062, .0))
	elif active and not _air:
		_right = _arc(Vector3(-.020, -.091, -.098))
		_left = _arc(Vector3(.007, -.077, .145))


func _arc(v: Vector3) -> Quaternion:
	return Quaternion(v.normalized(), v.length())


func apply(p: Pose, flow: float) -> void:
	if _air:
		if (p.motion == Pose.Motion.SET or p.tape_dip > .0) and p.turns.has(&"Arm_R"):
			_ribbon(p)
	elif p.motion == Pose.Motion.GROUND and flow > .14 and p.turns.has(&"Arm_L"):
		_lapels(p, smoothstep(.14, .44, flow))


func _ribbon(p: Pose) -> void:
	# In the blocks the raised arm pushes the root inwards. Across the
	# line the trailing arm frees the tip, but a full lift hits the thigh.
	var reach := (p.turns.Shoulder_R * p.turns.Arm_R * Vector3.LEFT).z
	var lift := .054 * p.tape_dip * (.4 + .6 * smoothstep(-.35, .20, -reach))
	if p.motion == Pose.Motion.SET:
		var load := p.mix * (.55 + .45 * smoothstep(-.65, .84, reach))
		lift = .105 * load
		if _sleeve:
			p.turns[SLEEVE] = Quaternion.IDENTITY.slerp(_right, load) * p.turns[SLEEVE]
			p.gathers[SLEEVE] = p.gathers.get(SLEEVE, 1.0) * (1.0 - .04 * load)
	p.turns[RIBBON] = Quaternion(Vector3.RIGHT, -lift) * p.turns[RIBBON]


func _lapels(p: Pose, moving: float) -> void:
	# The high right lapel follows the clavicle. The wider left flap also
	# rolls against the rising upper arm. Leave both loose on the backswing.
	var right := (p.turns.Shoulder_R * Vector3.LEFT).z
	var left := (p.turns.Shoulder_L * Vector3.RIGHT).z
	var lift := (p.turns.Shoulder_L * p.turns.Arm_L * Vector3.RIGHT).z
	if right > .0:
		_fold(p, RIGHT, _right, Vector3(.0064, -.0021, .001), .116, moving * smoothstep(.0, .09, right))
	if left + .15 * lift > .0:
		_fold(p, LEFT, _left, Vector3(-.0051, -.0015, .007), .07, moving * smoothstep(.0, .18, left + .15 * lift))


func _fold(p: Pose, bone: StringName, arc: Quaternion, shift: Vector3, gather: float, w: float) -> void:
	p.turns[bone] = Quaternion.IDENTITY.slerp(arc, w) * p.turns[bone]
	p.offsets[bone] = p.offsets.get(bone, Vector3.ZERO) + shift * w
	p.gathers[bone] = p.gathers.get(bone, 1.0) * (1.0 - gather * w)
