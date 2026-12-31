## Resolve garment clearance against the final blended pose and
## use the measured panel lengths to gather cloth during transfers.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const Fit := preload("res://game/main/animation/outfits/outfit_fit.gd")
const StrideState := preload("res://game/main/animation/stride/stride_state.gd")

var pose: Pose
var _slug: String
var _trim: Vector3
var _sash: bool
var _parts: Dictionary[StringName, String] = {}
var _panels: Dictionary[StringName, float]


func bind(skeleton: Pose, slug: String, trim: Vector3, sash: bool,
		panels: Dictionary[StringName, float]) -> void:
	pose = skeleton
	_slug = slug
	_trim = trim
	_sash = sash
	_panels = panels
	_parts.clear()
	for name in panels:
		_parts[name] = name.get_slice("_", 3)


# The underside rests against a support. Gather excess length at the
# waistband while the exposed front still tracks the knee independently.
func pressure() -> void:
	if pose.motion not in [Pose.Motion.SIT, Pose.Motion.EAT, Pose.Motion.REST, Pose.Motion.BIKE, Pose.Motion.CLIMB]:
		return
	var seated := pose.motion in [Pose.Motion.SIT, Pose.Motion.EAT, Pose.Motion.REST]
	var bed := pose.effort if pose.motion == Pose.Motion.REST else 0.0
	var compression := 1.0 if pose.motion == Pose.Motion.REST else smoothstep(.25, .88, pose.effort)
	var transfer := sin(PI * pose.mix)
	for name in _panels:
		if not pose.turns.has(name):
			continue
		var length := maxf(_panels[name], .1)
		var part := _parts[name]
		var s := 1.0 if part.ends_with("L") else -1.0
		var factor := 1.0
		if seated:
			if part.begins_with("B") or (pose.rest[name].z < pose.rest.Hip.z - .055 and not part.begins_with("F")):
				var side := 0.0 if part == "B" else s * (.18 + .1 * bed)
				var fold := Quaternion.from_euler(Vector3(-.24 + .137 * bed, 0, side))
				pose.turns[name] = pose.turns[name].slerp(fold, compression)
				var allowed := .142 - .012 * bed
				if pose.rest[name].z < pose.rest.Hip.z - .09:
					allowed = .094 - .026 * bed
				factor = lerpf(1.0, minf(.96, allowed / length), compression)
				if bed > 0.0:
					factor *= 1.0 - .12 * bed
					pose.turns[name] = Quaternion(Vector3.LEFT, .044 * bed) * pose.turns[name]
					pose.offsets[name] = Vector3.BACK * (.018 * bed * pose.mix)
			elif part in ["L", "R", "FLL", "FRR"]:
				var edge := .237 if part.length() == 3 else .179
				factor = lerpf(1.0, minf(1.0, (edge + .073 * bed) / length), compression)
			elif pose.motion == Pose.Motion.REST and length > .55:
				factor = .923 + .077 * bed
			if pose.motion == Pose.Motion.SIT:
				factor = minf(factor, 1.0 - .31 * pose.progress * (1.0 - compression))
			if pose.motion == Pose.Motion.EAT and part.begins_with("F") and _slug not in ["rigantona", "mayano-top-gun-halloween"]:
				factor = minf(factor, .86)
		elif pose.motion == Pose.Motion.BIKE:
			factor = minf(.871, .284 / length) - .16 * transfer
			# The centre seam crosses the top tube. Lift the adjacent
			# pleats off the thigh without swinging them into the elbow.
			if name.begins_with("Sp_Hi_MSkirt0_F"):
				if _slug == "meisho-doto" and part.length() < 3:
					factor *= .86
				elif _slug == "matikane-tanhauser":
					if part == "F":
						factor *= .92
					elif part.length() == 3:
						pose.offsets[name] = Vector3.UP * (.013 * pose.mix)
				elif _slug == "super-creek" or _slug == "super-creek-mummy":
					if part == "F":
						factor *= .92
					elif part.length() == 2:
						pose.offsets[name] = Vector3.UP * (.012 * pose.mix)
		elif pose.motion == Pose.Motion.CLIMB:
			factor = 1.0 - .182 * smoothstep(.23, .34, length)
		if factor < 1.0:
			pose.gathers[name] = lerpf(1.0, maxf(.145, factor), pose.mix)


func apply(state: StrideState, launch: float, easing: bool) -> void:
	var speed := state.speed
	var acceleration := state.drive
	var stairs := state.grade
	var strain := state.strain
	var bank := state.bank
	var trim := Vector4.ZERO
	var arm := 0.0
	var rear := 0.0
	var corner := 0.0
	var outer := 0.0
	var centre := 0.0
	match pose.motion:
		Pose.Motion.CLIMB:
			trim = Fit.HIGH_STEP.get(_slug, Vector4.ZERO)
			if _slug == "super-creek-mummy":
				for panel: StringName in [&"Sp_Hi_MSkirt0_FL_00", &"Sp_Hi_MSkirt0_FR_00"]:
					if pose.rest.has(panel):
						pose.offsets[panel] = Vector3.UP * (.009 * pose.impact * pose.mix)
			if _sash:
				corner = .34
				outer = -.14
		Pose.Motion.BIKE:
			trim = Fit.SADDLE.get(_slug, Vector4.ZERO)
			if pose.pedal_load > 0:
				if _slug in ["meisho-doto", "super-creek-mummy"]:
					trim.x -= .014 * pose.pedal_load
				if _slug == "satono-diamond":
					trim.x -= .12 * pose.pedal_load
			elif _sash or _slug == "fenomeno":
				trim.w -= .08 * pose.pedal_load
		Pose.Motion.LEAP:
			trim = Fit.BOUND.get(_slug, Vector4.ZERO)
			if Fit.AIRBORNE.has(_slug):
				trim += Fit.AIRBORNE[_slug] * smoothstep(10.5, 18, speed)
			if _slug == "rigantona":
				rear = .069 * pose.mix
			if _slug == "grass-wonder":
				arm = .365
			if _sash:
				corner += .23 * smoothstep(10.5, 18, speed)
		Pose.Motion.READ:
			if _slug == "twin-turbo":
				trim.w = .135
		Pose.Motion.SIT:
			if _slug == "narita-top-road":
				trim.z -= .06 * pose.effort
			if _sash or _slug in ["mejiro-mcqueen", "hishi-akebono"]:
				trim.z = (-.36 if _sash else -.089) * pose.progress * (1 - pose.effort)
		Pose.Motion.EAT:
			trim.x = -(.114 + .54 * _trim.x) * pose.effort
			if _slug == "hishi-akebono":
				trim = Vector4(-.46, 0, .06, .28) * pose.effort
				corner = -.13 * pose.effort
				# Gather both outer pleats as the knees rise under the
				# short inner layer. The outer roots sit lower on this rig.
				for side: String in ["L", "R"]:
					var pleat := "Sp_Hi_MSkirt0_F" + side + "_00"
					if pose.rest.has(pleat):
						pose.offsets[pleat] = Vector3.UP * (.009 * pose.effort * pose.mix)
				for panel: String in ["F", "FL", "FR"]:
					var name := "Sp_Hi_MSkirt1_" + panel + "_00"
					if pose.rest.has(name):
						pose.offsets[name] = Vector3.DOWN * (.038 * pose.effort * pose.mix)
			if _slug == "narita-top-road":
				corner -= .054 * pose.effort
			if _slug in ["rigantona", "mayano-top-gun-halloween"]:
				trim.x = 0.0
		Pose.Motion.REST:
			# Draw the side seams under the supporting forearm on the bed.
			var width := maxf(.083, _trim.y * .96)
			if _slug in ["hishi-amazon", "tm-opera-o", "tokai-teio", "fenomeno"]:
				width -= .062
			trim.z = -width * pose.impact
		Pose.Motion.KICK:
			if _slug == "grass-wonder":
				trim.z = -.06
		Pose.Motion.SWIM:
			if _slug == "grass-wonder":
				arm = (.068 + .24 * smoothstep(7, 13, speed)) * pose.impact
			if _slug in ["grass-wonder", "meisho-doto-halloween"]:
				# Open the palms around a wide front hem as the running
				# arm drive blends into the tuck. Mix below closes the arc.
				arm += .82 * (1.0 - pose.mix) * smoothstep(8, 14, speed)
			if _slug == "mejiro-mcqueen":
				corner = -.075 * pose.impact
	trim *= pose.mix
	arm *= pose.mix
	if pose.mix > 0.0 and pose.mix < 1.0 and speed < 2.0:
		# The relaxed sleeve initially hangs inside the arc of the
		# preparing arm. Give it room before the elbow flexes.
		var sweep := sin(PI * pow(pose.mix, .79))
		var space := .132 if pose.motion == Pose.Motion.JUMP else .184
		arm += space * sweep * (1.0 - smoothstep(.2, 2.0, speed))
	corner *= pose.mix
	outer *= pose.mix
	# The take-off pose for a water entry already includes the running
	# trim. Reapplying it here would double the side tuck and arm flare.
	if pose.mix < 1.0 and pose.motion != Pose.Motion.SWIM:
		var wind := smoothstep(10.5, 16, speed) * (1.0 - pose.mix)
		if _slug in ["meisho-doto", "hishi-akebono", "symboli-rudolf", "super-creek-mummy"]:
			# The forward hand sweeps across the centre seam during pickup.
			centre = (-.12 if _slug == "symboli-rudolf" else -.064) * wind * smoothstep(.5, 5, acceleration)
		if Fit.WIND.has(_slug):
			trim += Fit.WIND[_slug] * wind
		if _slug == "agnes-digital":
			trim.x += .048 * wind * smoothstep(3.7, 6.0, acceleration)
		if _sash:
			corner += .27 * wind
			arm += .14 * wind
			if pose.motion == Pose.Motion.LEAP:
				corner -= .13 * wind
		if _slug in ["special-week", "meisho-doto-halloween"]:
			arm += .08 * wind
		if _slug == "speed-symboli":
			# At maximum lean the sleeve passes over the second front panel.
			arm += .017 * smoothstep(20, 22, speed) * (1.0 - pose.mix)
		if _slug in ["fenomeno", "rigantona", "super-creek"]:
			rear += .34 * smoothstep(5, 14, -acceleration) * (1.0 - pose.mix)
		# A single curb can take a little speed off the capsule and give
		# it back a frame later. Only sustained loads close the panels
		# against the knee at full pace.
		var threshold := smoothstep(10.5, 16, speed)
		var tension := smoothstep(.045 + 1.68 * threshold, 3.5 + 2.68 * threshold, strain)
		var transition := maxf(launch, tension)
		var grade := smoothstep(0, .19, absf(stairs))
		rear += (.17 * grade + .09 * transition) * (1.0 - pose.mix)
		var effort := maxf(transition, 1.0 if easing else 0.0) * (1.0 - pose.mix)
		var drive := effort * smoothstep(2.5, 4.8, speed)
		if _slug == "grass-wonder" and not easing:
			trim.x -= .147 * drive
			arm += .057 * launch
		if _sash and not easing:
			trim.x -= .13 * drive * (1.0 - .89 * wind)
		var turning := smoothstep(.03, .19, absf(bank)) * smoothstep(15, 19, speed) * (1.0 - pose.mix)
		if Fit.TURN.has(_slug):
			trim += Fit.TURN[_slug] * turning
		if _slug == "hishi-amazon":
			centre -= .12 * turning
		# A tight turn brings the outside knee against a side panel
		# while the runner is easing back through middle speeds.
		if _slug in ["special-week", "tm-opera-o"]:
			var cross := smoothstep(.025, .17, absf(bank)) * (1.0 - smoothstep(15, 19, speed))
			trim.z += .044 * cross * drive
		if _slug == "satono-diamond":
			# Prevent the long rear corner from curling into the folded calf.
			var stop := smoothstep(8, 14, -acceleration) * drive
			rear += .04 * stop
			trim.w += .06 * stop
			trim.z -= .08 * grade
			arm += .115 * grade
		if easing:
			arm += (-.016 if _slug == "grass-wonder" else .028) * smoothstep(13.5, 20, speed)
	if arm != 0.0:
		for side: String in ["L", "R"]:
			var bone := "Arm_" + side
			var s := 1.0 if side == "L" else -1.0
			pose.turns[bone] = Quaternion(Vector3.BACK, s * arm) * pose.turns[bone]
	_tailor(trim, rear, corner, outer, centre)
	if _sash and speed > 10.5 and pose.motion != Pose.Motion.SWIM:
		# The long diagonal ribbon crosses the left elbow on the upstroke.
		var pocket := .13 * smoothstep(10.5, 16, speed) * (1 - pose.mix)
		pose.turns.Sp_Hi_MSkirt1_F_00 = Quaternion(Vector3.RIGHT, pocket) * pose.turns.Sp_Hi_MSkirt1_F_00
		if pose.motion == Pose.Motion.LEAP:
			var fan := .10 * pose.mix * smoothstep(10.5, 16, speed)
			for part: String in ["FRR", "FLL"]:
				var bone := "Sp_Hi_MSkirt0_" + part + "_00"
				if pose.turns.has(bone):
					pose.turns[bone] = Quaternion(Vector3.UP, fan if part == "FLL" else -fan) * pose.turns[bone]


func _tailor(trim: Vector4, rear := .0, corner := .0, outer := .0, centre := .0) -> void:
	if trim == Vector4.ZERO and rear == 0 and corner == 0 and outer == 0 and centre == 0:
		return
	for name in _panels:
		if not pose.turns.has(name):
			continue
		var part := _parts[name]
		var s := 1.0 if part.ends_with("L") else -1.0
		var q := pose.turns[name]
		if part.begins_with("B"):
			q = Quaternion(Vector3.RIGHT, rear) * q
		elif part in ["F", "FR", "FL"]:
			q = Quaternion(Vector3.LEFT, trim.x + (centre if part == "F" else 0.0)) * q
			if part != "F":
				q = Quaternion(Vector3.UP, s * trim.y) * Quaternion(Vector3.BACK, s * .38 * trim.z) * q
		else:
			var pitch := .52 * trim.x + corner if part.length() == 3 else outer
			q = Quaternion(Vector3.BACK, s * trim.z) * Quaternion(Vector3.LEFT, pitch) * q
			if part.length() == 3:
				q = Quaternion(Vector3.UP, .5 * s * trim.y) * q
		pose.turns[name] = q
		if trim.w:
			pose.gathers[name] = (1.0 - trim.w) * pose.gathers.get(name, 1.0)


# In a confined aisle let trailing fabric draw in first. Keep the front
# long enough to bridge a raised knee. Smooth out again past the obstacle.
func passage(support: Pose.Support, compression: Vector2) -> void:
	if support == Pose.Support.TRAINER and Fit.TRAINER.has(_slug):
		_tailor(Fit.TRAINER[_slug] * pose.mix)
	if compression.is_zero_approx():
		return
	for name in _panels:
		if not pose.turns.has(name):
			continue
		var part := _parts[name]
		var back := part.begins_with("B") or pose.rest[name].z < pose.rest.Hip.z - .055
		var front := part.begins_with("F") and part.length() < 3
		var allowance := .165 if back else (.23 if front else lerpf(.214, .178, pose.mix))
		if support in [Pose.Support.BIKE, Pose.Support.TRAINER]:
			allowance = .39
		elif support == Pose.Support.BED:
			allowance = .164 if back else (.276 if front else .21)
			if front and _panels[name] > .55:
				allowance += .25 * smoothstep(0, .77, pose.mix)
			if back and _slug == "symboli-rudolf":
				allowance = lerpf(.24, .164, compression.y * pose.mix)
		elif support == Pose.Support.NARROW_AISLE:
			allowance = .175 if front else (.104 if back else .13)
			if part in ["L", "R"]:
				allowance = .096
			if _slug == "special-week" and not back and not front:
				# A tight side seam needs its full length between pulls.
				var room := 1.0 - smoothstep(.13, .84, pose.mix)
				allowance = lerpf(allowance, .212, room)
				var side := 1.0 if part.ends_with("L") else -1.0
				pose.turns[name] = Quaternion(Vector3.BACK, side * .074 * room * compression.x) * pose.turns[name]
		elif _slug == "hishi-akebono" and part in ["L", "R"]:
			allowance = .096
		var length := maxf(.1, _panels[name])
		var gather := lerpf(1.0, clampf(allowance / length, .15, 1.0), compression.y if back else compression.x)
		if gather < pose.gathers.get(name, 1.0):
			pose.gathers[name] = gather
