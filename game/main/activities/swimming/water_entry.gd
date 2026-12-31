## Entry choreography in pool-local metres. The same clock drives the path,
## the skin and the handoff to the continuously running stroke sampler.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const DIVE_TIME := 2.30
const SPLASH_TIME := 1.30
const STEP_TIME := .68
const BACKSTEP := .42
const LANE := 2.5
# Sloping blue top of the six blocks in pool_hall, in pool-local metres.
const BOARD_PITCH := .13
const BOARD_FRONT := 12.57
const BOARD_PAD := .00055
enum Style { STEP, DIVE, SPLASH }

var style := Style.STEP
var duration := STEP_TIME
var start: Vector3
var lip: Vector3
var finish: Vector3
var heading: Vector3
var _water := 0.0
var _incoming := Vector3.ZERO
var approach_time := 0.0
var _deck_from := Vector3.ZERO
var _outside := 0.0
var _side := false
var _board := false
var _inward := Vector3.ZERO


static func board_top(z: float) -> float:
	return 2.235 + .0115 / cos(BOARD_PITCH) + (z - 12.66) * tan(BOARD_PITCH)


func plan(source: Vector3, target: Vector3, approach: Vector3, kind: Style,
		bounds: Vector3, water: float, coping: float, velocity: Vector3) -> void:
	style = kind
	start = source
	approach_time = 0.0
	finish = target
	_water = water
	_incoming = velocity
	_board = style == Style.DIVE and source.z > bounds.z - .55 and source.y > coping + .42
	_side = bounds.x - absf(source.x) < bounds.z - absf(source.z)
	# The handrail projects into the water at either end of the outside
	# lanes. From a corner, take the long-wall route behind the rail.
	if style == Style.DIVE and not _board and absf(source.x) > bounds.x - .60:
		_side = true
	_inward = Vector3.LEFT * signf(source.x) if _side else Vector3.FORWARD * signf(source.z)
	heading = (finish - start).slide(Vector3.UP).normalized()
	if style != Style.DIVE:
		duration = SPLASH_TIME if style == Style.SPLASH else STEP_TIME
		if style == Style.SPLASH:
			heading = approach.slide(Vector3.UP).normalized()
			# A transverse leap can already have crossed four lanes in
			# flight. Select a channel at water contact, not at the end of
			# the glide, to avoid carrying a submerged foot through a rope.
			var intercept := source.x + heading.x * velocity.slide(Vector3.UP).length() * .045
			var lane := (floorf(intercept / LANE) + .5) * LANE
			finish.x = clampf(lane, -6.25, 6.25)
			if absf(source.z) > 11.35 and velocity.z * source.z > 0:
				# Make room for the trailing heel and long train during
				# the tuck when crossing the short end diagonally.
				finish.z = signf(source.z) * (bounds.z - 1.16)
		return
	duration = DIVE_TIME
	if _side and absf(source.z) > 10.09:
		# Two rails at 11.16 ± .343 leave room to stand, but not
		# to spread both arms. Step behind the outer post first.
		_deck_from = source
		_outside = signf(source.x) * (bounds.x + 1.27)
		start.z = signf(source.z) * 9.87
		start.x = signf(source.x) * (bounds.x + .635)
		approach_time = .66 + absf(start.z - source.z) / 2.25
	lip = start.clamp(-bounds, bounds) - .195 * _inward
	lip.y = maxf(coping, source.y)
	if _side:
		# The first rope is only one lane from a long wall. Enter along
		# the lane, with the flight directed away from the nearest end.
		# Keep wide sleeves clear of the lower arch during the arm sweep.
		lip.z = clampf(lip.z, -9.87, 9.87)
		var travel := -signf(source.z) if absf(source.z) > 3 else (1.0 if approach.z > 0 else -1.0)
		finish.x = signf(source.x) * (bounds.x - LANE * .52)
		finish.z = lip.z + 3.05 * travel
	else:
		# Go between the blocks during push-off and arrive in the
		# channel between the ropes before the hands break the surface.
		var lane := clampf(floorf(source.x / LANE) * LANE + .5 * LANE, -6.25, 6.25)
		finish.x = lane
		if _board:
			# Keep each block aligned with its own lane. Only a start on
			# the lower deck needs to find a gap between the boards.
			lip = Vector3(lane, board_top(BOARD_FRONT), BOARD_FRONT)
		elif source.z > 0:
			# Square the feet between the boards during the loading step.
			var opening := snappedf(source.x, LANE)
			lip.x = clampf(lip.x, opening - .15, opening + .15)
		finish.z = lip.z + _inward.z * 3.95
	heading = (finish - lip).slide(Vector3.UP).normalized()


func sidestep(t: float, deck: float) -> Vector3:
	# Round the two corners progressively without cutting inside the arc.
	var point := _deck_from
	var u := clampf(t / BACKSTEP, 0, 1)
	# Take a quicker first step back when already shoulder-to-shoulder
	# with the rail. Keep the gentler arc for a longer corner approach.
	var near_post := absf(absf(_deck_from.z) - 11.16) < .89
	var exponent := lerpf(4.25, 2.0, smoothstep(7.96, 8.02, absf(_deck_from.x))) if near_post else 2.0
	point.x = lerpf(point.x, _outside, 1.0 - pow(1.0 - u, exponent))
	point.z = lerpf(point.z, start.z, smoothstep(.245, approach_time - .19, t))
	point.x = lerpf(point.x, start.x, smoothstep(approach_time - .405, approach_time, t))
	point.y = lerpf(point.y, deck, smoothstep(0, .21, t))
	return point


func approach_facing(t: float) -> Vector3:
	var along := Vector3.FORWARD * signf(_deck_from.z)
	var turn := smoothstep(.01, .32, t) * (1 - smoothstep(approach_time - .37, approach_time, t))
	return _inward.slerp(along, turn)


func position(t: float) -> Vector3:
	if style == Style.DIVE:
		var here := start.lerp(lip, smoothstep(0, .33, t))
		# Integrated speed pulse. Peak forward speed just before water
		# contact and zero end derivatives avoid a jolt at either end.
		var arc := clampf((t - .395) / 1.68, 0, 1)
		var progress := 1.0 - (1.0 + 3*arc) * pow(1.0-arc, 3)
		var next := here.lerp(finish, progress)
		# Get the entire trailing garment to the inside of the lane
		# before crossing the level of the rope collars.
		next.x = lerpf(here.x, finish.x, smoothstep(.395, 1.24, t))
		next.y = lerpf(here.y, finish.y, smoothstep(.60, 1.345, t))
		next.y += .081 * _pulse(t, .42, .65, .91)
		return next
	var u := t / duration
	var move := smoothstep(0, .83, u)
	var point := start.lerp(finish, move)
	if style == Style.SPLASH:
		# Continue the incoming velocity. The longitudinal component
		# decays under drag, while the cross-lane correction brings the
		# shoulders clear of a float line before the tuck submerges.
		var distance := (finish - start).dot(heading)
		var along := heading * distance
		var across := (finish - start).slide(Vector3.UP) - along
		var glide := _drag(t / 1.08, 1.08 * _incoming.dot(heading), distance)
		point = start + along * glide + across * smoothstep(0, .37, t)
		# The deck and the ladder still occupy the far corners. Resolve
		# the sideways correction separately on oblique approaches.
		if absf(heading.x) > .01:
			var span := finish.x - start.x
			if span * _incoming.x > .001:
				point.x = start.x + span * _drag(t / .53, .53 * absf(_incoming.x), absf(span))
			else:
				point.x = lerpf(start.x, finish.x, smoothstep(0, .235, t))
		if absf(start.z) > 11.35 and _incoming.z * start.z > 0:
			point.z = lerpf(start.z, finish.z, smoothstep(0, .215, t))
		var near_rope := absf(start.x - clampf(snappedf(start.x, LANE), -5, 5))
		var open_water := smoothstep(.35, .91, near_rope)
		var drop := _drag(t / .78, -.78 * _incoming.y, start.y - finish.y)
		var across_rope := absf(finish.x - start.x) > LANE * .5
		if across_rope or absf(start.z) > 12.25 and _incoming.z * start.z > 0:
			# Keep the trailing shoe just above the float line while
			# the hips turn into the lane, then let the tuck sink.
			drop = smoothstep(.136, .765, t)
			open_water = 1.0
		point.y = lerpf(start.y, finish.y, lerpf(smoothstep(.065, .60, u), drop, open_water))
	else:
		point.y = lerpf(start.y, finish.y, smoothstep(.27, .95, u))
		point.y += .14 * sin(PI * smoothstep(.06, .63, u))
	return point


# A unit displacement with the requested initial tangent and a flat
# finish. A short plunge may have a much higher slope than a cubic
# can accommodate without overshooting the lane or the bottom.
static func _drag(u: float, travel: float, distance: float) -> float:
	u = clampf(u, 0, 1)
	var slope := maxf(0, travel / distance) if distance > .04 else 0.0
	if slope > 2.0:
		return 1 - pow(1 - u, slope)
	return smoothstep(0, 1, u) + slope * u * (1-u) * (1-u)


func direction(t: float) -> Vector3:
	if style != Style.DIVE:
		return heading
	# Leave the lip square to the edge. Bend the shallow side entry
	# toward the length of the lane once the feet clear the wall.
	return _inward.slerp(heading, smoothstep(.38, .85, t))


func sample(p: Pose, t: float, facing: Vector3) -> void:
	# stroke() has already evaluated the destination. Bring the hands
	# apart and recover the torso before mixing into the exact tread phase.
	var dive := style == Style.DIVE
	var transfer := smoothstep(1.84, DIVE_TIME, t) if dive else smoothstep(.73, SPLASH_TIME, t)
	if transfer >= 1.0:
		return
	# Close in anticipation of the first splash, hold through the glide
	# and clear the water with a second, shorter blink on the rise.
	var brace := smoothstep(.715, .797, t) if dive else smoothstep(.125, .209, t)
	var surface := t - (1.986 if dive else .954)
	var clear := smoothstep(.0, .125, surface)
	var blink := smoothstep(.12, .184, surface) * (1 - smoothstep(.186, .31, surface))
	p.blink_guard = maxf(p.blink_guard, brace)
	p.shut = maxf(maxf(brace * (1.0 - clear), .84 * blink), p.shut * transfer)
	p.jaw = maxf(clear * .27 * (1.0 - smoothstep(.175, .308, surface)), p.jaw * transfer)
	var stroke := p.turns.duplicate()
	var origin := p.shift
	var effort := p.effort
	if dive:
		_dive(p, t, facing)
	else:
		_splash(p, t)
	p.blend(stroke, origin, 1.0 - transfer)
	# Hair and tail use effort even when the root is still on the entry path.
	p.effort = lerpf(p.effort, effort, transfer)
	p.impact *= 1.0 - transfer


static func _pulse(t: float, a: float, b: float, c: float) -> float:
	return smoothstep(a, b, t) * (1.0 - smoothstep(b, c, t))


func _dive(p: Pose, t: float, facing: Vector3) -> void:
	var coil := _pulse(t, .04, .365, .595)
	var turn := smoothstep(.38, .84, t)
	var spear := smoothstep(.345, .79, t) * (1.0 - smoothstep(1.65, 2.20, t))
	var angle := 1.98 * turn - .51 * smoothstep(.993, 1.41, t) - .97 * smoothstep(1.67, 2.25, t)
	var glide := _pulse(t, .74, 1.19, 1.91)
	var lift := _pulse(t, 1.38, 1.72, 2.04)
	var kick := sin(17.3 * (t - 1.44)) * lift
	var stride := _pulse(t, 0, .15, .34)
	var entry := smoothstep(.64, 1.36, t)
	var height := p.rest.Hip.y - p.size * (.021 + .179 * coil)
	# Keep the waist near the surface while the hands spear down.
	# The pool bottom is at 0.18 m and the water at 1.535 m.
	var relative := _water - position(t).y
	var low := relative - .596 + .35 * smoothstep(1.40, 1.94, t)
	height = lerpf(height, low, entry)
	p.shift = Vector3(.021 * stride, 0, .116 * coil) * p.size + Vector3.UP * (height - p.rest.Hip.y)
	p.effort = spear
	p.impact = glide
	p.turns.Hip = Quaternion.from_euler(Vector3(angle + .25 * coil, .044 * stride, 0))
	p.turns.Waist = Quaternion(Vector3.RIGHT, .32 * coil - .032 * lift)
	p.turns.Spine = Quaternion(Vector3.RIGHT, .247 * coil - .053 * lift)
	p.turns.Chest = Quaternion(Vector3.RIGHT, .19 * coil - .018 * lift)
	p.attend(0, -.71 + .83 * turn, p.mix * (1 - smoothstep(1.65, 2.25, t)))
	var chin := .26 * (1 - turn) - .74 * coil - .185 * spear - .21 * lift
	p.turns.Neck = Quaternion(Vector3.RIGHT, .58 * chin)
	p.turns.Head = Quaternion(Vector3.RIGHT, .42 * chin)
	var sweep := -.60 * coil + (PI + .024) * spear
	var tuck := smoothstep(.46, .735, t) * (1.0 - smoothstep(1.62, 2.05, t))
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		# Sweep outside the skirt, then roll the palms flat. Aim both
		# forearms in toward the centreline instead of crossing wrists.
		var lift_arm := .109 * spear + .042 * coil
		p.turns["Shoulder_" + side] = Quaternion.from_euler(Vector3(0, -s * (.07 * coil + .18 * tuck), s * lift_arm))
		var arm := p.rest["Arm_" + side]
		var reach := arm.distance_to(p.rest["Hand_Attach_" + side])
		var join := (absf(arm.x) - .021 * p.size) / reach - lift_arm
		var space := .4 + 1.58 * p.sleeve_room + .38 * coil + .52 * _pulse(t, .34, .47, .63)
		var width := lerpf(space, -join, smoothstep(.53, .86, t) * (1.0 - smoothstep(1.64, 1.97, t)))
		var line := Vector3((width + .393 * tuck)*s, -cos(sweep), sin(sweep) + 1.05 * tuck).normalized()
		p.turns["Arm_" + side] = Quaternion(Vector3.RIGHT * s, line)
		var fold := Quaternion(Vector3.UP, -s * (.29 * (1.0 - spear) + .12 * coil))
		var point := Quaternion(Vector3.RIGHT * s, Vector3(-.084 * s, .92, .51).normalized())
		p.turns["Elbow_" + side] = fold.slerp(p.turns["Arm_" + side].inverse() * point, tuck)
		p.turns["Wrist_" + side] = Quaternion.from_euler(Vector3(.086 * coil, .034 * s * spear, -.125 * s * tuck))
		p.fingers(side, s, .23 - .19 * spear)
		var ankle := p.rest["Ankle_" + side]
		var heel := smoothstep(.36, .62, t)
		var pitch := lerpf(BOARD_PITCH, .58, heel) if _board else .58 * heel
		var boot := Quaternion(Vector3.RIGHT, pitch)
		var foot := p.toe_anchor(side, ankle, boot, .34 * heel)
		if _board:
			var toe := p.rest["Toe_" + side].z + (.045 + .073 * s * stride) * p.size
			foot.y -= (toe * tan(BOARD_PITCH) - BOARD_PAD) * (1.0 - heel)
		var step := stride * (.073 if s > 0 else .006) + .009 * heel
		if _board and s < 0:
			step = .009 * heel
		var plant := Vector3(.021 * s, step, .073 * s * stride) * p.size
		p.leg(side, foot + plant, boot, .07 * s)
		p.turns["Toe_" + side] = Quaternion(Vector3.LEFT, .34 * heel)
		if _board and t < .42:
			_pin_board(p, side, plant * p.mix, t, facing)
		var flight := smoothstep(.435, .77, t)
		var line_up := -.132 * turn + .103 * s * kick - .30 * (1.0 - spear)
		var shin := .106 + .16 * lift + .105 * s * kick + .24 * (1 - spear)
		var ankle_pitch := .82 + .18 * spear + .11 * s * kick
		var leg := [Quaternion.from_euler(Vector3(line_up, 0, -.04 * s)),
				Quaternion(Vector3.RIGHT, shin), Quaternion(Vector3.RIGHT, ankle_pitch),
				Quaternion(Vector3.RIGHT, .13 + .066 * s * kick)]
		var j := 0
		for root in ["Thigh_", "Knee_", "Ankle_", "Toe_"]:
			var bone: StringName = root + side
			p.turns[bone] = p.turns[bone].slerp(leg[j], flight)
			j += 1
	p.sculpt(&"dive", t / duration)


# As the swimmer turns into the lane the higher contact can shift from
# toe to heel. Project both pads onto the slope before the final IK pass.
func _pin_board(p: Pose, side: String, pin: Vector3, t: float, facing: Vector3) -> void:
	var here := position(t)
	var fore := p.rest["Toe_" + side] + pin + Vector3.BACK * .045 * p.size
	var heel := p.rest["Ankle_" + side] + pin + Vector3.FORWARD * .04 * p.size
	var z := Vector3(-facing.x, 0, facing.z)
	var lift := (fore.z - heel.z) * sin(BOARD_PITCH * p.mix)
	pin.y += BOARD_PAD - here.y + maxf(board_top(here.z + z.dot(fore)), board_top(here.z + z.dot(heel)) - lift)
	var pressure := 1.0 - smoothstep(.345, .42, t)
	if _incoming.length_squared() > .25:
		pressure *= smoothstep(.02, .31, t)
	p.toe_pins[side] = Vector4(pin.x, pin.y, pin.z, pressure)


func _splash(p: Pose, t: float) -> void:
	var tuck := _pulse(t, 0, .30, .69)
	var glide := _pulse(t, .14, .68, 1.20)
	var kick := _pulse(t, .46, .79, 1.11)
	var rise := smoothstep(.61, 1.01, t)
	p.effort = .84 * glide
	p.impact = tuck
	p.shift = Vector3.UP * ((.86 - .13 * tuck + .062 * kick + .137 * rise) * p.size) - p.rest.Hip
	p.turns.Hip = Quaternion(Vector3.RIGHT, .30 + .96 * glide)
	p.turns.Waist = Quaternion(Vector3.RIGHT, .28 * tuck)
	p.turns.Spine = Quaternion(Vector3.RIGHT, .21 * tuck)
	p.turns.Chest = Quaternion(Vector3.RIGHT, .11 * tuck)
	p.turns.Neck = Quaternion(Vector3.LEFT, .15 * tuck + .11 * glide)
	p.turns.Head = Quaternion(Vector3.LEFT, .12 * glide)
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		p.turns["Shoulder_" + side] = Quaternion(Vector3.BACK, .14 * s * glide)
		var point := Vector3(s * (.82 - .53 * glide + 1.85 * p.sleeve_room), -.5 + 1.5 * glide, .72 - .53 * glide)
		p.turns["Arm_" + side] = Quaternion(Vector3.RIGHT * s, point.normalized())
		p.turns["Elbow_" + side] = Quaternion(Vector3.UP, -s * (.68 - .5 * glide))
		p.turns["Wrist_" + side] = Quaternion(Vector3.RIGHT, -.13 * tuck)
		p.turns["Thigh_" + side] = Quaternion(Vector3.LEFT, .29 + .86 * tuck - .13 * s * kick + .24 * rise)
		p.turns["Knee_" + side] = Quaternion(Vector3.RIGHT, .41 + .91 * tuck + .12 * s * kick + .21 * rise)
		p.turns["Ankle_" + side] = Quaternion(Vector3.RIGHT, .54 + .32 * glide)
		p.turns["Toe_" + side] = Quaternion(Vector3.RIGHT, .19 * glide)
	p.sculpt(&"splash", t / duration)
