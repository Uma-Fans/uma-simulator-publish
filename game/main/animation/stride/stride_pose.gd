## Sample the torso, arms and follow-through at the current stride phase.
## Solve both feet before applying upper-body recovery and Blender edits.
extends RefCounted

const StepTurn := preload("res://game/main/animation/stride/step_turn.gd")
const Curves := preload("res://game/main/animation/baked/motion_curves.tres")
const Edits := preload("res://game/main/animation/baked/stride_edits.tres")
const Outfit := preload("res://game/main/animation/outfits/outfit_motion.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const StrideState := preload("res://game/main/animation/stride/stride_state.gd")
const LegMotion := preload("res://game/main/animation/stride/leg_motion.gd")
const SIDES := ["L", "R"]
const SHOULDER := [&"Shoulder_L", &"Shoulder_R"]
const ARM := [&"Arm_L", &"Arm_R"]
const ELBOW := [&"Elbow_L", &"Elbow_R"]
const WRIST := [&"Wrist_L", &"Wrist_R"]
const THUMB_01 := [&"Thumb_01_L", &"Thumb_01_R"]
const THUMB_02 := [&"Thumb_02_L", &"Thumb_02_R"]
const TAIL := [&"Sp_Hi_Tail0_B_00", &"Sp_Hi_Tail0_B_01", &"Sp_Hi_Tail0_B_02", &"Sp_Hi_Tail0_B_03", &"Sp_Hi_Tail0_B_04"]
const EARS := [[&"Ear_01_L", &"Ear_02_L", &"Ear_03_L"], [&"Ear_01_R", &"Ear_02_R", &"Ear_03_R"]]
const BREATH_PERIOD := 2.8

var state: StrideState
var pose: Pose
var _outfit: Outfit
var _legs: LegMotion


func _init(clock: StrideState, skeleton: Pose, outfit: Outfit, legs: LegMotion) -> void:
	state = clock
	pose = skeleton
	_outfit = outfit
	_legs = legs


func sample(start_drive: float, weight: float, turn: StepTurn, apply_edits: bool) -> void:
	var run := state.run
	var fast := state.fast
	var power := state.power
	var moving := state.moving
	var stride := state.stride
	var beat := TAU * state.phase
	var sway := cos(beat) * moving
	var drive := sin(beat) * moving
	var breath := Curves.sample(Curves.BREATH, fposmod(pose.clock / BREATH_PERIOD, 1.0))
	var reach := stride / pose.size
	var contact := LegMotion.support(reach)
	var y := -.009 - .074 * drive * drive + (.005 - .004 * moving) * (breath.x - .5)
	if run > 0.0:
		y = lerpf(y, _bounce(contact, stride / state.speed, fast, power), run)
	var brace := maxf(-state.drive / 15.0, 0.0) * moving
	var bank := state.bank * run
	var stairs := clampf(state.grade * 1.7, -1.0, 1.0) * moving
	if state.surface:
		# Ramp compression is for the walking IK. At full stride a steep
		# bevel under the probe must not force the support knee to fold.
		y -= .19 * state.surface.incline * (1.0 - smoothstep(10.5, 16.0, state.speed))
	# At pace the knee absorbs the drop during support. Don't carry
	# a walking crouch into the nearly straight trailing leg.
	var grade_load := .039 * absf(stairs) + .099 * maxf(0, -stairs)
	y -= grade_load * (1.0 - .85 * run) + .061 * start_drive
	var loaded := 1.0 - .83 * smoothstep(.01, .104, absf(fposmod(state.phase + .25, .5) - .25)) * fast
	pose.shift = Vector3(lerpf(.028, .008, run) * sway - .30 * bank, y - .034 * brace * loaded, 0) * pose.size
	# Keep both pads fixed by applying weight transfer before the leg solve.
	var exhale := 0.0
	if state.recovery > 0:
		exhale = .5 - .5 * cos(TAU * (state.cool_time * 1.06 - .063 * state.cool_time * state.cool_time))
	pose.shift.y -= (.008 + .014 * exhale) * state.recovery * pose.size
	var still := smoothstep(0, 1, state.still) * (1.0 - moving)
	var load_side := 0.0
	if still > 0:
		load_side = .82 * sin(pose.clock * 1.32) + .18 * sin(pose.clock * 2.73)
		# Shift before solving the feet. Keep both sides of the sway.
		var bias := pose.style.balance * (1.0 - state.attention) * (1.0 - state.recovery)
		load_side += .26 * bias * (1.0 - absf(load_side))
	pose.shift.x += still * .019 * load_side * pose.size
	var twist := drive * (.085 + .035 * run + .035 * fast + .025 * power)
	var lean := moving * .07 + .17 * run + .22 * fast + .37 * power
	lean += (.015 * state.drive - .28 * brace * brace) * moving
	lean += .009 * power * maxf(state.drive, 0.0)
	lean += (.21 - .108 * power) * maxf(0, stairs) + .043 * minf(0, stairs) + start_drive * .48
	var roll := .041 * sway + .25 * bank - .022 * still * load_side
	lean += (.069 + .086 * exhale) * state.recovery
	pose.turns.Hip = Quaternion.from_euler(Vector3(.31 * lean, twist, roll))
	pose.turns.Waist = Quaternion.from_euler(Vector3(.32 * lean, -.65 * twist, -.035 * sway + .28 * bank))
	pose.turns.Spine = Quaternion.from_euler(Vector3(.22 * lean, -.75 * twist, .24 * bank))
	pose.turns.Chest = Quaternion.from_euler(Vector3(.15 * lean + .025 * (breath.x - .5), -.65 * twist, .23 * bank))
	var torso := pose.turns.Hip * pose.turns.Waist * pose.turns.Spine * pose.turns.Chest
	# Look one tread ahead, especially on descent. Share the adjustment
	# between neck and eyes instead of pitching the pelvis into the step.
	var scan := (.047 * maxf(stairs, 0) + .113 * maxf(-stairs, 0)) * (1.0 - run)
	var gaze := Quaternion.from_euler(Vector3(.12 * lean + scan, 0, .22 * bank))
	if scan > 0:
		pose.attend(0, -.37, scan * 6.0)
	var correction := torso.inverse() * gaze
	pose.turns.Neck = Quaternion.IDENTITY.slerp(correction, .62)
	pose.turns.Head = pose.turns.Neck.inverse() * correction
	for side: String in SIDES:
		var sign_x := 1.0 if side == "L" else -1.0
		var step := state.phase if side == "L" else fposmod(state.phase + .5, 1.0)
		_legs.solve(side, step, reach, contact, stairs)
		_arm(side, sign_x, step, moving, run, fast, power, stairs, start_drive)
	# A forward punch during a hard pull at full cadence has to
	# rise above the flounce as the knee drives it up.
	var punch := .142 * smoothstep(10.5, 14, state.speed) * smoothstep(4.5, 7.0, state.drive)
	if punch > 0:
		for limb in 2:
			var s := 1.0 if limb == 0 else -1.0
			var upper: Quaternion = pose.turns[ARM[limb]]
			var lower: Quaternion = upper * pose.turns[ELBOW[limb]]
			var hand: Vector3 = (upper * Vector3.RIGHT + lower * Vector3.RIGHT) * s
			var parent: Quaternion = torso * pose.turns[SHOULDER[limb]]
			var forward := smoothstep(-.36, .3, (parent * hand).z)
			pose.turns[ARM[limb]] = Quaternion(Vector3.LEFT, punch * forward) * upper
	if state.surface:
		pose.shift.y += state.surface.height(run)
	_follow(beat, moving, run, fast, power)
	if still > 0.0:
		_rest(still, load_side, breath.x)
	if state.recovery > 0:
		_recover(exhale)
	turn.sample(pose, state.speed, _outfit.cuff_load)
	_outfit.fit(1.0, run, fast, power)
	_outfit.hang((1.0 - moving) * (1.0 - smoothstep(0, .154, weight)))
	if apply_edits:
		# Use the authoring speeds here. The underlying jog already starts
		# blending at 5.5 m/s, but the second sculpt is keyed at 6 m/s.
		var campus := smoothstep(6.0, 10.5, state.speed)
		_sculpt(0, moving * (1.0 - run))
		_sculpt(1, run * (1.0 - campus))
		_sculpt(2, campus * (1.0 - power))
		_sculpt(3, power)
	# Let the shoulders lead through the sustained pull. A constant
	# speed returns to the same measured power stride as race playback.
	if power > 0 and state.drive > 0:
		pose.sculpt(&"rush", state.phase, power * smoothstep(.5, 5.0, state.drive))
	if stairs != 0.0:
		pose.sculpt(&"ascent" if stairs > 0 else &"descent", state.phase, absf(stairs))
	if start_drive > 0:
		pose.sculpt(&"launch", state.phase, start_drive)


func _recover(exhale: float) -> void:
	var lift := state.recovery * (1.0 - exhale)
	pose.turns.Chest *= Quaternion(Vector3.LEFT, .064 * lift)
	pose.turns.Neck *= Quaternion(Vector3.RIGHT, .097 * state.recovery)
	pose.turns.Head *= Quaternion(Vector3.RIGHT, .048 * exhale * state.recovery)
	for side: String in SIDES:
		var s := 1.0 if side == "L" else -1.0
		# Shrug on the inhale. Let the humerus hang from the moving
		# shoulder and the bent forearm fall just ahead of the side seam.
		var shrug := Quaternion(Vector3.BACK, .126 * s * lift)
		pose.turns["Shoulder_" + side] *= shrug
		var hang := Quaternion(Vector3.LEFT, (.065 + .103 * exhale) * state.recovery * _outfit.recovery_pitch())
		var room := Quaternion(Vector3.BACK, s * _outfit.recovery_room() * state.recovery)
		pose.turns["Arm_" + side] = shrug.inverse() * room * hang * pose.turns["Arm_" + side]
		var arm: Quaternion = pose.turns["Arm_" + side]
		var drop := (.315 - .076 * s + .158 * exhale) * state.recovery
		var fold := Quaternion.from_euler(Vector3(-drop, -.42 * s * drop, -.147 * s * drop))
		pose.turns["Elbow_" + side] = arm.inverse() * fold * arm * pose.turns["Elbow_" + side]
		pose.turns["Wrist_" + side] *= Quaternion(Vector3.UP, -.081 * s * state.recovery)
		pose.turns["Ear_01_" + side] *= Quaternion.from_euler(Vector3(-.22 * state.recovery, 0, -.087 * s * state.recovery))
		pose.turns["Ear_03_" + side] *= Quaternion(Vector3.LEFT, .078 * exhale * state.recovery)


# Separate clocks for respiration, attention and a quick delayed ear
# flick. No random draws or animation time jumps at standstill.
func _rest(weight: float, load_side: float, breath: float) -> void:
	var time := fposmod(state.idle_time, 9.2)
	var side := 1.0 if time < 5.25 else -1.0
	var t := time if side > 0 else time - 4.17
	var glance := smoothstep(1.55, 2.13, t) * (1.0 - smoothstep(2.64, 3.39, t)) * (1.0 - state.attention)
	var look := side * glance * weight
	# Let the ribs rise before the clavicles and settle onto the loaded
	# side. Fade the quiet details under turns, greetings and recovery.
	var quiet := weight * (1.0 - state.attention) * (1.0 - state.recovery)
	# The quiet rib cycle is independent of the base stride clock.
	var inhale := TAU * pose.clock / pose.style.breath_period
	var ribs := -.5 * quiet * cos(inhale)
	var settle := quiet * sin(pose.clock * 1.32 - .48 + .22 * pose.style.balance)
	pose.turns.Chest *= Quaternion.from_euler(Vector3(-.052 * ribs, .009 * settle, -.007 * settle))
	pose.turns.Waist *= Quaternion(Vector3.BACK, .015 * load_side * weight)
	pose.turns.Spine *= Quaternion.from_euler(Vector3(.008 * weight * (breath - .5), .033 * look, .009 * settle))
	pose.turns.Neck *= Quaternion.from_euler(Vector3(.042 * glance * weight + .035 * ribs, .13 * look, -.029 * look))
	pose.turns.Head *= Quaternion.from_euler(Vector3(-.028 * glance * weight, .103 * look, -.017 * look))
	for suffix: String in ["L", "R"]:
		var s := 1.0 if suffix == "L" else -1.0
		var shrug := quiet * (-.011 * cos(inhale - .12) - .004 * s * load_side)
		pose.turns["Shoulder_" + suffix] *= Quaternion(Vector3.BACK, s * (.024 * weight * (breath - .5) + shrug))
		# Counter the clavicle rotation so a relaxed hand clears the
		# flared hem even when the shoulder on that side drops.
		var room := .008 * weight * (breath - .5) + .041 * quiet - shrug
		pose.turns["Arm_" + suffix] = Quaternion(Vector3.BACK, s * room) * pose.turns["Arm_" + suffix]
		pose.turns["Wrist_" + suffix] *= Quaternion(Vector3.UP, .058 * s * weight * load_side)
		# The supporting side holds slightly more tone. Relax the index
		# first, keeping the little finger curled against the palm.
		var squeeze := .034 * ribs + .021 * s * settle
		pose.turns["Index_02_" + suffix] *= Quaternion(Vector3.BACK, s * (.054 * quiet - squeeze))
		pose.turns["Ring_02_" + suffix] *= Quaternion(Vector3.BACK, -s * (.038 * quiet + squeeze))
		pose.turns["Pinky_02_" + suffix] *= Quaternion(Vector3.BACK, -s * (.088 * quiet + squeeze))
		pose.turns["Thumb_01_" + suffix] *= Quaternion(Vector3.UP, s * squeeze)
		for i in 3:
			var delayed := t - .032 * i - (.0 if s == side else .16)
			var flick := sin(TAU * smoothstep(1.36, 1.84, delayed)) * (1.0 - state.attention)
			var bend := weight * ((.043 + .031 * i) * flick + .052 * glance)
			bend += quiet * (.019 * sin(1.79 * pose.clock - .27 * i + .81 * s) + .03 * pose.style.energy)
			pose.turns["Ear_0%d_%s" % [i + 1, suffix]] *= Quaternion.from_euler(Vector3(bend, 0, s * .51 * bend))
	for i in 5:
		var wave := sin(pose.clock * 1.54 - .62 * i)
		# Delay the response from the root to the tip as weight shifts.
		var sweep := (.018 + .007 * pose.style.energy) * sin(1.32 * pose.clock - .34 * i - .45) * quiet
		pose.turns["Sp_Hi_Tail0_B_%02d" % i] *= Quaternion(Vector3.BACK, .029 * weight * wave + sweep)
	var lead := smoothstep(1.385, 1.49, t) * (1.0 - smoothstep(2.58, 2.74, t)) * (1.0 - state.attention)
	pose.attend(side * (.98 * lead - .26 * glance), -.13 * glance, weight)
	pose.sculpt(&"idle", time / 9.2, weight * (1.0 - state.attention))


# Time measured from toe-off. Ballistic arc and stance parabola share
# both height and vertical velocity at the two contact boundaries.
func _bounce(contact: float, period: float, fast: float, power: float) -> float:
	var t := fposmod(state.phase + .25, .5) - .25
	var flight := (.5 - 2.0 * contact) * period
	var gravity := lerpf(9.81, 19.5, fast * .72 + power * .28) / pose.size
	var start := -.044 + .012 * fast + .011 * power
	if absf(t) < contact:
		return start + .25 * gravity * flight * period * (t * t / contact - contact)
	var air := (absf(t) - contact) * period
	return start + .5 * gravity * air * (flight - air)


func _arm(side: String, sign_x: float, step: float, moving: float, run: float, fast: float, power: float,
		stairs: float, start_drive: float) -> void:
	var limb := 0 if side == "L" else 1
	var pump := Curves.cycle(Curves.ARM, step)
	# At +1/4 cycle this foot is behind the hips. Its hand is in front.
	var pendulum := sin(TAU * step)
	var punch := lerpf(.24 * pendulum * moving, -pump.x, run)
	var lift := .04 * run + .06 * punch
	pose.turns[SHOULDER[limb]] = Quaternion.from_euler(Vector3(0, -sign_x * punch * .19, sign_x * lift))
	var swing := .05 + moving * lerpf(-.36 * pendulum, pump.x * (.72 + .21 * fast + .12 * power) - .27 * power - .18 * fast, run)
	var flex := lerpf(.20 + .08 * moving, pump.y + .055, run)
	# The advancing elbow leads the hand up. On the descent the elbow
	# stays softer and slightly ahead of the hip to balance the drop.
	if stairs != 0.0 and run < 1.0:
		var climb := maxf(stairs, 0.0) * (1.0 - run)
		var drop := maxf(-stairs, 0.0) * (1.0 - run)
		swing -= .033 * climb * pendulum
		flex += climb * (.064 + .061 * pendulum) + drop * (.048 + .037 * cos(TAU * step))
	var inward := Quaternion(Vector3.UP, -sign_x * pump.z * run)
	var upper := inward * Quaternion(Vector3.RIGHT, swing) * Quaternion(Vector3.BACK, -sign_x * 1.28)
	# Open the forearm at walking pace so cuffs can clear the hem with a low elbow.
	var lower := inward * Quaternion(Vector3.RIGHT, swing - flex) * Quaternion(Vector3.BACK, -sign_x * (1.06 + .37 * run))
	# Open a little room when the returning hand passes the raised thigh.
	# Taper back to the compact elbow position before the rear extreme.
	var pass_by := .5 + .5 * cos(TAU * (step - .54))
	var space := lerpf(lerpf(.09, .115, run), .035, fast)
	space = lerpf(space, .235 * pass_by * pass_by, power)
	space += .175 * absf(stairs) + .184 * start_drive
	space += (.095 + .165 * power) * smoothstep(.25, 4.5, state.strain) * moving
	# The downhill arm passes the lifted hem while banking. Widen its
	# arc, keeping the opposite elbow compact.
	space += .84 * maxf(0.0, -sign_x * state.bank) * run + .26 * absf(state.bank) * run
	space += .034 * 4.0 * power * (1.0 - power)
	pose.turns[ARM[limb]] = _outfit.arm_offset(sign_x, space, run, fast, pass_by * pass_by) * upper
	pose.turns[ELBOW[limb]] = upper.inverse() * lower
	pose.turns[WRIST[limb]] = Quaternion(Vector3.RIGHT, .10 * run * cos(TAU * step))
	# The resting elbow sits just behind the ribs with the hand in front
	# of the side seam. Rotate the forearm separately from the upper arm.
	var relax := 1 - smoothstep(.0, 1.6, state.speed)
	if relax > 0:
		var angles := _outfit.resting_arm()
		var rest := Quaternion(Vector3.LEFT, angles.z) * Quaternion(Vector3.BACK, sign_x * (angles.x - PI * .5))
		var sleeve := Quaternion(Vector3.LEFT, angles.w) * Quaternion(Vector3.BACK, sign_x * (angles.y - PI * .5))
		var palm := Quaternion.from_euler(Vector3(.215, .22 * sign_x, (.148 + _outfit.palm_rest) * sign_x))
		# The moving cuff travels around the hem, not through its chord.
		var clearance := .155 * 4 * relax * moving + .087 * relax * (1 - smoothstep(.0, 1, state.still))
		# Give the low hand a little lead over the first knee after a pivot.
		clearance += .104 * relax * smoothstep(.0, 1.9, state.drive) * _outfit.cuff_load
		var carry := Quaternion(Vector3.BACK, sign_x * clearance)
		pose.turns[ARM[limb]] = carry * pose.turns[ARM[limb]].slerp(rest, relax)
		pose.turns[ELBOW[limb]] = pose.turns[ELBOW[limb]].slerp(rest.inverse() * sleeve, relax)
		pose.turns[WRIST[limb]] = pose.turns[WRIST[limb]].slerp(palm, relax)
		pose.turns[THUMB_01[limb]] = Quaternion(Vector3.UP, -.27 * sign_x * relax)
		pose.turns[THUMB_02[limb]] = Quaternion(Vector3.BACK, -.18 * sign_x * relax)
	# Close the fingertips a little more in full flight. The fist
	# passes the rising hem twice, including on the return swing.
	var flight := smoothstep(17.0, 21.0, state.speed)
	var grip := .114 * flight
	pose.fingers(side, sign_x, .21 + .84 * run + .028 * relax + grip)
	if flight > 0:
		# Keep the little finger tucked past the hem, let the index
		# release slightly under the thumb on the forward swing.
		var keys := Pose.LEFT_FINGERS if side == "L" else Pose.RIGHT_FINGERS
		var slack := .17 + .035 * sign_x * sin(state.phase * TAU)
		pose.turns[keys[2]] *= Quaternion(Vector3.BACK, sign_x * flight * slack)
		pose.turns[keys[5]] *= Quaternion(Vector3.BACK, sign_x * flight * .09)
	# The thumb already points outwards in rest space. Fold the root
	# across the palm, then turn the pad towards the index knuckle.
	if run > 0:
		pose.turns[THUMB_01[limb]] = Quaternion(Vector3.BACK, -.26 * sign_x * run)
		pose.turns[THUMB_02[limb]] = Quaternion.from_euler(Vector3(0, .24, .56) * sign_x * run)


func _follow(beat: float, moving: float, run: float, fast: float, power: float) -> void:
	var wind := .15 * moving + .38 * run + .25 * fast + .22 * power
	var trail := -.12 * sin(beat) * moving - .55 * state.bank * run
	pose.turns.Tail_Ctrl = Quaternion.from_euler(Vector3(.9 * wind, trail, .06 * sin(pose.clock * 2.1)))
	for i in 5:
		var wave := beat * 2 - .82 * i
		pose.turns[TAIL[i]] = Quaternion.from_euler(Vector3(
				wind * (.043 + (.042 + .019 * i) * sin(wave)), .064 * wind * sin(.5 * wave), 0))
	for ear in 2:
		var offset := 1.0 if ear == 0 else -1.0
		for i in 3:
			var pin := .53 * wind + .14 * fast + .24 * power if i == 0 else .16 * wind
			var angle := -pin + .02 * sin(pose.clock * 3 + offset)
			angle += wind * (.025 + .019 * i) * sin(beat * 2 - .6 * i + .18 * offset)
			pose.turns[EARS[ear][i]] = Quaternion(Vector3.RIGHT, angle)
	_outfit.follow(beat, moving, run, wind, state.bank * run)


# The Blender clips store residual rotations in rest axes, so the underlying
# analytic contact and the character's own proportions remain authoritative.
func _sculpt(index: int, amount: float) -> void:
	if amount <= 0.0:
		return
	var clip: Dictionary = Edits.CLIPS[index]
	# All bones in an authored cycle share a time coordinate. Reuse
	# its cubic stencil until a track with a different length appears.
	var count := 0
	var key := 0
	var next := 0
	var previous := 0
	var following := 0
	var fraction := 0.0
	for bone in clip:
		if not pose.turns.has(bone):
			continue
		var track: Array = clip[bone]
		if track.size() != count:
			count = track.size()
			var frame := state.phase * count
			key = floori(frame) % count
			previous = posmod(key - 1, count)
			next = (key + 1) % count
			following = (key + 2) % count
			fraction = frame - floorf(frame)
		var v: Vector3 = track[key].cubic_interpolate(track[next], track[previous], track[following], fraction)
		if v.length_squared() > 1e-12:
			pose.turns[bone] *= Quaternion(v.normalized(), v.length() * amount)
