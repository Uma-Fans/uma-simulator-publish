extends "res://tools/walk/checks/activities/motion_case.gd"

const GRADE := .15
const RAMP_HEIGHT := 35.0

var hip_step := 0.0
var fast_step := 0.0
var pad_clearance := INF
var tread_gap := INF
var shin_gap := INF
var tread_hits := 0
var surface_ray := PhysicsRayQueryParameters3D.new()
var jump_plant := 0.0
var landing_slip := 0.0
var landing_gap := 0.0
var stair_samples := 0
var slope_samples := 0
var slope_gap := 0.0
var slope_slip := 0.0
var fast_gap := 0.0


func setup_ray() -> void:
	surface_ray.exclude = [player.get_rid()]
	surface_ray.collision_mask = player.collision_mask


func jump(speed: float) -> void:
	var clip := "jump" if speed == 0 else ("bound" if speed == 6 else "leap")
	if speed == Travel.MAX_RUN_SPEED:
		clip = "vault"
	# A level stretch of the plaza keeps the capsule on the same surface
	# before and after flight at all three speeds.
	var origin := Practice.START if clip == "vault" else Vector3(-10,.09,-56)
	if not _begin(clip, origin, Vector3.RIGHT):
		return
	for i in 8:
		_ground(Vector3.ZERO)
	gait.speed = speed
	gait.phase = .42
	var start_pads := {}
	var strike := Vector3.ZERO
	var ground_tick := -1
	for i in 83:
		if i == 12:
			player.ground.jump()
		var in_air: bool = player.ground.airborne
		_ground(Vector3.RIGHT * speed)
		if in_air and not player.ground.airborne:
			ground_tick = i
		if speed == 0:
			for side: String in ["L", "R"]:
				var toe := _sole("Toe_" + side, .045)
				if i == 11:
					start_pads[side] = toe
				elif i in [12, 13, 14] or ground_tick >= 0:
					jump_plant = maxf(jump_plant, toe.distance_to(start_pads[side]))
		elif ground_tick >= 0 and clip == "vault":
			# At 20 m/s the 0.15 m strike is shorter than a physics tick.
			if i == ground_tick:
				var pad := _sole("Toe_L" if gait.pose.lateral > 0 else "Toe_R", .045)
				var clearance := absf(pad.y - player.position.y)
				fast_gap = maxf(fast_gap, clearance)
				_check(clearance < .001, "20 m/s lead toe contact")
		elif ground_tick >= 0 and i <= ground_tick + 1:
			var lead := "L" if gait.pose.lateral > 0 else "R"
			var toe := _sole("Toe_" + lead, .045)
			if i == ground_tick:
				strike = toe
			landing_gap = maxf(landing_gap, absf(toe.y - player.position.y))
			landing_slip = maxf(landing_slip, (toe - strike).slide(Vector3.UP).length())
		record.capture(player.facing.global_transform)
	_check(ground_tick == 48, "level touchdown timing " + clip)
	_check(player.is_on_floor() and not player.ground.airborne, "complete " + clip)


func stairs(up: bool, fast := false) -> void:
	var origin := Vector3(-1.4,.17,-120) if up else Vector3(-1.4,2.45,-126.4)
	var direction := Vector3.FORWARD if up else Vector3.BACK
	var key := "upstairs" if up else "downstairs"
	if fast:
		origin.z = -117.1 if up else -127.10
		key = "flightup" if up else "flightdown"
	if not _begin(key, origin, direction):
		return
	for i in 10:
		_ground(Vector3.ZERO)
	var previous := player.position.y + _marker("Hip").y
	var pace := Travel.MAX_RUN_SPEED if fast else 2.0
	var steps := 30 if fast else (218 if up else 210)
	if fast:
		gait.speed = pace
	for i in steps:
		_ground(direction * pace)
		var hip := player.position.y + _marker("Hip").y
		if fast:
			fast_step = maxf(fast_step, absf(hip - previous))
		else:
			hip_step = maxf(hip_step, absf(hip - previous))
		previous = hip
		for side: String in ["L", "R"]:
			_stair_pad("Ankle_" + side, -.04)
			_stair_pad("Toe_" + side, .045)
			var ankle := _marker("Ankle_" + side)
			var knee := _marker("Knee_" + side)
			for fraction: float in [.12, .33, .6, .85]:
				var shin: Vector3 = player.facing.global_transform * ankle.lerp(knee, fraction)
				var radius: float = lerpf(.036, .057, fraction) * gait.pose.size
				var tread := _tread(shin.z - radius)
				if tread > 0:
					shin_gap = minf(shin_gap, shin.y - radius - (.12 + .175 * tread))
		record.capture(player.facing.global_transform)
	_check(absf(player.position.y - (2.395 if up else .1)) < .24, "stair endpoint")


# Profile of the first flight in tools/tracen/teaching/rooms.py, including the
# overhang of the front parquet edge. Use actual solved sole points.
func _tread(z: float) -> int:
	return clampi(ceili((-z - 121.4625) / .34), 0, 13)


func _stair_pad(bone: String, forward: float) -> void:
	var point := _sole(bone, forward)
	var tread := _tread(point.z)
	if tread == 0:
		return
	var surface := .12 + .175 * tread
	pad_clearance = minf(pad_clearance, point.y - surface)
	stair_samples += 1
	# Keep the design profile check independent of bevels and collision
	# mesh quantisation. Also measure the surface actually used in play.
	surface_ray.from = Vector3(point.x, surface + .04, point.z)
	surface_ray.to = Vector3(point.x, surface - .04, point.z)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(surface_ray)
	if not hit.is_empty() and hit.normal.y > .5:
		tread_hits += 1
		tread_gap = minf(tread_gap, point.y - hit.position.y)


func ramp(up: bool) -> void:
	var z := -2.0 if up else 2.0
	var origin := Vector3(0, RAMP_HEIGHT + z * GRADE + .055, z)
	var direction := Vector3.BACK if up else Vector3.FORWARD
	if not _begin("incline" if up else "decline", origin, direction):
		return
	for i in 12:
		_ground(Vector3.ZERO)
	var at := player.position
	var lean := 0.0
	var previous := {}
	for i in 124:
		_ground(direction * 2.0)
		var turns := gait.pose.turns
		if i >= 40:
			var spine: Quaternion = turns.Hip * turns.Waist * turns.Spine * turns.Chest
			lean += (spine * Vector3.UP).z / 84.0
		if i >= 32:
			# Ignore the initial acceleration. At 2 m/s each foot
			# supports the body through half the 1.4 m walk cycle.
			var loaded := {}
			for side: String in ["L", "R"]:
				var phase := fposmod(gait.phase + (0.0 if side == "L" else .5) + .5, 1.0) - .5
				if absf(phase) > .25:
					continue
				var bone := ("Ankle_" if phase < 0 else "Toe_") + side
				var sole := _sole(bone, -.04 if phase < 0 else .045)
				loaded[bone] = sole
				slope_gap = maxf(slope_gap, absf(sole.y - RAMP_HEIGHT - sole.z * GRADE))
				if previous.has(bone):
					slope_slip = maxf(slope_slip, sole.distance_to(previous[bone]))
				slope_samples += 1
			previous = loaded
		record.capture(player.facing.global_transform, {"grade":GRADE, "level":RAMP_HEIGHT})
	var travel := player.position - at
	_check(player.is_on_floor() and absf(travel.y) > .54 and absf(travel.y - travel.z * GRADE) < .01,
			"walk the incline")
	_check(lean > .099 if up else lean < .078, "adjust trunk to the slope")


func report() -> void:
	if record.peaks.has("jump"):
		print("Standing takeoff and landing, maximum toe drift ", jump_plant*1000, " mm")
		_check(jump_plant < .001, "hold both feet during standing compression")
	if record.peaks.has("bound") or record.peaks.has("leap"):
		print("Running landing, pad slip ", landing_slip*1000, " mm, gap ", landing_gap*1000, " mm")
		_check(maxf(landing_slip, landing_gap) < .001, "plant at running speed")
	if stair_samples:
		print("Stair pads ", stair_samples, ", minimum clearance ", pad_clearance * 1000,
				" mm, peak vertical hip travel ", hip_step * 1000, " mm")
		print("Tread probes ", tread_hits, ", minimum pad clearance ", tread_gap * 1000,
				" mm, shin clearance ", shin_gap * 1000, " mm")
		if fast_step > 0:
			print("Full-pace stair vertical hip travel ", fast_step * 1000, " mm")
		_check(hip_step < .060 and pad_clearance > -.001, "step over the nosing without a capsule-height pop")
		_check(tread_hits > .95 * stair_samples and tread_gap > -.001 and shin_gap > 0,
				"clear the installed steps with the soles and shins")
	if record.peaks.has("incline") or record.peaks.has("decline"):
		print("Slope support pads ", slope_samples, ", maximum gap ", slope_gap*1000, " mm, slip ", slope_slip*1000, " mm")
		_check(slope_samples > 0 and slope_gap < .001 and slope_slip < .001, "support stays on the ramp")
	if record.peaks.has("vault"):
		print("Fast landing initial support gap ", fast_gap * 1000, " mm")
