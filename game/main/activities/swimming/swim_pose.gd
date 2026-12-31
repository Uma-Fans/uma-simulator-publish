## Shared stroke for the player and training partners. Deck contact is in facing-local metres.
extends RefCounted

const Curves := preload("res://game/main/animation/baked/motion_curves.tres")
const Pose := preload("res://game/main/animation/pose.gd")


# The second revolution carries the non-breathing stroke. Integrate distance
# rather than multiplying elapsed time by the latest speed on a boost or turn.
static func phase_at(seconds: float, metres: float) -> float:
	return fposmod(2.5 * seconds + 1.45 * metres, 2.0 * TAU)


static func cross_rim(p: Pose, weight: float, exiting: bool, rim: Vector3) -> void:
	var u := 1.0 - weight if exiting else weight
	var tuck := sin(PI * smoothstep(0, 1, u))
	var brace := smoothstep(0, .282, u) * (1.0 - smoothstep(.425, .695, u)) if exiting else 0.0
	var lean := .36 * tuck + .32 * brace
	p.turns.Waist *= Quaternion(Vector3.RIGHT, lean * .52)
	p.turns.Spine *= Quaternion(Vector3.RIGHT, lean * .33)
	p.turns.Chest *= Quaternion(Vector3.RIGHT, lean * .15)
	p.turns.Neck *= Quaternion(Vector3.LEFT, .58 * lean)
	p.shift.y -= .106 * tuck * p.size
	# The garment pass can open an unloaded arm. During support
	# only the IK pole can steer the elbow without moving the palm.
	p.impact = tuck * (1.0 - brace)
	if not exiting:
		p.shut = smoothstep(.29, .44, u) * (1.0 - smoothstep(.7, .96, u))
	p.sculpt(&"exit" if exiting else &"entry", u, tuck)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var lift := tuck * (.48 + .24 * s)
		p.turns["Thigh_" + side] *= Quaternion(Vector3.LEFT, lift)
		p.turns["Knee_" + side] *= Quaternion(Vector3.RIGHT, .54 * lift)
		p.turns["Ankle_" + side] *= Quaternion(Vector3.LEFT, .56 * tuck)
		if exiting:
			# Break the surface with one knee first, then clear the coping
			# with the trailing boot while the hands release the edge.
			var lift_out := smoothstep(.31 if s > 0 else .48, .62 if s > 0 else .685, u)
			lift_out *= 1.0 - smoothstep(.715, .978, u)
			# Keep the leading boot and front panels under the hip while
			# pulling up. Let the knee pass forward once above the wall.
			var retract := smoothstep(.18, .4, u) * (1.0 - smoothstep(.52, .70, u)) if s > 0.0 else 0.0
			p.turns["Thigh_" + side] *= Quaternion(Vector3.LEFT, .41 * lift_out - .574 * retract)
			p.turns["Knee_" + side] *= Quaternion(Vector3.RIGHT, .60 * lift_out + .03 * retract)
			p.turns["Ankle_" + side] *= Quaternion(Vector3.LEFT, .34 * lift_out)
		# Once the knee comes through, draw the thumb around the flared
		# front hem before relaxing the hands into the standing stance.
		var room := (.42 + p.sleeve_room * 1.10) * tuck
		if exiting:
			var release := smoothstep(.44, .63, u) * (1.0 - smoothstep(.63, .85, u))
			p.turns["Arm_" + side] = Quaternion(Vector3.UP, s * .82 * p.sleeve_room * release) * p.turns["Arm_" + side]
		p.turns["Arm_" + side] = Quaternion(Vector3.BACK, s * room) * p.turns["Arm_" + side]
		if brace > 0.0:
			var arm := "Arm_" + side
			var elbow := "Elbow_" + side
			var wrist := "Wrist_" + side
			var free_arm := p.turns[arm]
			var free_elbow := p.turns[elbow]
			var free_wrist := p.turns[wrist]
			var volume := smoothstep(.23, .38, p.sleeve_room)
			var width := .244 + (.16 + .39 * p.sleeve_room) * smoothstep(.425, .555, u)
			# Clear the inner lip with the fingertips first, then settle
			# the heel of the hand while the thumb stays outside the edge.
			var approach := 1.0 - smoothstep(.16, .282, u)
			var hand := rim + Vector3(s * width * p.size, .019 + .141 * approach, -.0164 - .112 * approach)
			# Both hands stay at fixed coping points throughout the load.
			# Soften the outgoing wrist only once the arms are unloaded.
			hand.y = maxf(hand.y, .837 * p.size)
			var pitch := -.057 - .365 * approach + .16 * smoothstep(.422, .53, u)
			var pole := Vector3(.69, -.24, -.61) + Vector3(.25, .21, .18) * volume
			# Roll the thumb away from the inner corner while the palm
			# stays planted. Lift the fingers, then abduct the arm.
			var push := smoothstep(.357, .423, u)
			var align := .18 * approach + .24 * push + .16 * smoothstep(.425, .50, u)
			p.grasp(side, s, hand, pitch, pole, .14 * push, align)
			var sweep := smoothstep(.414, .46, u) * (1.0 - smoothstep(.535, .67, u)) * volume
			p.turns[arm] = Quaternion(Vector3.BACK, s * .109 * sweep) * free_arm.slerp(p.turns[arm], brace)
			p.turns[elbow] = free_elbow.slerp(p.turns[elbow], brace)
			p.turns[wrist] = free_wrist.slerp(p.turns[wrist], brace * (1.0 - .304 * sweep))
			# A closed cuff covers the entire hand. Gather it along the
			# forearm while turning, then rest its frill above the coping
			# in the wrist frame. Keep the load on the original palm IK.
			var cuff: StringName = Pose.CUFFS[0 if s > 0 else 1]
			if p.rest.has(cuff) and (p.rest[cuff].x - p.rest[wrist].x) * s > .05:
				var roll := smoothstep(.0, .105, u) * (1.0 - smoothstep(.50, .68, u))
				var unfold := smoothstep(.177, .255, u)
				p.gathers[cuff] = lerpf(1.0, .23 + .17 * unfold, roll)
				var pad := Vector3(.018 * s, .0635 + .008 * push, 0)
				var pullback: Vector3 = (p.rest[wrist] - p.rest[cuff]) * lerpf(3.0, 1.0, unfold)
				p.offsets[cuff] = (pullback + p.turns[wrist] * pad * unfold) * roll
				p.turns[cuff] = Quaternion.IDENTITY.slerp(p.turns[wrist], roll)
			p.fingers(side, s, lerpf(.10, -.175, brace))
			p.turns["Thumb_01_" + side] = Quaternion(Vector3.BACK, s * .895 * brace)
			p.turns["Ring_01_" + side] *= Quaternion(Vector3.BACK, s * .085 * brace)
			p.turns["Pinky_01_" + side] *= Quaternion(Vector3.BACK, s * .235 * brace)


# The swimmer's rest +Y axis is longitudinal after pitching the pelvis.
# Roll the shoulders a little ahead of the hips. Breathe right on alternate cycles.
static func stroke(p: Pose, phase: float, seconds: float, swim: float, floating := 1.0) -> void:
	var bob := lerpf(.023 * sin(seconds * 3.5), .009 * sin(2.0 * phase), swim)
	var roll := -.625 * sin(phase - .14) * swim
	var twist := -.742 * sin(phase + .10) * swim - roll
	var breathe := smoothstep(.80, .987, cos(.5 * (phase - 1.24))) * swim
	p.motion = Pose.Motion.SWIM
	p.progress = phase / TAU
	p.effort = swim
	p.immersion = 1.0
	p.water_speed = 2.1 * swim
	p.blink_guard = swim
	p.shut = swim * (1.0 - smoothstep(.05, .87, breathe))
	p.jaw = .35 * smoothstep(.90, .99, breathe)
	# Long legs need a little more buoyancy and a compact scull in this basin.
	var tall := smoothstep(.949, 1.16, p.size) * (1.0 - swim) * floating
	p.shift = Vector3.UP * (.87 + bob + .252 * swim + .016 * breathe + .105 * tall) * p.size - p.rest.Hip
	p.turns.Hip = Quaternion(Vector3.RIGHT, .16 + 1.29 * swim) * Quaternion(Vector3.UP, roll)
	p.turns.Waist = Quaternion.from_euler(Vector3(.024 * cos(phase * 2), .25 * twist, .025 * sin(phase)))
	p.turns.Spine = Quaternion.from_euler(Vector3(-.052 * swim - .065 * breathe, .34 * twist, 0))
	p.turns.Chest = Quaternion.from_euler(Vector3(.016 * cos(phase), .41 * twist, .03 * sin(phase)))
	var look := -(roll + twist) * .81 - 1.27 * breathe
	p.turns.Neck = Quaternion.from_euler(Vector3(-.14 - .045 * swim, .56 * look, -.054 * breathe))
	p.turns.Head = Quaternion.from_euler(Vector3(-.056 + .09 * breathe, .44 * look, -.08 * breathe))
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var opposite := 0.0 if side == "L" else PI
		var beat := phase + opposite
		var tread := 2.5 * seconds + opposite
		var kick := phase * 3.0 + opposite
		var high := lerpf(.17 * sin(tread), -.054 + .112 * sin(kick), swim)
		var shin := lerpf(.16 * sin(tread - .9), .126 * sin(kick - 1.13), swim)
		# Let the pelvis roll without sweeping each downbeat across the other foot.
		var spread := lerpf(.15 + .025 * cos(beat), .022, swim)
		var thigh := Vector3(-.34 * (1.0 - swim) + high - .385 * tall,
				s * .21 * (1.0 - swim) * cos(tread), s * spread)
		p.turns["Thigh_" + side] = Quaternion(Vector3.UP, -.84 * roll) * Quaternion.from_euler(thigh)
		p.turns["Knee_" + side] = Quaternion(Vector3.RIGHT, .49 - .31 * swim + shin + .38 * tall)
		p.turns["Ankle_" + side] = Quaternion(Vector3.RIGHT, .51 + .33 * swim + .14 * lerpf(sin(tread - 1.46), .60 * sin(kick - 1.81), swim))
		p.turns["Toe_" + side] = Quaternion(Vector3.RIGHT, .12 + .09 * lerpf(sin(tread - 1.99), sin(kick - 1.99), swim))
		p.turns["Shoulder_" + side] = Quaternion.from_euler(Vector3(0, -.14 * s * sin(beat),
				s * (.07 + .16 * cos(beat)) * swim))
		p.fingers(side, s, .10 - .06 * swim)
		# Close the fan of the relaxed T-pose hand into a paddle.
		p.turns["Index_01_" + side] *= Quaternion(Vector3.UP, .15 * s * swim)
		p.turns["Ring_01_" + side] *= Quaternion(Vector3.UP, -.08 * s * swim)
		p.turns["Pinky_01_" + side] *= Quaternion(Vector3.UP, -.19 * s * swim)
		p.turns["Thumb_01_" + side] = Quaternion(Vector3.UP, .30 * s * swim)
	p.sculpt(&"swim", fposmod(phase / TAU, 1), swim)
	if breathe > .0:
		_breath_lift(p, breathe)
	for side: String in ["L", "R"]:
		var left := side == "L"
		var opposite := .0 if left else PI
		_arm(p, side, 1.0 if left else -1.0, phase + opposite, seconds * 2.5 + opposite, swim, floating)


# head_frame() already includes the final sculpted neck and trunk. Use
# the lower of the two lips, allowing a few mm for the facial pass.
static func _breath_lift(p: Pose, breathe: float) -> void:
	if not p.rest.has("Mouth_bottom_01_C") or not p.rest.has("Mouth_up_01_C"):
		return
	var frame := p.head_frame()
	var upper := frame * (p.rest.Mouth_up_01_C - p.rest.Head)
	var lower := frame * (p.rest.Mouth_bottom_01_C - p.rest.Head)
	var gap := 1.23 * p.size + .031 - minf(upper.y, lower.y)
	# The mouth is meant to be submerged until the turn finishes.
	# Fade in only the small clearance needed at full rotation.
	p.shift.y += clampf(gap, -.025, .024 * p.size) * breathe


# One left-arm cycle in facing space (+X out, +Y up, +Z ahead).
# Each row spans a quarter cycle. Separate upper and forearm directions
# let the elbow lead the catch and return, without driving a circular wrist
# path through the water. The rig supplies both lengths and rest axes.
const UPPER := [
	Vector3(.59, .08, .80), Vector3(.66, -.12, .74), Vector3(.74, -.27, .61), Vector3(.80, -.36, .48),
	Vector3(.87, -.37, .33), Vector3(.89, -.46, -.04), Vector3(.87, -.31, -.39), Vector3(.79, -.15, -.60),
	Vector3(.71, .11, -.70), Vector3(.72, .37, -.59), Vector3(.74, .60, -.32), Vector3(.66, .75, -.09),
	Vector3(.59, .80, .10), Vector3(.64, .71, .31), Vector3(.70, .54, .47), Vector3(.65, .30, .70),
]
const FOREARM := [
	Vector3(.10, -.16, .98), Vector3(.04, -.23, .97), Vector3(-.13, -.44, .89), Vector3(-.30, -.66, .69),
	Vector3(-.37, -.89, .29), Vector3(-.40, -.91, -.12), Vector3(-.18, -.86, -.47), Vector3(.21, -.68, -.72),
	Vector3(.41, -.39, -.82), Vector3(.41, -.29, -.87), Vector3(.57, -.27, -.77), Vector3(.82, -.31, -.48),
	Vector3(.88, -.35, .31), Vector3(.42, -.32, .85), Vector3(.09, -.27, .96), Vector3(.06, -.21, .98),
]


static func _arm(p: Pose, side: String, s: float, beat: float, tread: float, swim: float, floating: float) -> void:
	var arm := "Arm_" + side
	var elbow := "Elbow_" + side
	var wrist := "Wrist_" + side
	# Scull together just below the surface. Feather the palms on the
	# return, dropping the elbows into the brace as the swimmer climbs out.
	var sweep := sin(tread)
	var inward := s * sweep
	var press := s * cos(tread)
	var reach := lerpf(.48 + .42 * sweep, .50 + .30 * inward, floating)
	var tilt := .55 - floating * (.21 + .08 * press)
	var scull := Quaternion(Vector3.UP, -s * reach) * Quaternion(Vector3.BACK, -s * tilt)
	var bend := lerpf(.62 - .28 * sweep, .78 + .16 * inward, floating)
	var fold := Quaternion(Vector3.BACK, s * .45 * floating) * Quaternion(Vector3.UP, -s * bend)
	var palm := Quaternion(Vector3.RIGHT, lerpf(-.085 * sweep, .28 * press, floating))
	if swim <= 0.0:
		p.turns[arm] = scull
		p.turns[elbow] = fold
		p.turns[wrist] = palm
		return
	var cycle := fposmod(beat / TAU, 1.0)
	var first := Curves.cycle(UPPER, cycle, false)
	var second := Curves.cycle(FOREARM, cycle, false)
	# Finish outside a flared hem. Ease back in as the wrist passes the head.
	var finish := smoothstep(.22, .51, cycle) * (1.0 - smoothstep(.60, .87, cycle))
	first.x = s * (first.x + 1.45 * p.sleeve_room * finish)
	second.x = s * (second.x + 1.40 * p.sleeve_room * finish)
	first = first.normalized()
	second = second.normalized()
	var upper := p.rest[arm].direction_to(p.rest[elbow])
	var lower := p.rest[elbow].direction_to(p.rest[wrist])
	var shoulder := p.turns.Hip * p.turns.Waist * p.turns.Spine * p.turns.Chest * p.turns["Shoulder_" + side]
	# Rotate the upper arm into the catch so the palm presses back, then
	# carry that frame through the hinge. Only a small twist remains below it.
	var roll := .89 * (1.0 - cos(beat + .33))
	var lift := Quaternion(first, s * roll) * Quaternion(upper, first)
	var pronation := Quaternion(second, s * .14 * sin(beat))
	var fore := pronation * Quaternion(first, second) * lift * Quaternion(lower, upper)
	p.turns[arm] = scull.slerp(shoulder.inverse() * lift, swim)
	p.turns[elbow] = fold.slerp(lift.inverse() * fore, swim)
	var pitch := Quaternion(Vector3.BACK, -s * Curves.cycle(Curves.STROKE, cycle).y)
	p.turns[wrist] = palm.slerp(pitch, swim) * p.turns[wrist]
