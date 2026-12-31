## Smooth the arm and leg clearances independently of passive oscillation.
## Track before integrating the chain, adjust its roots after integration.
extends RefCounted

const StrideFit := preload("res://game/main/animation/chains/stride_fit.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const ActivityFit := preload("res://game/main/animation/chains/activity_fit.gd")

var lock_room := 0.0
var _outfit := ""
var _rival_fit: Dictionary
var _drive_fit: Dictionary
var _dip_fit: Dictionary
var _jump_fit: Dictionary
var _overhead_fit: Dictionary
var _landing := .0
var _land_fit: Dictionary
var _leap_fit: Dictionary
var _kick_fit: Dictionary
var _fastenings := {}
var _raise := {}
var _relax := {}
var _gesture := {}
var _gesture_room := 0.0
var short_jacket := false
var _low_bow := false
var _tie_spread := 0.0
var stride_room := 0.0
var _pivot_room := 0.0
var _tuck := 0.0
var yoke_lift := 0.0
var jump_lift := 0.0
var _overhead := 0.0
var _bound := 0.0
var _kick := 0.0


func bind(slug: String) -> void:
	_outfit = slug
	_kick_fit = ActivityFit.KICK.get(slug, {})
	_land_fit = ActivityFit.LAND.get(slug, {})
	_leap_fit = ActivityFit.LEAP.get(slug, {})
	_overhead_fit = ActivityFit.OVERHEAD.get(slug, {})
	_jump_fit = ActivityFit.JUMP.get(slug, {})
	_dip_fit = StrideFit.DIP.get(slug, {})
	_drive_fit = StrideFit.DRIVE.get(slug, {})
	_rival_fit = StrideFit.RIVAL.get(slug, {})
	_fastenings = StrideFit.FIT.get(slug, {})
	_raise = ActivityFit.RAISE.get(slug, {})
	_relax = ActivityFit.RELAX.get(slug, {})
	_gesture = ActivityFit.TURN.get(slug, {})
	short_jacket = slug in ["tamamo-cross", "fuji-kiseki"]
	_low_bow = slug in ["grass-wonder", "oguri-cap"]


func reset() -> void:
	lock_room = 0.0
	_tie_spread = 0.0
	stride_room = 0.0
	_pivot_room = 0.0
	_tuck = 0.0
	_gesture_room = 0.0
	yoke_lift = 0.0
	jump_lift = 0.0
	_overhead = 0.0
	_landing = 0.0
	_bound = 0.0
	_kick = 0.0


func track(p: Pose, delta: float, gust: float, wind: float, pivot: float, first: bool) -> void:
	# Arms need clearance already at a walk or in the gate. Smooth the
	# handoff separately from wind so the lower links keep their own lag.
	var arc := smoothstep(.026, .149, gust)
	if p.motion == Pose.Motion.SET:
		arc = maxf(arc, .91 * smoothstep(0, .53, p.mix))
	elif p.motion == Pose.Motion.BIKE:
		# Steps alongside a bicycle move the feet while the hands brace
		# the bars. Let the swing decay until the rider steps clear.
		arc = 0.0
	stride_room = arc if first else lerpf(stride_room, arc, 1.0 - exp(-delta * 19.0))
	# A pivot sends the side locks over the shoulder even at zero
	# linear speed. The waist panels can still hang under gravity.
	var sweep_rate := 16.0 if pivot > _pivot_room else 8.0
	_pivot_room = lerpf(_pivot_room, .81 * pivot, 1 - exp(-sweep_rate * delta))
	lock_room = maxf(stride_room, _pivot_room)
	# A leap can hand off to a swim before the landing envelope falls.
	# Keep the raised fabric continuous even when the motion tag changes.
	if _outfit == "tm-opera-o":
		var raised := p.mix * p.effort if p.motion == Pose.Motion.LEAP else .0
		yoke_lift = raised if first else move_toward(yoke_lift, raised, delta * 11.0)
	_track_arms(p, delta, wind)


func apply(p: Pose, delta: float, gust: float, wind: float, recovery: float, first: bool) -> void:
	if short_jacket:
		_front_hem(p)
	if _low_bow:
		_open_ties(p, delta, wind, first)
	# Preserve the crouch clearance across the handover from a leap
	# to water, where the approach clock reaches one and entry starts at zero.
	var bound := p.motion in [Pose.Motion.SET, Pose.Motion.LEAP]
	var tuck := smoothstep(.0, .16, p.mix) if bound else 0.0
	_tuck = tuck if first else move_toward(_tuck, tuck, delta * 10.0)
	if lock_room > .00001:
		# A long lock needs a wide arc around a driving elbow. At a walk
		# gravity dominates, and at full speed the wind already lifts it.
		var slow := 1.0 - smoothstep(.15, .52, wind)
		var fast := smoothstep(.62, .97, wind)
		var bands := Vector3(slow, 1 - slow - fast, fast)
		_clear_swing(p, _fastenings, stride_room, bands, _tuck)
	# Keep the trailing ends in the slipstream while the head turns.
	# The signed turn can reverse independently of the chest's pitch.
	if p.rival_turn and _rival_fit:
		_clear_swing(p, _rival_fit, p.rival_turn)
	if p.grit > 0.0 and _drive_fit:
		_clear_swing(p, _drive_fit, smoothstep(0, .23, p.grit))
	if p.race_hold > 0 and StrideFit.HOLD.has(_outfit):
		_clear_swing(p, StrideFit.HOLD[_outfit], p.race_hold)
	if p.tape_dip > .04 and _dip_fit:
		_clear_swing(p, _dip_fit, smoothstep(.04, .58, p.tape_dip))
	var reach := p.arm_sweep
	# A long side lock and a low jacket point also need a little
	# clearance when the arm folds across the ribs on the inhale.
	if _outfit == "fuji-kiseki" or _outfit == "narita-brian":
		reach = maxf(reach, .85 * recovery)
	if _outfit == "fuji-kiseki" and p.motion == Pose.Motion.GROUND:
		# Keep the jacket tip just outside the thigh as the last breath fades.
		reach = maxf(reach, .43 * (1 - smoothstep(.0, .18, gust)))
	if reach > .00001:
		_clear_swing(p, _raise, reach)
	if _relax and wind < .115 and p.mix < 1:
		_clear_swing(p, _relax, (1 - smoothstep(.0, .115, wind)) * (1 - p.mix))
	# A gesture can end early on a new interaction. Decay the clearance
	# even if its original target was unloaded by the campus detail pass.
	if jump_lift > 0 and _jump_fit:
		_clear_swing(p, _jump_fit, jump_lift)
	if _overhead > 0 and _overhead_fit:
		_clear_swing(p, _overhead_fit, _overhead)
	if _bound > 0 and _leap_fit:
		_clear_swing(p, _leap_fit, _bound)
	if _land_fit:
		# The opposite tie also needs clearance on the approach, before
		# the takeoff starts and before full airflow carries it back.
		if _outfit == "tm-opera-o" and wind > .52 and wind < .97:
			var lift := smoothstep(.52, .76, wind) * (1. - smoothstep(.78, .97, wind))
			const TIE := &"Sp_Ch_Ribbon1_R_00"
			if p.turns.has(TIE):
				p.turns[TIE] = Quaternion(Vector3.RIGHT, .145 * lift * (1. - p.mix)) * p.turns[TIE]
		var returning := p.motion == Pose.Motion.LEAP and p.progress > .72
		_landing = move_toward(_landing, 1.0 if returning else .0, (9.0 if returning else 1.8) * delta)
		if _landing > .0:
			_clear_swing(p, _land_fit, smoothstep(.0, 1., _landing))
	if _kick > 0 and _kick_fit:
		_clear_swing(p, _kick_fit, _kick)
	if _gesture:
		_gesture_room = move_toward(_gesture_room, p.gesture_sweep, delta * 12.0)
		if _gesture_room > .0:
			_clear_swing(p, _gesture, _gesture_room)


func _track_arms(p: Pose, delta: float, wind: float) -> void:
	# The backs of the sleeves meet the long locks twice, on loading and
	# on landing. The forward arm of a split jump passes the temple instead.
	# Release smoothly even if a dive takes over the airborne pose.
	var jump := p.motion == Pose.Motion.JUMP or p.motion == Pose.Motion.LEAP
	var lift := (1 - p.effort) * smoothstep(0, .28, p.mix) if jump else 0.0
	var rise := p.effort * smoothstep(0, .82, p.mix) if jump else 0.0
	var kick := smoothstep(0, .18, p.mix) if p.motion == Pose.Motion.KICK else 0.0
	jump_lift = maxf(lift, jump_lift - 16 * delta)
	var overhead := 0.0
	if jump:
		overhead = lift * smoothstep(.012, .159, p.progress) * (1 - smoothstep(.593, .755, p.progress))
	# A lock can lead the hand on the way up. Let it fall back more
	# slowly, after the elbow has cleared the shoulder.
	var rate := 13.0 if overhead > _overhead else 10.0
	_overhead = move_toward(_overhead, overhead, delta * rate)
	_bound = maxf(rise * (1 - smoothstep(.78, .96, wind)), _bound - 12 * delta)
	_kick = maxf(kick, _kick - 15 * delta)


# Apply the measured clearance after the dynamic knee and hem solves.
# Keep the rest of each chain free to follow the filtered airflow.
func _clear_swing(p: Pose, fit_points: Dictionary, amount: float,
		bands := Vector3.ZERO, tuck := .0) -> void:
	for root: StringName in fit_points:
		if not p.turns.has(root):
			continue
		var fit: Array = fit_points[root]
		var weight := amount
		if fit.size() > 2:
			weight *= lerpf(bands.dot(fit[2]), 1.0, tuck)
		if bands != Vector3.ZERO and root.begins_with("Sp_He_"):
			weight = maxf(weight, _pivot_room)
		p.turns[root] = (Quaternion.from_euler(fit[0] * weight) * p.turns[root]).normalized()
		if fit.size() > 1:
			p.offsets[root] = p.offsets.get(root, Vector3.ZERO) + fit[1] * (.001 * weight)


# Spread a low chest bow as the space between a thigh and the chest
# closes. Measure both legs in the frame of the knot. Keep its full length.
func _open_ties(p: Pose, delta: float, wind: float, first: bool) -> void:
	if not p.turns.has(&"Waist") or not p.turns.has(&"Thigh_L"):
		return
	var free := 1.0
	if p.motion in [Pose.Motion.SIT, Pose.Motion.EAT, Pose.Motion.READ, Pose.Motion.REST, Pose.Motion.SWIM]:
		free -= p.mix
	var chest: Quaternion = p.turns.Waist * p.turns.get(&"Spine", Quaternion.IDENTITY)
	chest *= p.turns.get(&"Chest", Quaternion.IDENTITY)
	var bend := 0.0
	for side: String in ["L", "R"]:
		var thigh := "Thigh_" + side
		var knee: Vector3 = p.rest["Knee_" + side] - p.rest[thigh]
		var leg: Vector3 = chest.inverse() * (p.turns.get(thigh, Quaternion.IDENTITY) * knee)
		bend = maxf(bend, atan2(leg.z, -leg.y))
	# Keep some room through the passing phase between high knees.
	var flow := smoothstep(.245, .65, wind * (1.0 - p.mix))
	var space := maxf(smoothstep(.27, 1.25, bend), flow) * free
	var rate := 10.0 if space > _tie_spread else 4.3
	# Loaded into a moving scene, use its pose as the initial condition.
	_tie_spread = move_toward(_tie_spread, space, rate * delta) if not first and delta > 0 else space
	if _tie_spread == 0.0:
		return
	var high := _outfit == "oguri-cap"
	var sweep := Vector3(-.022, -.09, .578) if high else Vector3(-.25, -.047, .723)
	var prefix := "Sp_Ch_Ribbon0_" if high else "Sp_Ch_Ribbon1_"
	for side: String in ["L", "R"]:
		var bone := StringName(prefix + side + "_00")
		if p.turns.has(bone):
			var tilt := sweep if side == "L" else Vector3(sweep.x, -sweep.y, -sweep.z)
			p.turns[bone] = Quaternion.from_euler(tilt * _tie_spread) * p.turns[bone]


# Measure the thigh in the fastening's frame, so that folding the torso
# over a high knee also lifts the front. Keep the back free to stream.
func _front_hem(p: Pose) -> void:
	var free := 1.0
	if p.motion in [Pose.Motion.SIT, Pose.Motion.EAT, Pose.Motion.REST, Pose.Motion.BIKE]:
		free -= p.mix
	if free <= 0 or not p.turns.has(&"Waist"):
		return
	var parent: Quaternion = p.turns.Waist
	var prefix := "Sp_Wa_Jacket0_F"
	var side_pitch := -.205
	if _outfit == "tamamo-cross":
		parent *= p.turns.get(&"Spine", Quaternion.IDENTITY)
		prefix = "Sp_Si_Jacket0_F"
		side_pitch = -.105
	for side: String in ["L", "R"]:
		var thigh := "Thigh_" + side
		if not p.turns.has(thigh):
			continue
		var sign_x := 1.0 if side == "L" else -1.0
		var axis := parent.inverse() * p.turns[thigh]
		var leg := axis * (p.rest["Knee_" + side] - p.rest[thigh])
		# Ignore the soft knee in the standing pose so a dismount
		# releases the panel all the way to its tailored length.
		var bend := atan2(leg.z, -leg.y)
		var amount := free * smoothstep(.185, .46, bend) * smoothstep(.015, 1.36, bend)
		if amount <= 0:
			continue
		for corner in [false, true]:
			var name := StringName(prefix + side + (side if corner else "") + "_00")
			if not p.turns.has(name):
				continue
			var pitch := side_pitch if corner else -.363
			var roll := .186 if corner else .133
			p.turns[name] = Quaternion.from_euler(Vector3(pitch, 0, sign_x * roll) * amount) * p.turns[name]
			p.gathers[name] = 1.0 - .296 * amount
