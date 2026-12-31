## Cosmetic race states. This object never writes the server snapshot.
extends RefCounted

const Acting := preload("res://game/main/racing/runners/race_acting.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const StridePose := Gait.StridePose
const SETTLE := .62

var acting: Acting
var waiting := false
var runout := 0.0
var speed := 0.0
var _launch := INF
var _gather := 1.0
var _push_distance := 0.0
var _elapsed := 0.0
var _finish_speed := -1.0
var _duration := 0.0
var _gate_pose := _set_pose
var _accent := Callable()


func set_gate(identity := -1, neighbour := 0.0) -> void:
	acting = Acting.new(identity, neighbour) if identity >= 0 else null
	_accent = acting.apply if acting else Callable()
	_gather = 1.0
	waiting = true
	_elapsed = 0.0
	_finish_speed = -1.0
	runout = 0.0
	speed = 0.0
	_push_distance = 0.0
	_launch = 0.0


# Blend down from standing after a practice restart.
func gather() -> void:
	_gather = 0.0


func release(resuming: bool) -> void:
	waiting = false
	_launch = INF if resuming else 0.0


# Integrate v0 (1 - 3u² + 2u³) analytically so the final position is
# independent of the renderer's frame rate. The race order is already final.
func coast(delta: float, recorded: float, finished: bool) -> float:
	if not finished:
		_finish_speed = -1.0
		_elapsed = 0.0
		runout = 0.0
		speed = recorded
		return speed
	if _finish_speed < 0:
		_finish_speed = speed if speed > .01 else maxf(0, recorded)
		_duration = clampf(_finish_speed / 5.6, 1.25, 4.75)
		_launch = INF
	_elapsed += delta
	var u := minf(1.0, _elapsed / _duration)
	speed = _finish_speed * (1 - smoothstep(0, 1, u))
	runout = _duration * _finish_speed * (u - u*u*u + .5*u*u*u*u)
	return speed


func remaining() -> float:
	if _finish_speed < 0:
		return clampf(speed / 5.6, 1.25, 4.75)
	return maxf(0.0, _duration - _elapsed)


func animate(gait: Gait, delta: float, pace: float, turn: float, from_gate: float, climb_rate := 0.0) -> void:
	# A released gate can wait for the first input or the runner's reaction.
	# Preserve the whole spring until the runner actually starts moving.
	if not waiting and (_launch > 0.0 or pace > .01 or from_gate > .0001):
		# Estimate time already spent launching from the first sample
		# (distance = final speed * time / 2), bounded to one extra 60 Hz
		# pose. A late first packet must not skip the set-to-stride blend.
		if _launch == 0.0 and pace > .01:
			_launch = clampf(2.0 * from_gate / pace, delta, delta + 1.0 / 60.0)
		else:
			_launch += delta
		# Use the displayed distance, including fractional network frames.
		_push_distance = from_gate
	if waiting:
		_gather = minf(1.0, _gather + delta * 2.0)
	var set_weight := smoothstep(0, 1, _gather) * (1.0 - smoothstep(.035, SETTLE, _launch))
	# A short practice launch can reach full cadence before the
	# regular gate clock. Let the trunk rise as the stride lengthens.
	var drive := (1.0 - smoothstep(.48, 1.30, maxf(_launch, pace / 8.5))) * smoothstep(.2, 2.3, pace)
	if delta == 0 and is_inf(_launch):
		gait.speed = pace
	if acting:
		acting.advance(delta, from_gate, pace, waiting, set_weight, _finish_speed >= 0, _elapsed, _duration, turn, drive)
	gait.update(delta, pace, _gate_pose, set_weight, turn, climb_rate, drive, _finish_speed >= 0, _accent)


func _set_pose(p: Pose) -> void:
	var t := clampf(_launch / SETTLE, 0, 1)
	var spring := smoothstep(.02, .66, t)
	var breath := sin(p.clock * 3.7 + (TAU * acting.phase if acting else 0.0))
	# The first drive comes from the chest before the hips rise. Keep
	# the forefeet on their existing distance-based release curves.
	var punch := sin(PI * smoothstep(.0, .72, t))
	var lean := .72 + .17 * sin(PI * t) + .021 * breath + .041 * punch
	var coil := .14 - .28 * spring
	p.motion = Pose.Motion.SET
	p.progress = t
	p.effort = spring
	p.shift = Vector3(.033 - .044 * spring, -.183 + .107 * spring + .004 * breath, .077 + .054 * spring) * p.size
	if acting:
		p.shift.x += .018 * acting.shift * p.size
		coil += .04 * acting.shift
	p.turns.Hip = Quaternion.from_euler(Vector3(.28 * lean, coil, .028))
	p.turns.Waist = Quaternion.from_euler(Vector3(.29 * lean, -.7 * coil, -.021))
	p.turns.Spine = Quaternion.from_euler(Vector3(.26 * lean, -.72 * coil, -.01))
	p.turns.Chest = Quaternion.from_euler(Vector3(.17 * lean, -.77 * coil, 0))
	p.turns.Neck = Quaternion.from_euler(Vector3(-.57 * lean, .69 * coil, 0))
	var poise := p.style.poise * (1. - spring)
	p.turns.Head = Quaternion.from_euler(Vector3(-.32 * lean - .031 * poise, .44 * coil, .008 * breath))
	for i in 2:
		var side: String = StridePose.SIDES[i]
		var s := 1.0 if i == 0 else -1.0
		var swing := s * (.73 - 1.51 * spring - .061 * punch) - .31
		p.turns[StridePose.SHOULDER[i]] = Quaternion.from_euler(Vector3(.02 - .003 * breath, .17 * s * swing, s * (.085 - .006 * breath + .014 * punch)))
		var upper := Quaternion(Vector3.RIGHT, swing) * Quaternion(Vector3.BACK, -s * 1.17)
		var lower := Quaternion(Vector3.RIGHT, swing - 1.49 - .19 * s) * Quaternion(Vector3.BACK, -s * 1.46)
		p.turns[StridePose.ARM[i]] = Quaternion(Vector3.BACK, s * (.379 + 1.25 * p.sleeve_room + .048 * (1 - spring))) * upper
		p.turns[StridePose.ELBOW[i]] = upper.inverse() * lower
		p.turns[StridePose.WRIST[i]] = Quaternion(Vector3.RIGHT, -.14 * s)
		p.fingers(side, s, .80 + .12 * spring + .036 * breath + .062 * p.style.energy * (1. - spring))
		p.turns[StridePose.THUMB_01[i]] = Quaternion(Vector3.BACK, -.31 * s)
		p.turns[StridePose.THUMB_02[i]] = Quaternion.from_euler(Vector3(0, .24, .12) * s)
	p.sculpt(&"set", t)
	var lift := smoothstep(.055, .79, t)
	for i in 2:
		var side: String = StridePose.SIDES[i]
		var front := i == 0
		var pitch := (.08 + .36 * lift) if front else .53 + .27 * lift
		var stride := .205 - .26 * spring if front else -.28 + .46 * spring
		var height := .01 + .064 * lift if front else .099 + .21 * lift
		var offset := Vector3(.024 if front else -.022, height, stride)
		p.leg(side, p.rest[Pose.ANKLE[i]] + offset * p.size,
				Quaternion(Vector3.RIGHT, pitch), .19 if front else -.24)
		p.turns[Pose.TOE[i]] = Quaternion(Vector3.LEFT, pitch * (.85 - .66 * lift))
		# Unload the rear toe first. The other stays on its mark as the
		# body crosses the start line, then rolls off through the forefoot.
		var release_at := smoothstep(.40, .55, t) if front else smoothstep(.045, .26, t)
		release_at = maxf(release_at, smoothstep(.30, .44, _push_distance / p.size))
		var mark := .197 if front else -.325
		p.toe_pins[side] = Vector4(offset.x * p.size, 0, mark * p.size - _push_distance, (1 - release_at) * smoothstep(.0, 1.0, _gather))
