## Solve foot strikes and swing arcs in the same frame as the hip and
## floor probes. Landing can shift the stride clock on first contact.
extends RefCounted

const Curves := preload("res://game/main/animation/baked/motion_curves.tres")
const Outfit := preload("res://game/main/animation/outfits/outfit_motion.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const WALK_REACH := .35
const StrideState := preload("res://game/main/animation/stride/stride_state.gd")

var state: StrideState
var pose: Pose
var _outfit: Outfit
var _recovery := 0.0


func _init(clock: StrideState, skeleton: Pose, outfit: Outfit) -> void:
	state = clock
	pose = skeleton
	_outfit = outfit


func reset() -> void:
	_recovery = 0.0


# Half support in phase units. The heel unloads earlier as flight increases.
static func support(stride: float) -> float:
	return lerpf(.111, .076, smoothstep(3.15, 8.3, stride)) / stride


# Unfold into a specific touchdown pose during descent. Rephase only at
# impact so the loaded boot sweeps backward at actual ground speed while
# the arms, trunk and trailing leg are still recovering from the jump.
func land(delta: float) -> void:
	var amount := smoothstep(.46, .75, pose.progress) * smoothstep(.18, 2.0, state.speed)
	if amount <= 0.0:
		return
	var lead := 0.0 if pose.lateral >= 0 else .5
	var reach := state.stride / pose.size
	var contact := support(reach)
	var touch := lead - lerpf(.03, contact, state.run)
	if pose.resume_stride:
		if _recovery == 0:
			state.phase = fposmod(lead - minf(contact, .5 * delta * state.speed / state.stride), 1.0)
		_recovery += delta
		touch = state.phase
	for side: String in ["L", "R"]:
		var step := fposmod(touch + (.0 if side == "L" else .5), 1.0)
		# Keep the free knee travelling forward while the support knee
		# absorbs weight. Rejoin the regular clock before the next strike.
		if (side == "L") != (lead == 0):
			step += .043 * state.fast * (1.0 - smoothstep(0, .105, _recovery))
		else:
			var recoil := smoothstep(.034, .052, _recovery) * (1.0 - smoothstep(.052, .107, _recovery))
			step += .013 * state.fast * recoil
		var from := {}
		if amount < 1.0:
			for joint: String in ["Thigh_", "Knee_", "Ankle_", "Toe_"]:
				from[joint + side] = pose.turns[joint + side]
		var unweight := smoothstep(11, 19, state.speed) if (side == "L") == (lead == 0) else 0.0
		solve(side, fposmod(step, 1.0), reach, contact, 0, unweight)
		for name in from:
			pose.turns[name] = from[name].slerp(pose.turns[name], amount)


# Match the backwards support velocity at both ends of the walking swing.
# The adjacent virtual keys set the derivatives of the cubic interpolation.
static func _walk_swing(progress: float, stride: float) -> Vector3:
	var path := Curves.WALK
	var count := path.size() - 1
	var frame := clampf(progress, 0, 1) * count
	var i := mini(floori(frame), count - 1)
	var tangent := Vector3((2.0 * WALK_REACH - stride) / count, 0, 0)
	var before: Vector3 = path[i - 1] if i > 0 else path[1] - 2.0 * tangent
	var after: Vector3 = path[i + 2] if i + 1 < count else path[i] + 2.0 * tangent
	return path[i].cubic_interpolate(path[i + 1], before, after, frame - i)


func solve(side: String, step: float, stride: float, contact: float, stairs: float, landing := 0.0) -> void:
	var moving := state.moving
	var run := state.run
	var fast := state.fast
	var power := state.power
	var limb := 0 if side == "L" else 1
	var ankle := pose.rest[Pose.ANKLE[limb]]
	var t := step if step < .5 else step - 1.0
	var pitch := 0.0
	var toe_bend := 0.0
	var target := ankle
	var rocker := Vector3.ZERO
	if run < 1.0:
		var hold := WALK_REACH / stride
		var foot := Vector3(-t * stride, 0, .34 * smoothstep(.35, 1.0, t / hold) - .14 * smoothstep(.24, 1.0, -t / hold))
		if absf(t) > hold:
			foot = _walk_swing((step - hold) / (1.0 - 2.0 * hold), stride)
		pitch = foot.z * moving
		var heel := Vector3(0, -ankle.y, -.04 * pose.size)
		var shoe := Quaternion(Vector3.RIGHT, pitch)
		var rear := ankle + heel - shoe * heel
		toe_bend = maxf(0.0, pitch) * .55
		var front := pose.toe_anchor(side, ankle, shoe, toe_bend)
		# Keep the heel or forefoot anchored until the boot is clear.
		var roll := 1.0 if pitch > 0 else 0.0
		if absf(t) > hold:
			roll = smoothstep(-.14, .34, foot.z)
		var pivot := rear.lerp(front, roll)
		rocker = ankle - pivot
		target = pivot + Vector3(0, foot.y, foot.x) * pose.size * moving
	if run > 0.0:
		var angles := Curves.cycle(Curves.RUN, step).lerp(Curves.cycle(Curves.FAST, step), fast)
		angles = angles.lerp(Curves.cycle(Curves.POWER, step), power) * (PI / 180.0)
		# Keep the support leg compressed a little longer on the first
		# stride after a fast leap. The pelvis is still absorbing the
		# impact when a normal power stride would reach full extension.
		var compression := maxf(landing, .39 * fast * smoothstep(4.0, 14.0, -state.drive))
		compression = maxf(compression, .29 * run * maxf(0, -stairs))
		var yield_knee := compression * smoothstep(.04, .12, t) * (1.0 - smoothstep(.135, .245, t))
		angles.y += .35 * yield_knee
		angles.x += .23 * yield_knee
		# The pelvis already tips toward the next riser. Fold the heel
		# sooner under the raised knee to make room for that extra pitch.
		var tuck := power * maxf(stairs, 0) * smoothstep(1.06, 1.54, angles.x)
		angles.x -= .088 * tuck
		angles.y += .045 * tuck
		var relief := _outfit.knee_clearance(angles.x, power)
		angles.x -= relief.x
		var thigh := pose.rest[Pose.THIGH[limb]]
		var knee := pose.rest[Pose.KNEE[limb]]
		var hip := pose.rest.Hip + pose.shift + pose.turns.Hip * (thigh - pose.rest.Hip)
		var swing := hip + Vector3(0, -cos(angles.x), sin(angles.x)) * thigh.distance_to(knee)
		swing.x += (-1.0 if side == "L" else 1.0) * relief.y * pose.size
		var shin := angles.x - angles.y
		swing += Vector3(0, -cos(shin), sin(shin)) * knee.distance_to(ankle)
		var boot := Quaternion(Vector3.RIGHT, angles.z)
		var bend := maxf(0.0, angles.z) * (1.0 - smoothstep(contact, contact + .11, absf(t))) * .64
		var plant := pose.toe_anchor(side, ankle, boot, bend)
		toe_bend = lerpf(toe_bend, bend, run)
		# Continue the support velocity into flight, smoothly reducing
		# it over a fixed distance. The two blend envelopes have zero end slopes.
		var distance := maxf(absf(t) - contact, 0.0)
		var width := .042 / stride
		var sweep := minf(absf(t), contact) + width * tanh(distance / width)
		plant.z -= signf(t) * pose.size * stride * sweep
		swing.y = maxf(swing.y, plant.y + .015 * pose.size)
		var free := smoothstep(0, .048, distance)
		var recovery_point := plant.lerp(swing, free)
		recovery_point.z = lerpf(plant.z, swing.z, smoothstep(0, .062, distance))
		target = target.lerp(recovery_point, run)
		pitch = lerpf(pitch, angles.z, run)
	var level := Quaternion.IDENTITY
	if state.surface:
		var flight_goal := target
		var running := smoothstep(2.05, 5.5, state.speed)
		var swing := smoothstep(.19, .5, step) * (1.0 - smoothstep(.64, .86, step))
		var lift := .047 if stairs > 0 else .03
		# Extra clearance at the first nosing, before grade has built up.
		var edge := .038 * smoothstep(0, .19, stairs) * (1.0 - smoothstep(.36, .74, stairs))
		# Move over the nosing first. Lower the leading foot on descent,
		# keeping the rear knee folded over the previous tread.
		var inset := .053 * swing * pose.size * maxf(0.0, stairs)
		target.z -= inset
		var surface := state.surface.support(side, target, pose.size, swing)
		var ramp := smoothstep(.0, .05, surface.normal.slide(Vector3.UP).length())
		level = Quaternion(Vector3.UP, surface.normal)
		# Keep the signed distance from the sole plane after rotating the
		# boot. The extra stair clearance applies only on separate levels.
		# Pivot about the loaded pad as the heel rolls through. Undo
		# the riser inset along the ramp, preserving normal distance.
		var correction := (rocker - level * rocker) * (1.0 - run)
		correction.z += inset * ramp
		correction.y = 0.0
		target += correction
		target.y = (target.y + surface.d - surface.normal.dot(correction)) / surface.normal.y
		target.y += pose.size * (lift * absf(stairs) + edge) * swing * (1.0 - ramp)
		pitch -= .21 * stairs * swing * (1.0 - ramp)
		toe_bend += .12 * swing * absf(stairs) * (1.0 - ramp)
		if state.surface.weight > 0:
			# A hard reach clamp maps centimetres of tread rise to a large
			# knee velocity near full extension. Ease through this zone.
			var thigh := pose.rest[Pose.THIGH[limb]]
			var knee := pose.rest[Pose.KNEE[limb]]
			var origin := pose.rest.Hip + pose.shift + pose.turns.Hip * (thigh - pose.rest.Hip)
			var span := thigh.distance_to(knee) + knee.distance_to(ankle)
			var gap := (span - origin.distance_to(target)) / pose.size
			var shorten := .5 * (sqrt(gap * gap + .0025) - gap)
			target += target.direction_to(origin) * (shorten * pose.size * state.surface.weight * (1.0 - ramp))
		# At a run, keep the recovery arc relative to the pelvis.
		# Lifting a folded heel onto a different tread can take it
		# above the hip, reversing the knee's bend plane.
		if running > 0:
			var rise := .043 * smoothstep(.005, .51, stairs) * swing * smoothstep(.53, .79, step) * pose.size
			flight_goal.y += rise
			target = target.lerp(flight_goal, running)
			level = level.slerp(Quaternion.IDENTITY, running)
			var foot := level * Quaternion(Vector3.RIGHT, pitch)
			var hinge: Vector3 = pose.rest[Pose.TOE[limb]]
			var toe := foot * Quaternion(Vector3.LEFT, toe_bend)
			state.surface.clear_pad(target + foot * Vector3(0, -ankle.y, -.04 * pose.size))
			state.surface.clear_pad(target + foot * (hinge-ankle) + toe * Vector3(0, -hinge.y, .045 * pose.size))
			# On a narrow lip the pitched toe or instep can remain above
			# the coping after the smaller stance pads have cleared it.
			if state.speed > 10.5 and absf(stairs) < .15:
				state.surface.clear_edge(target + foot * Vector3(0, -ankle.y, -.077 * pose.size))
				state.surface.clear_edge(target + foot * Vector3(0, -ankle.y, 0))
				var pivot := target + foot * (hinge-ankle)
				state.surface.clear_edge(pivot + toe * Vector3(0, -hinge.y, .015 * pose.size))
				state.surface.clear_edge(pivot + toe * Vector3(0, -hinge.y, .088 * pose.size))
	pose.leg(side, target, level * Quaternion(Vector3.RIGHT, pitch))
	pose.turns[Pose.TOE[limb]] = Quaternion(Vector3.LEFT, toe_bend)
