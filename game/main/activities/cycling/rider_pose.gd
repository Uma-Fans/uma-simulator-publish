extends RefCounted

const Curves := preload("res://game/main/animation/baked/motion_curves.tres")
const CycleGeometry := preload("res://game/main/activities/cycling/cycle_geometry.gd")
const RidePace := preload("res://game/main/activities/cycling/ride_pace.gd")
const Pose := preload("res://game/main/animation/pose.gd")


# Both the campus rider and the workout partners lean about the shared
# wheel line. A stationary frame supplies zero speed here.
static func corner(bank: float, speed: float, yaw_rate: float, delta: float) -> float:
	var limit := lerpf(.24, .38, smoothstep(RidePace.EASY, RidePace.SPRINT, speed))
	var target := clampf(-atan(yaw_rate * speed / 9.81), -limit, limit)
	var turn := lerpf(bank, target, 1.0 - exp(-8.0 * delta))
	return 0.0 if absf(turn) < .001 else turn


static func ride(pose: Pose, crank: float, mount: float, wind := 0.0, effort := .0,
		bank := .0, approach := 0.0, setback := 0.0, rise := 0.0, dab := 0.0, settle := 0.0) -> void:
	var lift := sin(PI * mount)
	var turn := fposmod(crank / TAU, 1.0)
	pose.motion = Pose.Motion.BIKE
	pose.progress = turn
	pose.effort = wind
	pose.impact = effort
	pose.pedal_load = rise - dab
	pose.lateral = bank
	var rock := Curves.sample(Curves.PEDAL, turn) * mount
	# Effort fades before the bicycle loses speed. Use the smooth load
	# and air speed together to brace when easing off outdoors.
	var brace := smoothstep(.03, .20, wind) * (1.0 - smoothstep(.13, .40, effort)) * (1.0 - dab)
	var drive := rise * effort
	var pull := sin(crank - .27) * drive
	var breath := sin(4.1 * pose.clock) * (.013 - .005 * effort) * mount
	var seat := CycleGeometry.SADDLE + Vector3(.01 * lift, .105 + .146 * lift, .02 - .064 * lift)
	seat.x += .012 * sin(crank) * effort
	seat.y += effort * (.009 + .008 * sin(2 * crank))
	seat += Vector3(.014 * sin(crank), .042, .018) * rise
	seat += Vector3(-.059, -.022, .055) * dab
	seat.z -= .014 * brace
	seat.y += .004 * settle
	pose.shift = seat * pose.size - pose.rest.Hip
	var lean := .68 + .14 * effort + .035 * lift + .052 * rise - .084 * dab + .032 * settle
	lean += .086 * drive - .061 * brace + breath
	var look := -.81 * bank
	pose.attend(3.16 * look, -.67 * lift - .32 * dab - .12 * brace + .065 * drive, pose.mix)
	pose.perk = .17 * brace - .24 * drive + .058 * pull
	pose.blink_guard = .55 * drive * pose.mix
	pose.turns.Hip = Quaternion.from_euler(Vector3(.22 * lean, -.42 * rock.y, -rock.x))
	pose.turns.Waist = Quaternion.from_euler(Vector3(.40 * lean, .49 * rock.y - .025 * pull, .95 * rock.x - .034 * pull))
	pose.turns.Spine = Quaternion.from_euler(Vector3(.23 * lean, .47 * rock.y + .049 * pull, .72 * rock.x - .042 * pull))
	pose.turns.Chest = Quaternion.from_euler(Vector3(.15 * lean,
			.51 * rock.y + .032 * pull, .61 * rock.x + .016 * pull - .16 * bank))
	pose.turns.Neck = Quaternion.from_euler(Vector3(-.52 * lean,
			-.63 * rock.y + .60 * look - .038 * pull, .021 * pull + rock.z - .42 * bank))
	pose.turns.Head = Quaternion.from_euler(Vector3(-.28 * lean,
			-.37 * rock.y + .40 * look - .018 * pull, .036 * pull - .24 * bank))
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		pose.turns["Shoulder_" + side] = Quaternion.from_euler(Vector3(.025 * effort,
				-s * (.11 + .038 * effort + .035 * brace) + .041 * pull,
				s * .052 - .037 * sin(crank) - .039 * pull + s * .092 * lift))
	pose.sculpt(&"bike", turn, mount)
	pose.sculpt(&"mount", mount, lift)
	pose.sculpt(&"balance", dab, dab)
	pose.sculpt(&"drive", turn, rise)
	# Finish the side-step before crossing the top tube. Solve from the
	# final pelvis, so the near hand can settle while the far foot clears.
	var across := lift / maxf(.19, mount)
	var step := Vector3(approach * .224, .068, -.095) * lift * pose.size
	step += Vector3(approach * .232, .012, -.085) * across * pose.size
	step.z += maxf(-.32, setback) * smoothstep(.41, .83, mount)
	step *= 1.0 - smoothstep(.66, 1.0, mount)
	pose.shift += step
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var near := s * approach > 0
		var grip := smoothstep(.53 if near else .64, .91 if near else .97, mount)
		var load := smoothstep(.68 if near else .76, .98, mount)
		var pedal := CycleGeometry.pedal(s, crank) * pose.size
		if s * (approach if approach else 1.0) < 0:
			pedal += Vector3(s * .13, .22, .10) * lift * pose.size
		# Rotate about the ball of the foot. The pedal stays level while
		# the heel lifts through bottom dead centre and rolls over the top.
		var pitch := .092 - .166 * s * cos(crank - .21) + .029 * sin(2.0 * crank)
		var shoe := Quaternion(Vector3.RIGHT, pitch)
		var pad := Vector3(0, -pose.rest["Ankle_" + side].y, .08 * pose.size)
		var goal := pedal - shoe * pad
		var bend := pitch * .57
		if s < 0 and dab > 0.0:
			# Take the foot outwards around the pedal before extending it.
			var boot := "Ankle_" + side
			var plant := Quaternion(Vector3.RIGHT, .43)
			var toe := pose.toe_anchor(side, pose.rest[boot], plant, .29)
			toe.x = -.246 * pose.size
			toe.z += .024 * pose.size
			goal = goal.lerp(toe, dab) + Vector3(-.049, .048, 0) * sin(PI * dab) * pose.size
			shoe = shoe.slerp(plant, dab)
			bend = lerpf(bend, .29, dab)
		pose.leg(side, goal + step * (1.0 - load), shoe, (.15 + .21 * lift) * s)
		pose.turns["Toe_" + side] = Quaternion(Vector3.LEFT, bend)
		# Lower the elbows and align the hand to the forearm before
		# solving again around the fixed grip centre.
		var pole := Vector3(1.0, .32 - grip * (.46 - .11 * drive), .27)
		var pitch_hand := .33 + .14 * grip - .045 * effort
		pose.grasp(side, s, CycleGeometry.grip(s) * pose.size + step * (1.0 - grip), pitch_hand,
				pole, .095 * grip, .68 * grip)
		var arm := "Arm_" + side
		# Lead with the near hand. Let the far hand wrap a moment later.
		var reach := (.26 if near else .42) * lift * (1.0 - grip)
		pose.turns[arm] = Quaternion(Vector3.BACK, s * reach) * pose.turns[arm]
		pose.fingers(side, s, 1.07 - 1.36 * reach)
		# Leave the index finger a little open until slowing down.
		pose.turns["Index_01_" + side] *= Quaternion(Vector3.BACK, s * grip * (.29 - .22 * brace))
		pose.turns["Index_02_" + side] *= Quaternion(Vector3.BACK, s * grip * (.17 - .12 * brace))
		pose.turns["Middle_01_" + side] *= Quaternion(Vector3.BACK, s * .11 * grip)
		pose.turns["Thumb_01_" + side] = Quaternion(Vector3.RIGHT, .31 * grip)
		pose.turns["Thumb_02_" + side] = Quaternion(Vector3.BACK, s * .26 * grip)
