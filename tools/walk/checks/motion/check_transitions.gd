## Sweep takeoff phase, isolate the jump clock and check the swim and bike cycles.
## --gestures tests a second input before a door reach or greeting has finished.
extends SceneTree

const Record := preload("res://tools/walk/motion/record/activity_record.gd")
const Roster := preload("res://game/main/player/character_roster.gd")
const Gait := preload("res://game/main/animation/gait.gd")
const Pose := preload("res://game/main/animation/pose.gd")
const Jump := preload("res://game/main/player/jump_motion.gd")
const Ground := preload("res://game/main/player/ground.gd")
const Travel := preload("res://game/main/player/stride_speed.gd")
const SwimPose := preload("res://game/main/activities/swimming/swim_pose.gd")
const Rider := preload("res://game/main/activities/cycling/rider_pose.gd")
const DT := 1.0 / 60
var failed := false
var peaks := {}
var trials := 0
enum Maneuver { CUT, DIAGONAL, REVERSE, SLALOM, COAST_TURN, BRAKE_TURN, COAST, BRAKE, WALL }
enum FollowUp { JUMP, ACCELERATE, REPEAT, TURN }
const CONTROL_PHASES := 16
var controls := 0
var record: Record
var dense := false
var min_roll := Vector2(INF, INF)
var max_roll := Vector2.ZERO


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var folder := args[args.find("--out") + 1] if args.has("--out") else ""
	dense = args.has("--dense")
	var gestures := args.has("--gestures")
	var roster := Roster.discover()
	if args.has("--rig"):
		var slug := args[args.find("--rig") + 1]
		roster = PackedStringArray([slug]) if roster.has(slug) else PackedStringArray()
	for slug in roster:
		var model := Roster.instantiate(slug)
		root.add_child(model)
		var gait := Gait.new()
		gait.bind(model, slug)
		if not folder.is_empty():
			record = Record.new()
			record.bind(model, gait.pose, slug, folder, true)
		if gestures:
			_gestures(gait, slug)
		else:
			_locomotion(gait, slug)
		if record:
			record.finish()
			failed = failed or record.invalid
		model.free()
	for k in peaks:
		print(k, " peak ", peaks[k])
		if peaks[k][0] >= 20:
			failed = true
	if gestures:
		print(trials, " gesture interruptions across ", roster.size(), " rigs")
	else:
		print("Peak crawl roll in degrees (hip, chest) ", min_roll, " to ", max_roll)
		print(trials, " jump and drop trials across ", roster.size(), " rigs")
		print(controls, " steering, coasting, braking and wall-stop trials")
	quit(1 if failed or roster.is_empty() else 0)


func _locomotion(gait: Gait, slug: String) -> void:
	_independence(gait, slug)
	_air(gait, slug, 0, 0)
	for speed: float in [1.6, 2, 4, 6, 8.5, 10.5, 13.5, 16.0, 18.0, Travel.MAX_RUN_SPEED]:
		for i in 12:
			_air(gait, slug, speed, i / 12.0)
	# Change controls during flight on each quarter of the stride.
	for i in 4:
		_air(gait, slug, 2, i / 4.0, Travel.ACCELERATION)
		_air(gait, slug, 6, i / 4.0, Travel.ACCELERATION)
		_air(gait, slug, 10.5, i / 4.0, -Travel.COAST)
		_air(gait, slug, 10.5, i / 4.0, -Travel.BRAKING)
		_air(gait, slug, Travel.MAX_RUN_SPEED, i / 4.0, -Travel.coast(Travel.MAX_RUN_SPEED))
		_air(gait, slug, Travel.MAX_RUN_SPEED, i / 4.0, -Travel.braking(Travel.MAX_RUN_SPEED))
	for speed: float in [2, 6, 10.5, Travel.MAX_RUN_SPEED]:
		for i: int in [0, 1, 3, 4]:
			for remaining: int in [1, 4, 8, 14]:
				_drop(gait, slug, speed, i / 6.0, remaining)
	for i in CONTROL_PHASES:
		for mode: Maneuver in Maneuver.values():
			_controls(gait, slug, i / float(CONTROL_PHASES), mode)
	_cycle(gait, slug)


func _independence(gait: Gait, slug: String) -> void:
	var jump := Jump.new()
	jump.start(0, 10.5, .61)
	jump.flight = .46
	gait.speed = 10.5
	gait.phase = .09
	gait.update(0, 10.5, jump.sample, 1.0)
	var frozen := gait.pose.turns.duplicate()
	gait.phase = .72
	gait.update(0, 10.5, jump.sample, 1.0)
	for bone in frozen:
		if not frozen[bone].is_equal_approx(gait.pose.turns[bone]):
			failed = true
			push_error("%s airborne channel %s reads the ground cycle" % [slug, bone])
	for name in ["Toe_L", "Toe_R", "Ear_03_L", "Ear_03_R", "Tail_Ctrl", "Sp_Hi_Tail0_B_04"]:
		if not frozen.has(name) or frozen[name].is_equal_approx(Quaternion.IDENTITY):
			failed = true
			push_error("%s missing secondary control %s" % [slug, name])


func _measure(gait: Gait, previous: Dictionary, key: String, detail: Array) -> void:
	var lowest := 1.0
	var bone: StringName
	for joint in gait.pose.turns:
		var old: Quaternion = previous.get(joint, Quaternion.IDENTITY)
		var dot := absf(old.dot(gait.pose.turns[joint]))
		if dot < lowest:
			lowest = dot
			bone = joint
	# Removing an optional channel returns it to rest on this tick.
	for joint in previous:
		if not gait.pose.turns.has(joint) and absf(previous[joint].w) < lowest:
			lowest = absf(previous[joint].w)
			bone = joint
	var peak := rad_to_deg(2.0 * acos(clampf(lowest, 0, 1)))
	if not peaks.has(key) or peak > peaks[key][0]:
		peaks[key] = [peak, bone] + detail


func _air(gait: Gait, slug: String, speed: float, phase: float, acceleration := 0.0) -> void:
	gait.reset()
	gait.phase = phase
	gait.speed = speed
	gait.update(0, speed)
	var jump := Jump.new()
	jump.start(0, speed, phase)
	gait.capture_departure()
	var label := "jump %.1f" % speed
	if acceleration:
		label += " at %+.1f m/s²" % acceleration
	for i in range(1, 61):
		var previous := gait.pose.turns.duplicate()
		_jump_tick(gait, jump, i, speed, acceleration)
		_measure(gait, previous, label, [slug, phase, i])
	trials += 1


func _jump_tick(gait: Gait, jump: Jump, i: int, speed: float, acceleration := 0.0) -> void:
	jump.elapsed = i * DT
	var vy := Ground.TAKEOFF - i * Ground.GRAVITY * DT
	jump.rise = jump.elapsed * (Ground.TAKEOFF - .5 * (i+1) * DT * Ground.GRAVITY)
	jump.flight = clampf(.5 - .5 * vy / Ground.TAKEOFF, 0.0, 1.0)
	if jump.rise <= 0:
		jump.landing += DT
		jump.flight = 1
	var pace := clampf(speed + acceleration * jump.elapsed, 0, Travel.MAX_RUN_SPEED)
	gait.update(DT, pace, jump.sample, jump.weight())


# The capsule has already been unsupported for ten ticks when Ground
# recognises a ledge. Land at different points in the departure blend.
func _drop(gait: Gait, slug: String, speed: float, phase: float, remaining: int) -> void:
	gait.reset()
	gait.phase = phase
	gait.speed = speed
	gait.update(0, speed)
	var jump := Jump.new()
	jump.start(0, speed, phase, true)
	gait.capture_departure()
	for i in range(1, remaining + 23):
		var previous := gait.pose.turns.duplicate()
		jump.elapsed = mini(i, remaining) * DT
		var vy := -(10 + i) * Ground.GRAVITY * DT
		jump.flight = clampf(.5 - .5 * vy / Ground.TAKEOFF, 0, 1)
		if i > remaining:
			jump.landing += DT
			jump.flight = 1.0
		gait.update(DT, speed, jump.sample, jump.weight())
		_measure(gait, previous, "drop %d" % remaining, [slug, phase, speed, i])
	trials += 1


func _cycle(gait: Gait, slug: String) -> void:
	gait.reset()
	var hip := 0.0
	var chest := 0.0
	var breath := 0.0
	for i in 141:
		var previous := gait.pose.turns.duplicate()
		var beat := i * TAU / 68.0
		gait.update(DT, 0.0, SwimPose.stroke.bind(beat, i * DT, 1.0), 1.0)
		var q := gait.pose.turns
		var trunk := q.Hip * q.Waist * q.Spine * q.Chest
		hip = maxf(hip, absf(asin((q.Hip * Vector3.RIGHT).y)))
		chest = maxf(chest, absf(asin((trunk * Vector3.RIGHT).y)))
		breath = maxf(breath, absf((trunk * q.Neck * q.Head * Vector3.BACK).x))
		if i:
			_measure(gait, previous, "crawl", [slug, i])
	var roll := Vector2(rad_to_deg(hip), rad_to_deg(chest))
	min_roll = min_roll.min(roll)
	max_roll = max_roll.max(roll)
	if hip < deg_to_rad(35) or chest < deg_to_rad(39) or chest > deg_to_rad(46) or breath < .82:
		push_error("Roll or side breath on %s" % slug)
		failed = true
	for i in 88:
		var previous := gait.pose.turns.duplicate()
		gait.update(DT, 0.0, Rider.ride.bind(i * TAU / 36, 1.0, 0.0, .75), 1.0)
		if i:
			_measure(gait, previous, "stationary", [slug, i])
	gait.reset()
	for i in gait.pose.rig.get_bone_count():
		var rig := gait.pose.rig
		if not rig.get_bone_pose_scale(i).is_equal_approx(rig.get_bone_rest(i).basis.get_scale()):
			push_error("Panel did not unfold after dismount on %s" % slug)
			failed = true
			break


# Start on either leg and at both ends of the flight arc. Change the
# actual input vector, letting the normal steering and braking code drive
# the torso. The full-stop case simulates the loss of speed against a wall.
func _controls(gait: Gait, slug: String, phase: float, mode: Maneuver) -> void:
	gait.reset()
	var label: String = Maneuver.keys()[mode].to_lower()
	# Export one complete example per manoeuvre, or all initial phases
	# when probing a narrow clearance near a particular contact.
	var export_pose := record != null and (dense or phase == .5625)
	if export_pose:
		record.begin(label + ("-%02d" % roundi(phase * CONTROL_PHASES) if dense else ""))
	controls += 1
	var travel := Travel.new()
	var facing := Node3D.new()
	var velocity := Vector3.BACK * Travel.MAX_RUN_SPEED
	gait.phase = phase
	gait.speed = velocity.length()
	gait.update(0, gait.speed)
	var coast := mode in [Maneuver.COAST, Maneuver.COAST_TURN]
	for i in (225 if coast else 125):
		var direction := Vector3.BACK
		var accelerating := i == 0
		if i > 0:
			var side := Vector3.LEFT if i < 18 else Vector3.RIGHT
			accelerating = i < 54
			match mode:
				Maneuver.CUT:
					direction = side
				Maneuver.DIAGONAL:
					direction = (side + Vector3.BACK).normalized()
				Maneuver.REVERSE:
					direction = Vector3.FORWARD if i < 30 else Vector3.BACK
				Maneuver.SLALOM:
					direction = Vector3.LEFT if i % 16 < 8 else Vector3.RIGHT
				Maneuver.COAST_TURN:
					direction = side
					accelerating = i < 21
				Maneuver.BRAKE_TURN:
					direction = side
					accelerating = i < 16
				Maneuver.COAST, Maneuver.BRAKE, Maneuver.WALL:
					accelerating = false
			if not accelerating and not coast:
				direction = Vector3.ZERO
		var heading := facing.rotation.y
		velocity = travel.motion(direction, velocity, facing, DT, false, accelerating)
		if mode == Maneuver.WALL and i >= 1:
			velocity = Vector3.ZERO
		var previous := gait.pose.turns.duplicate()
		gait.update(DT, velocity.length(), Callable(), 0, angle_difference(heading, facing.rotation.y) / DT)
		_measure(gait, previous, label, [slug, phase, i])
		if export_pose:
			facing.position += velocity * DT
			record.capture(facing.transform, {"speed":velocity.length()})
	var goal := Travel.WALK_SPEED if coast else 0.0
	if absf(velocity.length() - goal) > .01:
		push_error("%s failed to settle after %s" % [slug, label])
		failed = true
	facing.free()


# Model the relative handle or classmate position while isolating the exact
# input tick. The campus tests cover the real moving panel and NPC response.
func _gestures(gait: Gait, slug: String) -> void:
	var facing := Node3D.new()
	var target := Node3D.new()
	root.add_child(facing)
	root.add_child(target)
	for wave in [false, true]:
		for mode: FollowUp in FollowUp.values():
			for tick: int in [8, 13, 17, 23, 30]:
				for start: float in [0.0, Travel.WALK_SPEED]:
					_interrupt(gait, slug, facing, target, wave, mode, tick, start)
	facing.free()
	target.free()


func _interrupt(gait: Gait, slug: String, facing: Node3D, target: Node3D,
		wave: bool, mode: FollowUp, tick: int, start: float) -> void:
	gait.reset()
	gait.speed = start
	gait.update(DT, start)
	facing.transform = Transform3D.IDENTITY
	target.position = Vector3(-.65, 0, 2.65) if wave else Vector3(-.38, 1.20, .73)
	var label := ("wave_" if wave else "door_") + String(FollowUp.keys()[mode]).to_lower()
	if record:
		record.begin("%s-%02d-%d" % [label, tick, start])
	var jump := Jump.new()
	var speed := start
	for i in 100:
		if i == 0 or (i == tick and mode == FollowUp.REPEAT):
			if i > 0:
				target.position.x *= -1.0
			if wave:
				gait.gesture.greet(facing, target)
			else:
				gait.gesture.reach(facing, target, Vector3.ZERO, i > 0)
		var previous := gait.pose.turns.duplicate()
		var yaw := facing.rotation.y
		if i >= tick:
			if mode == FollowUp.TURN:
				facing.rotation.y = minf(PI, yaw + 16 * DT)
			if mode == FollowUp.ACCELERATE:
				speed += Travel.pull(speed) * DT
		facing.position += facing.basis.z * speed * DT
		if mode == FollowUp.JUMP and i >= tick and i < tick + 60:
			if i == tick:
				jump.start(0, speed, gait.phase)
				gait.capture_departure()
			_jump_tick(gait, jump, i - tick + 1, speed)
		else:
			gait.update(DT, speed, Callable(), 0, (facing.rotation.y - yaw) / DT)
		_measure(gait, previous, label, [slug, start, tick, i])
		if record:
			record.capture(facing.transform)
	if gait.gesture.kind != Gait.Gesture.Kind.NONE:
		push_error("%s retained %s after its release" % [slug, label])
		failed = true
	trials += 1
