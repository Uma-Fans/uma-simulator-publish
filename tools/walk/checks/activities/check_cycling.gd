## Real input and equipment, with a repeatable test road above the campus.
## Run at --headless --fixed-fps 60. Add -- --all-rigs for the full roster.
extends "res://tools/walk/walk_driver.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")
const MotionCase := preload("res://tools/walk/checks/activities/motion_case.gd")
const Record := preload("res://tools/walk/motion/record/activity_record.gd")
const Riding := preload("res://game/main/activities/cycling/riding.gd")
const Geometry := preload("res://game/main/activities/cycling/cycle_geometry.gd")
const Pool := preload("res://game/main/activities/swimming/pool.gd")
const Workout := preload("res://game/main/career/workouts/workout.gd")
const Venue := preload("res://game/main/career/workouts/venue_data.gd")
const DT := 1.0 / 60.0
const START := Vector3(0, 60.002, 0)
const FAST := 14.5
const CRUISE := 8.0
var ride: Riding
var record := Record.new()
var motion: MotionCase
var grip_error := 0.0
var sole_error := 0.0
var dab_error := 0.0
var wrist_peak := 0.0
var knee_range := Vector2(INF, 0)


func _run() -> void:
	_start_game()
	ride = player.activity.riding
	motion = MotionCase.new(player, record, [], false, _check)
	_road()
	await _ticks(15)
	if await _mount(false):
		var rack := player.position
		_east_circuit(false)
		player.position = rack
		player.facing.rotation.y = PI
		_east_circuit(true)
		player.position = START
		player.facing.rotation.y = PI
		player.orbit.rotation.y = 0
		_key(KEY_W, true)
		await _ticks(143)
		_key(KEY_W, false)
		_check(absf(ride.speed - CRUISE) < .01 and absf(player.position.x) < .1,
				"W rides out at cruise speed")
		_controls()
		_steering()
		_hazards()
		await _rigs()
		await _park()
	if not player.roster.is_empty():
		player.select_character(0)
	if await _mount(true):
		_trainer()
		await _rigs()
		await _park()
	record.report()
	print("Peak hand %.4f mm, sole %.4f mm" % [grip_error * 1000, sole_error * 1000])
	_check(not record.invalid and record.peaks.size() == 2, "finite skeleton samples on both bikes")
	for clip in record.peaks:
		_check(record.peaks[clip][0] < 20.0, clip + " joint change below 20 degrees per tick")
	_check(grip_error < .001 and sole_error < .001, "all loaded contacts within 1 mm")
	print("Peak wrist %.2f°, loaded knee %.3f–%.3f, support toe %.4f mm" % [
			wrist_peak, knee_range.x, knee_range.y, dab_error * 1000])
	_check(wrist_peak < 12, "gripping hand follows forearm")
	_check(knee_range.x > .10 and knee_range.y < .16, "pedalling knees track outside frame")
	_check(dab_error < .001, "support toe within 1 mm of wheel contact plane")
	print("Cycling %d/%d passed" % [checks - failed, checks])
	quit(1 if failed else 0)


func _mount(fixed: bool) -> bool:
	player.reset_position()
	player.position = Vector3(163.58, .055, -53.486) if fixed else Vector3(49.0085, .09, -38.89)
	player.facing.rotation.y = -PI / 2 if fixed else 0.0
	await _ticks(10)
	_tap(KEY_E)
	await _ticks(45)
	_check(ride.mounted() and ride.bike.stationary == fixed, "E takes the selected bike")
	if not ride.mounted():
		return false
	var hint := ride.hint()
	var hud := player.get_node("../HUD/Guide")
	var expected_key := "campus.hint.pedal" if fixed else "campus.hint.steer"
	_check(hud._span(hint, 16, true) <= 530, "hint fits motion bar at full font size")
	_check(hint == I18n.t(expected_key, ["E"]), "controls visible on this bike")
	return true


func _road() -> void:
	_box(Vector3(0, 59.5, -140), Vector3(120, 1, 360))
	_box(Vector3(20, 61, -15.01), Vector3(10, 2, .02))
	_box(Vector3(35, 60.09, -14), Vector3(5, .18, 12))
	_box(Vector3(35, 60.09, -26), Vector3(5, .18, 12))
	_box(Vector3(35, 60.18, -38), Vector3(5, .36, 12))
	for i in 5:
		var height := .16 * (i + 1)
		_box(Vector3(-44, 60 + height / 2, -8 - i * .46), Vector3(6, height, .46))
	_box(Vector3(-44, 60.4, -20.3), Vector3(6, .8, 20.46))
	_box(Vector3(48, 62, -22.01), Vector3(6, 4, .02))
	var ramp := _box(Vector3(48, 61.25, -18), Vector3(6, .5, 20))
	ramp.rotation.x = atan(.15)


func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	body.position = at
	root.add_child(body)
	return body


func _left(down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _step(frames: int, direction := Vector3.FORWARD) -> void:
	for i in frames:
		ride.tick(DT, Vector2.ZERO, direction)


# Compare the actual crank and rotating mesh over the same interval.
func _rates() -> Vector2:
	var total := Vector2.ZERO
	var wheel: Node3D = ride.bike.get_node("FRONT")
	for i in 15:
		var crank := ride.crank
		var before := wheel.basis
		_step(1)
		total += Vector2(angle_difference(crank, ride.crank), before.get_rotation_quaternion().angle_to(
				wheel.basis.get_rotation_quaternion()))
	return total * (60.0 / (TAU * 15 * DT))


func _curve(target: float, ticks: int, max_step: float, label: String) -> void:
	var smooth := true
	var elapsed := 0
	for i in ticks:
		var before := ride.speed
		_step(1)
		smooth = smooth and absf(ride.speed - before) <= max_step * DT + .001 \
				and absf(ride.speed - target) <= absf(before - target) + .001
		if absf(ride.speed - target) > .001:
			elapsed += 1
	_check(smooth and absf(ride.speed - target) < .01, label + " ends at " + str(ride.speed))
	print("%s  %.2f s  %.2f m/s" % [label, (elapsed + 1) * DT, ride.speed])


func _controls() -> void:
	var cruise := _rates()
	var wind := ride._wind
	_accelerate(true)
	_curve(FAST, 135, 6, "RMB sprint")
	var sprint := _rates()
	print("Road rpm at cruise / sprint (crank, wheel) ", cruise, " / ", sprint)
	_check(sprint.x > cruise.x * 1.2 and sprint.y > cruise.y * 1.7, "faster crank and wheels")
	_check(ride._rise > .8 and ride._effort > .9 and ride._wind > wind + .3, "standing against the wind")
	_accelerate(false)
	_step(24)
	var coast := FAST - ride.speed
	_check(coast > .5 and coast < 2, "release coasts without snapping back")
	_curve(CRUISE, 160, 3, "coast after 0.4 s")
	_key(KEY_SHIFT, true)
	_curve(FAST, 135, 6, "Shift sprint")
	_key(KEY_SHIFT, false)
	_left(true)
	_step(24)
	print("0.4 s speed loss: coast %.2f, brake %.2f m/s" % [coast, FAST - ride.speed])
	_check(FAST - ride.speed > 2.0 * coast, "LMB brakes harder than coast")
	_accelerate(true)
	_curve(2.4, 130, 11.5, "LMB overrides RMB after 0.4 s")
	_check(ride.mounted() and ride._rise < .02 and ride._effort < .16, "easy rolling without dismount")
	_left(false)
	_curve(FAST, 190, 6, "resume sprint")
	_accelerate(false)
	_key(KEY_SPACE, true)
	_curve(2.4, 130, 11.5, "Space brake")
	_step(42, Vector3.ZERO)
	_check(ride.speed == 0.0 and ride.dab == 1.0 and ride.mounted(), "Space plants a foot without parking")
	_step(105)
	_check(ride.speed == 2.4 and ride.dab == 0.0, "ride away slowly with brake still held")
	_key(KEY_SPACE, false)
	_step(145)
	_check(ride.speed == CRUISE and ride.dab == 0.0, "recover cruise and both pedals")
	var crank := ride.crank
	var here := player.position
	_step(12, Vector3.ZERO)
	_check(ride.crank == crank and here.distance_to(player.position) > 1, "freewheel with feet still")
	var edit := LineEdit.new()
	root.add_child(edit)
	edit.grab_focus()
	_accelerate(true)
	_key(KEY_SPACE, true)
	var prior := ride.speed
	_step(12)
	_check(edit.has_focus() and absf(prior - ride.speed - .8) < .01, "typing suppresses both modifiers")
	edit.free()
	_key(KEY_SPACE, false)
	_step(140)
	_check(ride.speed == FAST, "sprint available again outside training")
	_accelerate(false)


func _east_circuit(sprint: bool) -> void:
	# Use the mounted bike at the actual rack. Aim for each mark as in
	# the career driver, including the sharp first turn out of the aisle.
	var career := player.get_node("../Career")
	var field := Workout.new()
	field.exercise = Workout.Route.new()
	field.exercise.kind = "Cycling"
	field.exercise.layout = Venue.CURRENT
	field.exercise.player = player
	field.hud.exercise = field.exercise
	field.add_child(field.hud)
	field.add_child(field.partners)
	root.add_child(field)
	career.field = field
	var peak := 0.0
	var crossed := 0
	_accelerate(sprint)
	for mark: Dictionary in Venue.CURRENT.cycle.marks:
		var goal := Vector3(mark.x, mark.y, mark.z)
		for i in 360:
			var offset := (goal - player.position).slide(Vector3.UP)
			if offset.length() < Venue.CURRENT.cycle.motion.radius:
				crossed += 1
				break
			_step(1, offset.normalized())
			peak = maxf(peak, ride.speed)
	print("East circuit %d marks, %.2f m/s peak" % [crossed, peak])
	_check(crossed == 6 and peak >= CRUISE and peak <= Venue.CURRENT.cycle.motion.speed,
			"reach start and all five east gates at the timed venue limit, got %d at %s" % [crossed, player.position])
	_accelerate(false)
	career.field = null
	field.free()
	_step(180, Vector3.ZERO)


func _steering() -> void:
	player.position = START
	_accelerate(true)
	var peak := 0.0
	var previous := 0.0
	var smooth := true
	for i in 34:
		var yaw: float = player.facing.rotation.y
		_step(1, Vector3.RIGHT)
		var rate := angle_difference(yaw, player.facing.rotation.y) / DT
		smooth = smooth and absf(rate - previous) < .43 and absf(ride._bank) <= .381
		peak = maxf(peak, absf(rate))
		previous = rate
	print("Fast corner %.2f rad/s peak, %.2f degrees, %.2f m/s" % [peak, rad_to_deg(ride._bank), ride.speed])
	_check(smooth and peak < 2.1 and absf(ride._bank) > .26 and previous * ride._bank < 0,
			"progressive turn and inward lean")
	_check(ride.speed > 8 and ride.speed < FAST - 1, "tight turns shed speed without spinning")
	_accelerate(false)
	_key(KEY_SPACE, true)
	_step(110, Vector3.RIGHT)
	var yaw: float = player.facing.rotation.y
	_step(30, Vector3.BACK)
	_check(absf(angle_difference(yaw, player.facing.rotation.y)) > peak * .5, "tighter low speed turn")
	_key(KEY_SPACE, false)
	_accelerate(true)
	_step(270)
	_check(ride.speed == FAST and absf(ride._bank) < .01, "straighten and regain top speed")


func _hazards() -> void:
	# Keep the sprint controls down even after the front tyre stops.
	player.position = START + Vector3.RIGHT * 20
	var worst := 0.0
	var closest := INF
	for i in 140:
		var prior := ride.speed
		_step(1)
		worst = maxf(worst, (prior - ride.speed) / DT)
		closest = minf(closest, player.position.z + 15.0 - .875 * player.gait.pose.size)
	print("Thin wall clearance %.3f m, peak braking %.2f m/s²" % [closest, worst])
	_check(closest > .02 and closest < .3 and ride.speed == 0 and worst < 14,
			"brake before a 2 cm wall, no tyre penetration or creep")
	var tall: int = player.roster.find("hishi-akebono")
	if tall >= 0:
		player.select_character(tall)
		var clear := true
		for i in 70:
			_step(1, Vector3.LEFT)
			var nose: Vector3 = player.position + player.facing.basis.z * .875 * player.gait.pose.size
			clear = clear and nose.z > -15
		_check(clear and player.position.x < 19, "steer away after switching to a longer bike")
		player.select_character(0)
		_step(100, Vector3.ZERO)
	player.position = Vector3(20, START.y, -14.45)
	player.facing.rotation.y = PI / 2
	_step(45)
	var tyre: Vector3 = player.position + player.facing.basis.z * .875 * player.gait.pose.size
	_check(tyre.z > -15, "steering in place keeps tyre outside adjacent wall")
	_step(60, Vector3.BACK)
	_check(player.position.z > -14, "steer away from a close wall")
	player.position = START
	_step(270)
	player.position = START + Vector3.RIGHT * 35
	var lowest := ride.speed
	for i in 164:
		_step(1)
		lowest = minf(lowest, ride.speed)
	_check(lowest > 13.5 and player.position.z < -38 and absf(player.position.y - 60.36) < .02
			and player.is_on_floor(), "cross two kerbs and a flush seam at speed")
	player.position = START + Vector3.LEFT * 44
	_step(70)
	_check(player.position.z < -14 and player.position.y > 60.78 and player.is_on_floor(),
			"clear successive 16 cm treads, got " + str(player.position))
	player.position = START + Vector3.RIGHT * 48
	_step(72)
	_check(player.position.z < -16 and player.position.y > 61.15 and player.is_on_floor(), "follow a 15% grade")
	_step(110)
	_check(ride.speed == 0 and player.position.z > -21.1 and player.position.z < -20.6, "stop on grade before wall")
	player.position = START
	_step(210)
	_pool_edges()


func _pool_edges() -> void:
	# Use the real pool logic on a long unobstructed approach at deck height.
	var pool: Pool = player.activity.pool
	var original := pool.basin
	var basin := MeshInstance3D.new()
	basin.position = Vector3(-20, START.y - Pool.DECK, -15 - Pool.HALF.z)
	root.add_child(basin)
	pool.basin = basin
	player.position = START + Vector3.LEFT * 20
	var dry := true
	var entry := ride.speed
	for i in 140:
		_step(1)
		dry = dry and not pool.inside(player.position, .875 * player.gait.pose.size)
	print("Pool entry %.2f m/s, stopped %.3f m from water" % [entry, 15 + player.position.z])
	_check(entry > 14 and dry and ride.speed == 0 and player.position.z < -13.5, "keep both wheels on deck")
	player.position = START
	_step(210)
	var corner := Vector3(-20 - Pool.HALF.x, START.y, -15)
	var cut := Vector3(1, 0, 1).normalized()
	player.position = corner + Vector3(-3, 0, -4)
	player.facing.rotation.y = PI * .25
	for i in 90:
		_step(1, cut)
		dry = dry and not pool.inside(player.position, .875 * player.gait.pose.size)
	_check(dry and ride.speed == 0, "do not cut across a pool corner when the far end of the ray is dry")
	pool.basin = original
	basin.free()
	player.facing.rotation.y = PI
	player.position = START
	_step(210)
	player.position = Vector3(144, 1.73, -42.8)
	var top := ride.speed
	for i in 70:
		_step(1)
		dry = dry and not pool.inside(player.position, .875 * player.gait.pose.size)
	_check(top == FAST and dry and ride.speed == 0 and player.is_on_floor(),
			"stop on the actual north pool deck at " + str(player.position))
	_accelerate(false)
	player.position = START


func _trainer() -> void:
	var start := player.position
	_step(125)
	var cruise := _rates()
	var effort := ride._effort
	_key(KEY_SHIFT, true)
	_step(115)
	var sprint := _rates()
	_check(sprint.x > cruise.x * 1.5 and ride._effort > effort + .35 and ride._rise > .8,
			"Shift stands on the pedals and increases load")
	_key(KEY_SPACE, true)
	_curve(2.6, 110, 11.5, "Space overrides Shift on trainer")
	var easy := _rates()
	print("Trainer crank rpm %.1f / %.1f / %.1f" % [easy.x, cruise.x, sprint.x])
	_check(easy.x > 0 and easy.x < cruise.x * .6 and ride._effort < .15 and ride._rise < .02,
			"trainer recovers under a light load")
	_key(KEY_SHIFT, false)
	_key(KEY_SPACE, false)
	_accelerate(true)
	_step(140)
	_check(ride.speed == 10.4 and ride._rise > .8, "RMB also sprints indoors")
	_left(true)
	_step(105)
	_check(ride.speed == 2.6 and ride.mounted(), "LMB priority indoors")
	_left(false)
	_accelerate(false)
	_check(start.distance_to(player.position) < .002 and ride._wind == 0.0 and ride._bank == 0.0
			and ride.dab == 0.0, "level frame, no displacement, wind or planted foot")


func _rigs() -> void:
	var fixed := ride.bike.stationary
	var all := "--all-rigs" in OS.get_cmdline_user_args()
	var names := PackedStringArray()
	var sizes := Vector2(INF, 0.0)
	for slug: String in player.roster:
		if all or slug in ["tamamo-cross", "special-week", "hishi-akebono"]:
			names.append(slug)
	if names.size() < 2:
		names = player.roster.slice(0, 3)
	if names.is_empty():
		names.append("practice")
	var reached_sprint := true
	var braked := true
	var lean_gain := INF
	var hip_travel := INF
	for slug in names:
		if slug != "practice":
			player.select_character(player.roster.find(slug))
		if not fixed:
			player.position = START
		var size: float = player.gait.pose.size
		sizes.x = minf(sizes.x, size)
		sizes.y = maxf(sizes.y, size)
		record.bind(player.model, player.gait.pose, slug, "", false)
		record.begin("trainer" if fixed else "road")
		_accelerate(true)
		var sprint := Vector2.ZERO
		for i in 420:
			if i == 250:
				reached_sprint = reached_sprint and ride.speed == (10.4 if fixed else FAST) and ride._rise > .8
			if i == 285:
				_left(true)
			if i == 380:
				_left(false)
				_accelerate(false)
			var direction := Vector3.FORWARD if i < 250 or i >= 285 else Vector3.LEFT
			_step(1, direction if i < 380 else Vector3.ZERO)
			_contacts()
			# Compare settled sprint and slow cadence before releasing input.
			if i == 225 or i == 378:
				var hip := motion._marker("Hip")
				var torso := motion._marker("Neck") - hip
				var angle := rad_to_deg(atan2(torso.z, torso.y))
				if i == 225:
					sprint = Vector2(angle, hip.z / size)
				else:
					braked = braked and ride.speed == (2.6 if fixed else 2.4)
					lean_gain = minf(lean_gain, sprint.x - angle)
					hip_travel = minf(hip_travel, sprint.y - hip.z / size)
		braked = braked and ride.dab == (0.0 if fixed else 1.0)
		await physics_frame
		_contacts()
	print("%s rigs %d, scale %.4f–%.4f" % ["Indoor" if fixed else "Road", names.size(), sizes.x, sizes.y])
	print("Minimum sprint to brake change %.2f°, hip retreat %.3f" % [lean_gain, hip_travel])
	_check(braked, "each rider brakes to slow cadence then balances at rest")
	_check(lean_gain > 6 and hip_travel > (.013 if fixed else .023), "sprint leans forward, braking sits back")
	_check(reached_sprint, "each rider reaches full standing sprint")
	_check(names.size() == 1 or sizes.y - sizes.x > .01, "multiple rider proportions")


func _contacts() -> void:
	record.capture(player.facing.global_transform)
	if not ride.mounted():
		return
	var size: float = player.gait.pose.size
	for side: String in ["L", "R"]:
		var s := 1.0 if side == "L" else -1.0
		var hand := motion._marker("Hand_Attach_" + side)
		grip_error = maxf(grip_error, hand.distance_to(Geometry.grip(s) * size))
		# The practice rig has a palm anchor but no individual fingers.
		var knuckle := "Middle_01_" + side
		var wrist := motion._marker("Wrist_" + side)
		var arm := wrist - motion._marker("Elbow_" + side)
		var palm := motion._marker(knuckle) if player.gait.pose.rest.has(knuckle) else hand
		wrist_peak = maxf(wrist_peak, rad_to_deg(arm.angle_to(palm - wrist)))
		if ride.dab == 0:
			var lateral := s * motion._marker("Knee_" + side).x / size
			knee_range.x = minf(knee_range.x, lateral)
			knee_range.y = maxf(knee_range.y, lateral)
		if s < 0 and ride.dab > 0:
			if ride.dab == 1:
				var sole := Vector3(0, -player.gait.pose.rest.Toe_R.y, .045 * size)
				dab_error = maxf(dab_error, absf(motion._marker("Toe_R", sole).y))
			continue
		var ankle := "Ankle_" + side
		var pad := Vector3(0, -player.gait.pose.rest[ankle].y, .08 * size)
		var foot := motion._marker(ankle, pad)
		var platform: Node3D = ride.bike.get_node("LEFT" if s > 0 else "RIGHT")
		var top := platform.position + Vector3.UP * Geometry.PLATFORM
		sole_error = maxf(sole_error, foot.distance_to(top * size))


func _park() -> void:
	var bike := ride.bike
	if not bike.stationary:
		player.position = START
	_accelerate(true)
	for i in 210:
		_step(1)
		_contacts()
	var top := 10.4 if bike.stationary else FAST
	_check(ride.speed == top, "reach sprint before parking")
	var here := player.position
	_key(KEY_W, true)
	_tap(KEY_E)
	var planted := 0
	var prior := ride.speed
	var smooth := true
	var stopped := -1
	for i in 200:
		await physics_frame
		if not ride.active:
			break
		_contacts()
		smooth = smooth and ride.speed <= prior and prior - ride.speed <= 11.51 * DT
		prior = ride.speed
		if ride.speed == 0.0 and stopped < 0:
			stopped = i + 1
		if ride.mounted() and ride.dab == 1.0:
			planted += 1
	_key(KEY_W, false)
	_accelerate(false)
	var travel := here.distance_to(bike.source.global_position)
	print("E from %.1f m/s: braking %.2f s, distance %.2f m, planted %d ticks" % [top, stopped * DT, travel, planted])
	_check(smooth and stopped > 50 and not ride.active and bike.source.visible and not bike.visible,
			"E brakes monotonically, then parks")
	_check(not bike.collider or (bike.collider.collision_layer == 1
			and bike.collider.global_transform.is_equal_approx(bike.source.global_transform)), "restore parked collider")
	if not bike.stationary:
		_check(planted >= 3 and travel > 8 and travel < 12, "controlled stop and weight transfer")
