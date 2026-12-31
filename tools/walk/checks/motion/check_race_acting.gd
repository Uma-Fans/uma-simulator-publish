## Exercise race stream cues at 60 Hz on every available skin. Optional
## --out writes the full posed skeleton and face for offline mesh checks.
extends SceneTree

const Record := preload("res://tools/walk/motion/record/activity_record.gd")
const RacePhase := preload("res://game/main/apis/race/models/RacePhase.gd")
const RunnerSnapshot := preload("res://game/main/apis/race/models/RunnerSnapshot.gd")
const RaceConstants := preload("res://game/main/apis/race/RaceConstants.gd")
const Roster := preload("res://game/main/player/character_roster.gd")
const Motion := preload("res://game/main/racing/runners/race_motion.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Athlete := preload("res://game/main/racing/runners/athlete.gd")
const Pacer := preload("res://game/main/career/workouts/field/sprint_partner.gd")
const Stride := preload("res://game/main/player/stride_speed.gd")
const DISPLAY_HZ := 60
const DT := 1.0 / DISPLAY_HZ
const FRAMES_PER_TICK := DISPLAY_HZ / RaceConstants.TICK_RATE
const LENGTH := 1200.0
const SPEED := 22.0

var record := Record.new()
var gait := Gait.new()
var motion := Motion.new()
var slug: String
var checks := 0
var failed := 0
var clips := PackedStringArray()
var model_axes := Basis.IDENTITY
var _ranges := {}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL ", slug, " ", label)


func _margins() -> void:
	var runner := _runner(7, 6.44, LENGTH, 2, .0, 60.0)
	var leader := _runner(2, 5.32, LENGTH, 1, .0)
	var start := Motion.new()
	for side: float in [-1.0, 1.0]:
		start.set_gate(7)
		start.acting.observe(runner, [runner, leader], LENGTH, side)
		_check(start.acting.place == 2 and not start.acting._margin_known and start.acting._narrow == 0,
				"provisional leader cannot determine margin")
		var winner := _runner(2, 5.32, LENGTH, 1, .0, 59.90)
		start.acting.observe(runner, [winner, runner], LENGTH, side)
		_check(is_equal_approx(start.acting._narrow, .5) and start.acting._winner_side == side,
				"official margin blends continuously and mirrors with the course")
	start.set_gate()
	_check(start.acting == null and not start._accent.is_valid(), "unseeded restart releases the old actor")


func _run() -> void:
	_margins()
	var args := OS.get_cmdline_user_args()
	var folder := args[args.find("--out") + 1] if args.has("--out") else ""
	var stress := args.has("--stress")
	if stress:
		clips = PackedStringArray(["outside", "inside", "long", "slow", "late", "second", "third"])
	if args.has("--clips"):
		clips = args[args.find("--clips") + 1].split(",")
	var roster := Roster.discover()
	if args.has("--rig"):
		var only := args[args.find("--rig") + 1]
		roster = PackedStringArray([only]) if roster.has(only) else PackedStringArray()
	for name in roster:
		slug = name
		var model := Roster.instantiate(slug)
		root.add_child(model)
		gait = Gait.new()
		gait.bind(model, slug)
		model_axes = model.global_basis.inverse() * gait.pose.rig.global_basis
		# The winner tucks the end of each thumb. Include these optional
		# channels in the recording before it samples the resting pose.
		for tip in Motion.Acting.THUMB_TIPS:
			gait.pose.turns[tip] = Quaternion.IDENTITY
		record.expression = gait.face
		record.bind(model, gait.pose, slug, folder, true)
		if clips.has("arrivals"):
			_arrivals()
		if clips.has("surge"):
			_surge()
		if clips.has("cadence"):
			_cadence()
		if clips.has("reactions"):
			_reactions()
		if clips.has("flanks"):
			_flanks()
		if _begin("gears"):
			_gears()
		if _begin("grid"):
			_grid()
		if _begin("duel"):
			_duel()
		if _begin("exchange"):
			_exchange()
		if clips.has("straight") and _begin("straight"):
			_straight()
		for entry in [["gold", 1], ["silver", 2], ["spent", 7]]:
			if _begin(entry[0]):
				_finish(entry[1])
		if _begin("photo"):
			_finish(2, false, true)
		if _begin("goal"):
			_react(false, false)
		if _begin("cheer"):
			_react(true, false)
		if _begin("resume"):
			_react(false, true)
		if _begin("peer"):
			_pass(false)
		if _begin("answer"):
			_pass(true)
		if _begin("pacer"):
			_pace(false)
		if _begin("retry"):
			_pace(true)
		if stress and _begin("second"):
			_pace(false, 1)
		if stress and _begin("third"):
			_pace(false, 2)
		for test in [["slow", 14.5, .09], ["inside", 18.0, .21], ["outside", 20.0, .53],
				["long", 22.0, .34], ["late", 27.0, .73]]:
			if stress and _begin(test[0]):
				_tape(test[1], test[2])
		record.finish()
		model.free()
	record.report()
	if not _ranges.is_empty():
		print("Ranges ", _ranges)
	# A single gate ID and identical race packets isolate the bound
	# character style from lane position, race tactics and rank.
	if roster.size() == 39:
		if _ranges.has("grid"):
			_check(_ranges.grid[1].y - _ranges.grid[0].y > .035, "individual gate breath")
		if _ranges.has("orbit"):
			var spread: Vector3 = _ranges.orbit[1] - _ranges.orbit[0]
			_check(spread.x > .10 and spread.y > .12 and spread.z > .07, "distinct smile, head and arm on the winning lap")
	for key: String in record.peaks:
		var peak: float = record.peaks[key][0]
		var steady := key in ["duel", "straight", "gears", "exchange"] or key.begins_with("near22_") or key.begins_with("cadence_")
		_check(peak <= 18.2 if steady else peak < 20, "rotation budget " + key)
	_check(not record.invalid and not roster.is_empty() and record.count > 0, "valid tracks")
	print("Race acting %d/%d passed on %d rigs" % [checks - failed, checks, roster.size()])
	quit(1 if failed else 0)


func _begin(clip: String) -> bool:
	if not clips.is_empty() and not clips.has(clip):
		return false
	_start(clip)
	return true


func _start(clip: String) -> void:
	gait.reset()
	motion = Motion.new()
	motion.set_gate(7, -1.0)
	record.begin(clip)


func _capture(m: float) -> void:
	var a := motion.acting
	record.capture(Transform3D(Basis.IDENTITY, Vector3(0, 0, m)), {
		"speed":gait.speed, "breath":gait.recovery, "opening":gait.face.opening,
		"drive":a.drive, "dip":a.dip, "glance":a.glance, "cheer":a.cheer,
		"remaining":motion.remaining()})


func _grid() -> void:
	var look := 0.0
	var blink := 0.0
	var m := 0.0
	var breath := Vector2(INF, 0.)
	for i in 237:
		if i == 132:
			motion.release(false)
		var pace := maxf(0.0, i - 132) * DT * 8.5
		m += pace * DT
		motion.animate(gait, DT, pace, .0, m)
		if motion.waiting:
			look = minf(look, gait.face.eyes.x)
			blink = maxf(blink, gait.face.lids.x)
			breath.x = minf(breath.x, gait.face.opening)
			breath.y = maxf(breath.y, gait.face.opening)
		if i == 131:
			_check(breath.y - breath.x > .25 and breath.y < .5, "inhale then settle at gate")
			_note("grid", Vector3(breath.x, breath.y, breath.y - breath.x))
			_check(look < -.8 and blink > .97 and absf(gait.face.eyes.x) < .05, "gate glance, blink, lock")
		_capture(m)


static func _runner(id: int, lane: float, metres: float, rank: int, speed: float, finish: Variant = null) -> RunnerSnapshot:
	return RunnerSnapshot.new({"runnerId": id, "lane": lane, "metres": metres, "speed": speed, "rank": rank,
			"phase": RacePhase.label(RacePhase.Value.FINAL), "hp": 100, "maxHp": 100, "spurt": false, "blocked": false,
			"active": [], "finishTime": finish})


func _observe(m: float, rank: int, lane: float, gap: float, pace := SPEED, loss := .0) -> void:
	var finish: Variant = 60.0 if rank else null
	var runner := _runner(7, 6.44, m, maxi(1, rank), 0.0 if rank else pace, finish)
	var rival := _runner(2, lane, m + gap, 2 if runner.rank == 1 else 1, pace - loss)
	motion.acting.observe(runner, [rival, runner], LENGTH, 1.0)


func _rolling(m: float) -> void:
	motion.release(true)
	motion.coast(0, SPEED, false)
	motion.animate(gait, 0, SPEED, 0, m)
	for i in 40:
		motion.animate(gait, DT, SPEED, 0, m - (40 - i) * SPEED * DT)


func _duel() -> void:
	var m := LENGTH - 180
	_rolling(m)
	var seen := 0.0
	var strongest := 0.0
	var peripheral := 0.0
	var press := .0
	for i in 171:
		if i % FRAMES_PER_TICK == 0:
			_observe(m, 0, 7.56 if i > 14 else 9.0, 1.3 - i * .015)
		motion.animate(gait, DT, SPEED, 0, m)
		if i == 14:
			_check(motion.acting.glance == 0, "no distant lane fixation")
		if i >= 75 and i <= 114:
			peripheral = maxf(peripheral, -gait.face.eyes.x)
			press = maxf(press, absf(motion.acting.glance))
		strongest = maxf(strongest, gait.pose.grit)
		seen = minf(seen, gait.face.eyes.x)
		_capture(m)
		m += SPEED * DT
	_note("duel", Vector3(peripheral, press, strongest))
	_check(peripheral > .2 and peripheral < .45 and press < .001, "peripheral recheck with head forward")
	_check(seen < -.86 and absf(gait.face.eyes.x) < .05 and strongest > .65, "rival and renewed focus")
	_check(gait.speed == SPEED and motion.speed == SPEED, "steady race speed")


# Two passes against the same runner at a relative 1.92 m/s, then a
# local acceleration. Keep the actual pace fixed to isolate the acting.
func _exchange() -> void:
	var actor := Athlete.new()
	actor.motion = motion
	var m := 400.
	actor.skill_feedback(200342, Athlete.Art.Kind.ACCELERATION, false)
	_rolling(m)
	actor.skill_feedback(200352, Athlete.Art.Kind.RECOVERY, false)
	actor.skill_feedback(100011, Athlete.Art.Kind.SIGNATURE, true)
	_check(is_inf(motion.acting._burst_age), "no attack on the grid, recovery or incoming effect")
	for i in 246:
		if i % FRAMES_PER_TICK == 0:
			var closing := i < 70
			var gap := (32 - i if closing else i - 108) * .032
			_observe(m, 0, 7.56, gap, SPEED, 1.92 if closing else -1.92)
		if i == 188 or i == 191:
			actor.skill_feedback(200342, Athlete.Art.Kind.ACCELERATION, false)
		motion.animate(gait, DT, SPEED, 0, m)
		if i == 51:
			_check(gait.face.smile > .06 and gait.pose.grit < .45, "ease on getting ahead")
		if i == 120:
			_check(gait.pose.grit > .75 and gait.face.opening < .17, "brace on losing the lead")
		if i == 136:
			_check(gait.pose.grit > .75 and gait.face.opening > .55, "answer with a longer breath")
		if i == 200:
			_check(gait.face.opening > .61 and gait.pose.grit > .4
					and is_equal_approx(motion.acting._burst_age, 13 * DT), "single accelerator attack")
		if i == 245:
			_check(gait.pose.grit < .01 and gait.face.opening < .42 and gait.speed == SPEED, "release at pace")
		_capture(m)
		m += SPEED * DT
	actor.free()


# At 2.55 strides/s the runner advances 17/400 of a stride per tick.
# Interleave twelve such sweeps. Keep the same distance to the tape and
# one adjacent rival so the spurt remains active for the entire test.
func _cadence() -> void:
	const PERIOD := 400
	const SAMPLES := PERIOD * 12
	_start("cadence_00")
	var m := 500.0
	var phases := {}
	var steady := true
	motion.release(true)
	motion.coast(0, SPEED, false)
	motion.animate(gait, 0, SPEED, 0, m)
	for i in SAMPLES + 81:
		var tick := i - 81
		if tick >= 0 and tick % PERIOD == 0:
			if tick > 0:
				record.begin("cadence_%02d" % roundi(float(tick) / PERIOD))
			# Reset the measured reference pose at each offset. The phase
			# adjustment itself must not count as a step in the animation.
			gait.phase = fposmod(gait.phase + 1.0 / SAMPLES, 1.0)
			motion.animate(gait, 0, SPEED, 0, m)
			_capture(m)
		if i % FRAMES_PER_TICK == 0:
			_observe(LENGTH - 110, 0, 7.56, sin(.012 * i))
		m += SPEED * DT
		motion.animate(gait, DT, SPEED, 0, m)
		if tick >= 0:
			phases[roundi(gait.phase * SAMPLES) % SAMPLES] = true
			steady = steady and gait.speed == SPEED and motion.speed == SPEED
			_capture(m)
	_check(steady and phases.size() == SAMPLES, "full phase coverage at 22 m/s")


# The live race updates pace every fourth display tick. A sustained
# acceleration out of a bend loads a different part of the front panels
# from either a hard launch or a steady run at the same speed.
func _surge() -> void:
	const BASE := 19.6
	const PULL := 1.07
	for side in [-1.0, 1.0]:
		_start("inside_pull" if side < 0 else "outside_pull")
		gait.phase = .0 if side < 0 else .25
		motion.release(true)
		var m := LENGTH - 348
		var pace := motion.coast(0, BASE, false)
		motion.animate(gait, 0, pace, 0, m)
		var matched := true
		for i in range(-48, 352):
			if i % FRAMES_PER_TICK == 0:
				pace = motion.coast(DT, BASE + PULL * DT * clampi(i, 0, 300), false)
				_observe(m, 0, 6.44 + side * 1.12, 4.8 - i * DT * 1.3, pace, 1.3)
			m += pace * DT
			var turn: float = side * .19 * (1.0 - smoothstep(.0, 140.0, i))
			motion.animate(gait, DT, pace, turn, m)
			matched = matched and gait.speed == pace
			if i >= 0:
				_capture(m)
		_check(matched and pace > 24 and motion.acting.drive > .1,
				"%d Hz acceleration into the final straight" % RaceConstants.TICK_RATE)


# --clips flanks shifts the instant of the pass relative to the arm swing.
# Exercise both sides on approach, mid-surge and close to the line.
func _flanks() -> void:
	const DISTANCES := [390.0, 230.0, 152.0, 63.0]
	for pace: float in [15.0, 18.0, 20.0, SPEED, 27.0]:
		var phases := 8 if pace == SPEED else 4
		for offset in phases:
			var distance: float = LENGTH - DISTANCES[offset % DISTANCES.size()]
			for side in 2:
				var sign_x := (-1.0 if side == 0 else 1.0)
				var lane := 6.44 + sign_x * 1.12
				_start("near%d_%02d" % [int(pace), 2 * offset + side])
				gait.phase = (offset + 1.0 / 3) / phases
				motion.release(true)
				motion.coast(0, pace, false)
				motion.animate(gait, 0, pace, 0, distance)
				var peak := .0
				for i in range(-48, 52):
					var m := distance + i * pace * DT
					if i % FRAMES_PER_TICK == 0:
						_observe(m, 0, lane, 1.95 - i * DT * 2.88, pace, 2.88)
					motion.animate(gait, DT, pace, 0, m)
					if i >= 0:
						peak = maxf(peak, -sign_x * motion.acting.glance)
						_capture(m)
				_check(peak > .97 and motion.acting.glance == 0 and gait.speed == pace,
						"glance and refocus on either side at %.0f m/s" % pace)


# Read the skinned rig in model space independently of the drive cue.
# A maximum in the control alone can miss a peak early in the arm swing.
func _lean() -> float:
	var rig := gait.pose.rig
	var hip := rig.get_bone_global_pose(rig.find_bone("Hip"))
	var neck := rig.get_bone_global_pose(rig.find_bone("Neck"))
	var trunk := model_axes * (neck.origin - hip.origin)
	return atan2(trunk.z, trunk.y)


# Optional --clips straight. Hold 22 m/s through a complete final straight,
# including two passes on opposite sides, several breaths and the dip.
# The 17/400 stride per physics tick visits every phase on this finer grid.
func _straight() -> void:
	const TICKS := 14 * 60
	_rolling(LENGTH - SPEED * TICKS * DT)
	var first := .0
	var second := .0
	var forward := true
	var steady := true
	var lean: Array[float] = []
	for i in TICKS + 1:
		var t := (i - TICKS) * DT
		var m := LENGTH + SPEED * t
		if i % FRAMES_PER_TICK == 0:
			# The inner runner yields at 235 m to go, the outer at 24 m.
			var row := _runner(7, 6.44, m, 1, SPEED if i < TICKS else 0.0, null if i < TICKS else 60.0)
			var inner := _runner(2, 5.32, m - 1.45 * (t + 10.7), 2, 20.55)
			var outer := _runner(11, 7.56, m - 1.02 * (t + 1.1), 3, 20.98)
			motion.acting.observe(row, [inner, row, outer], LENGTH, 1.0)
		var speed := motion.coast(0 if i == TICKS else DT, SPEED, i == TICKS)
		motion.animate(gait, DT, speed, .0, m)
		lean.append(_lean())
		steady = steady and gait.speed == SPEED and speed == SPEED
		if t < -7:
			first = maxf(first, motion.acting.glance)
		else:
			second = minf(second, motion.acting.glance)
		if LENGTH - m <= 15:
			forward = forward and motion.acting.glance == 0 and absf(gait.face.eyes.x) < .05
		_capture(m)
	_check(steady and first > .97 and second < -.97, "constant speed across two passes")
	_check(lean.find(lean.max()) == TICKS, "maximum trunk angle at the end of the straight")
	_check(forward and is_equal_approx(motion.acting.dip, 1), "forward through the line")


# Sample both directions of the ambient glance, its ramps and neutral.
# The offset is applied before the entire approach, braking and pivot.
# Write only the stop and gesture to avoid duplicating the running clips.
func _reactions() -> void:
	var offsets := [0.0, 1.8, 2.3, 3.0, 5.9, 6.5, 7.2]
	for i in offsets.size():
		_start("victory%d" % i)
		gait._time = fposmod(offsets[i] - (40 + 337) * DT, 9.2)
		_finish(1, true)
		_start("wave%d" % i)
		gait._time = fposmod(offsets[i] - 580 * DT, 9.2)
		_pace(false, i % 3, true)


func _finish(rank: int, stop_only := false, photo := false) -> void:
	_rolling(LENGTH - SPEED)
	var highest := -INF
	var lifts := 0
	var raised := false
	var hold_frames := 0
	var gathered := false
	var supported := true
	var closest := INF
	var best := 0.0
	var closed := 0.0
	var air := 0.0
	var lean: Array[float] = []
	var portrait := Vector3(0, INF, 0)
	var early := Vector3.ZERO
	for i in 453:
		var m := LENGTH + minf(0, i - 60) * SPEED * DT
		if i == 60 and rank == 2:
			var runner := _runner(7, 6.44, LENGTH, 2, .0, 60.0)
			var winner := _runner(2, 5.32, LENGTH, 1, .0, 59.965 if photo else 59.51)
			motion.acting.observe(runner, [runner, winner], LENGTH, 1.0)
		elif i % FRAMES_PER_TICK == 0 and i <= 60:
			_observe(m, rank if i == 60 else 0, 5.32, -1.1)
		var pace := motion.coast(0 if i == 60 else DT, SPEED, i >= 60)
		motion.animate(gait, DT, pace, .0, m)
		lean.append(_lean())
		if i == 60:
			_check(is_equal_approx(motion.acting.dip, 1.0) and motion.acting.place == rank, "dip at tape")
		if i == 98:
			_check(motion.acting.dip == 0.0 and gait.speed > 19, "rise during runout")
		if motion.remaining() <= 1.08 and motion.remaining() >= .34 and i > 60:
			portrait.x = maxf(portrait.x, gait.face.smile)
			portrait.y = minf(portrait.y, gait.face.opening)
			portrait.z = maxf(portrait.z, gait.face.opening)
		if i == 248:
			early = Vector3(gait.face.smile, gait.face.eyes.x, gait.face.opening)
			_note("photo" if photo else "coast%d" % rank, early)
		if i == 262 and rank == 1 and not stop_only:
			# Same instant halfway through the portrait, roughly .56 s to stop.
			var rig := gait.pose.rig
			var wrist := rig.get_bone_global_pose(rig.find_bone("Wrist_R")).origin
			var neck := rig.get_bone_global_pose(rig.find_bone("Neck")).origin
			var head := model_axes * rig.get_bone_global_pose(rig.find_bone("Head")).basis
			var forward := head * Vector3.BACK
			_note("orbit", Vector3(gait.face.smile, forward.y, (model_axes * (wrist - neck)).y / gait.pose.size))
		if i > 285:
			var rig := gait.pose.rig
			var fist := rig.get_bone_global_pose(rig.find_bone("Wrist_R"))
			var head := rig.get_bone_global_pose(rig.find_bone("Head"))
			var at := model_axes * (fist.origin - head.origin) / gait.pose.size
			highest = maxf(highest, at.y)
			if rank == 1:
				var other := rig.get_bone_global_pose(rig.find_bone("Wrist_L"))
				var left := model_axes * (other.origin - head.origin) / gait.pose.size
				var gap := at.distance_to(left)
				closest = minf(closest, at.length())
				if motion.remaining() > 0. and gap > .16 and gap < .48:
					gathered = gathered or (at.y > -.28 and left.y > -.28 and maxf(at.y, left.y) < 0.)
				if at.y > .16:
					lifts += int(not raised)
					hold_frames += 1
					supported = supported and left.y > -.36 and left.y < -.06
				raised = at.y > .16
			best = maxf(best, gait.face.smile)
			closed = maxf(closed, gait.face.lids.x)
			air = maxf(air, gait.face.opening)
		if not stop_only or i >= 260:
			_capture(m + motion.runout)
	var smile := .60 if rank == 1 else (.34 if rank <= 3 else .0)
	_check(portrait.x >= smile and (rank <= 3 or portrait.x == .0), "rank reaction during orbit")
	_check(portrait.z - portrait.y > .4, "exhale during orbit")
	_note("portraitPhoto" if photo else "portrait%d" % rank, portrait)
	if rank == 2:
		if photo:
			_check(early.x < .05 and early.y > .22 and early.z < .22 and portrait.x > .34,
					"narrow defeat pauses before podium smile")
		else:
			_check(early.x > .10 and early.y < .0 and early.z > .3, "clear second has immediate relief")
	_check(lean.find(lean.max()) == 60, "maximum trunk angle on the tape frame")
	match rank:
		1:
			_check(highest > .18 and best > .96, "raised winning fist and smile")
			_check(gathered and supported, "gather both fists then hold one near the ribs")
			_check(lifts == 1 and hold_frames >= 40 and not raised, "single sustained salute and release")
			_check(closest > .19, "saluting wrist clears the face")
		2: _check(highest < .0 and best > .7 and closed > .98, "relieved podium nod")
		_: _check(highest < .0 and best < .01 and air > .4, "tired breath")
	_check(motion.remaining() == 0 and motion.speed == 0 and motion.acting.cheer == 0, "post-race settle")


func _react(helping: bool, resume: bool) -> void:
	for i in 42:
		gait.update(DT, 0)
	var best := 0.0
	var m := 0.0
	for i in 110:
		if i == 8:
			gait.reaction.start(helping, 0.0)
		var pace := minf(2, maxf(0, i - 27) * DT * 11) if resume else 0.0
		gait.update(DT, pace)
		m += pace * DT
		best = maxf(best, gait.face.smile)
		if resume and i == 48:
			_check(gait.speed == pace and gait.face.smile < .1, "no movement lock or stale pump")
		_capture(m)
	_check(best > .79 and gait.face.smile == 0, "positive response and release")


# The same walk phase and path must continue under a staggered exchange.
func _pass(reply: bool) -> void:
	var facing := Node3D.new()
	var friend := Node3D.new()
	root.add_child(facing)
	root.add_child(friend)
	var pace := 1.55
	var side := 1.0 if reply else -1.0
	var seen := .0
	var smile := .0
	var start := -1
	for i in 120:
		facing.position.z = i * DT * pace
		friend.position = Vector3(side * 1.19, 0, 3.48 - facing.position.z)
		if i == 25:
			gait.gesture.notice(facing, friend, true, reply)
		gait.update(DT, pace)
		if start < 0 and gait.face.smile > 0:
			start = i
		smile = maxf(smile, gait.face.smile)
		seen = maxf(seen, side * gait.face.eyes.x)
		record.capture(facing.transform, {"speed":gait.speed, "peer":friend.position.z})
	_check(seen > .55 and smile > .37 and (start > 30 if reply else start <= 30), "passing nod and reply")
	_check(gait.speed == pace and gait.gesture.kind == Gait.Gesture.Kind.NONE and gait.face.smile == .0,
			"uninterrupted peer walk")
	facing.free()
	friend.free()


# Isolate the last arm sweep and early coast on either lead foot. Keep
# the whole approach for the motion test and just 84 ticks for the BVH.
func _arrivals() -> void:
	for pace: float in [14.5, 18.0, 20.0, SPEED, 27.0]:
		for index in 8:
			_start("tape%d_%d" % [roundi(pace * 10), index])
			_tape(pace, float(index) / 8.0, true)


# Enter the tape on either foot, with the finish inside a render tick.
func _tape(speed: float, offset: float, window := false) -> void:
	motion.release(true)
	gait.phase = offset
	motion.coast(.0, speed, false)
	motion.animate(gait, 0, speed, .0, LENGTH - speed * 2.0)
	var highest := .0
	var lean: Array[float] = []
	for tick in 154:
		var t := (tick - 75 + offset) * DT
		var m := LENGTH + minf(t, 0) * speed
		if tick % FRAMES_PER_TICK == 0 or tick == 75:
			_observe(m, 3 if t >= 0 else 0, 5.28, -.35, speed)
		var v := motion.coast(minf(DT, maxf(0, t)), speed, t >= 0)
		motion.animate(gait, DT, v, .0, m)
		lean.append(_lean())
		highest = maxf(highest, motion.acting.dip)
		if not window or (tick >= 33 and tick < 117):
			_capture(m + motion.runout)
	_check(lean.find(lean.max()) in [74, 75], "maximum trunk angle straddles the fractional tape")
	_check(highest > .99 and motion.acting.dip == .0, "fractional tape at %.1f m/s" % speed)


func _pace(retry: bool, lane := 0, stop_only := false) -> void:
	var actor := Athlete.new()
	root.add_child(actor)
	actor.gait = gait
	actor.runner_id = 2 + lane
	actor.position.z = [-2.9, 3.05, -4.1][lane]
	actor.rotation.y = PI * .5
	var pacer := Pacer.new(actor, lane)
	var lead := Vector3.ZERO
	var speed := 0.0
	var fast := 0.0
	var widest := 0.0
	var joy := 0.0
	var lift := -INF
	var breath := 0.0
	var split := 20
	var pulses := 0
	var lifted := false
	var regained := 0
	var stop := 100
	var smooth := true
	for i in (422 if retry else 672):
		var active := i >= 84 and (i < 130 if retry else lead.x < stop)
		var complete := not retry and lead.x >= stop
		if active:
			if i == 84:
				speed = 3.6
			speed = minf(Stride.MAX_RUN_SPEED, speed + Stride.pull(speed) * DT)
		else:
			speed = maxf(0.0, speed - Stride.braking(speed) * DT)
		lead.x += speed * DT
		if not retry and lead.x >= split and split <= stop:
			actor.gait.reaction.start(true, gait.speed)
			split += 20
		var old := actor.position.x
		pacer.step(DT, active, complete, .0, lead, speed)
		if i == 51:
			_check(actor.motion.waiting and gait.pose.shift.y < -.13, "partner coiled before start")
		if absf(old - actor.position.x) / DT > Stride.MAX_RUN_SPEED + .001:
			smooth = false
		if active:
			fast = maxf(fast, pacer.speed)
			if not retry and lead.x >= 20:
				if not lifted and gait.face.smile > .47:
					lifted = true
					pulses += 1
				elif lifted and gait.face.smile < .06:
					lifted = false
					regained += 1
			if lead.x > 40:
				widest = maxf(widest, absf(actor.position.x - lead.x))
		elif complete and i > 540:
			joy = maxf(joy, gait.face.smile)
			breath = maxf(breath, gait.recovery)
			var rig := gait.pose.rig
			var hand := rig.get_bone_global_pose(rig.find_bone("Wrist_R"))
			var clavicle := rig.get_bone_global_pose(rig.find_bone("Shoulder_R"))
			lift = maxf(lift, (rig.global_basis * (hand.origin - clavicle.origin)).y)
		if not stop_only or i >= 475:
			record.capture(actor.transform, {"speed":pacer.speed, "breath":gait.recovery,
				"runner":lead.x, "pace":speed, "opening":gait.face.opening})
	_check(smooth, "no partner teleport")
	if retry:
		_check(actor.motion.waiting and absf(actor.position.x) < .04 and actor.basis.z.x > .98, "return to saved mark")
	else:
		_check(pulses == 4 and regained == 4, "regain focus between the first four splits")
		_check(fast >= 19.95 and widest < 1.6, "partner keeps pace at 20 m/s")
		_check(joy > .94 and lift > .06 and breath > .45, "partner wave, smile, recovery")
		_check(pacer.speed == 0 and actor.position.x > 100 and actor.position.x < 115, "smooth runout")
	actor.free()


func _note(label: String, metric: Vector3) -> void:
	var pair: Array = _ranges.get(label, [metric, metric])
	pair[0] = pair[0].min(metric)
	pair[1] = pair[1].max(metric)
	_ranges[label] = pair


# Keep cadence, speed and distance from the tape matched. Only the
# observed tactics change. Then follow opposite bends and straighten.
func _gears() -> void:
	var m := 300.
	_rolling(m)
	var angles := Vector3.ZERO
	var air := Vector3.ZERO
	var aim := Vector2.ZERO
	var peak := .0
	for i in 360:
		var section := floori(i / 72.)
		if i % FRAMES_PER_TICK == 0:
			var row := _runner(7, 6.44, m, 1, SPEED)
			row.blocked = section == 1
			row.spurt = section == 2
			motion.acting.observe(row, [row], LENGTH, 1.)
		var turn := .32 if section == 3 else (-.32 if section == 4 else .0)
		motion.animate(gait, DT, SPEED, turn, m)
		m += DT * SPEED
		if i % 72 >= 25:
			if section < 3:
				angles[section] += rad_to_deg(_lean()) / 47.
				air[section] += gait.face.opening / 47.
			else:
				aim[section - 3] += gait.face.eyes.x / 47.
		var rig := gait.pose.rig
		for side in ["L", "R"]:
			var elbow := rig.get_bone_global_pose(rig.find_bone("Elbow_" + side)).origin
			var hand := rig.get_bone_global_pose(rig.find_bone("Wrist_" + side)).origin
			var finger := rig.get_bone_global_pose(rig.find_bone("Middle_01_" + side)).origin
			peak = maxf(peak, rad_to_deg((hand - elbow).angle_to(finger - hand)))
		_capture(m)
	_note("bend and wrist", Vector3(aim.x, aim.y, peak))
	_note("lean", angles)
	_note("air", air)
	_check(angles.x - angles.y > 2. and angles.z - angles.x > 1.5, "distinct lean when blocked, cruising and sprinting")
	_check(air.z - air.x > .05, "deeper breathing at speed")
	_check(aim.x > .24 and aim.y < -.24, "look through both bends")
	_check(peak < 12., "wrists follow forearms in flight")
