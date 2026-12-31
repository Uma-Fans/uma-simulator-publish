extends "res://tools/walk/checks/activities/motion_case.gd"

const Athlete := preload("res://game/main/racing/runners/athlete.gd")
const Geometry := preload("res://game/main/activities/cycling/cycle_geometry.gd")
const Kick := preload("res://game/main/activities/football/kick_pose.gd")
const Football := preload("res://game/main/activities/football/football.gd")

var max_contact := 0.0
var max_plant := 0.0
var max_bank := 0.0
var gate_slip := 0.0
var gate_gap := 0.0
var max_error := 0.0
var dab_error := 0.0


func bicycle(stationary := false) -> void:
	var origin := Vector3(163.58,.055,-53.486) if stationary else Vector3(49.0085,.09,-38.89)
	var facing := Vector3.LEFT if stationary else Vector3.BACK
	if not _begin("trainer" if stationary else "bike", origin, facing):
		return
	var ride := action.riding
	var here: Dictionary = action.equipment_index.nearest(player, facing, gait.pose, null)
	if not ride.start(here):
		_check(false, "mount bicycle")
		return
	var bike := ride.bike
	var original := bike.source.global_transform
	var excursion := 0.0
	var mount_at := Vector3.ZERO
	var dab_ticks := 0
	var acceleration := 0.0
	var into_corner := .0
	_check(bike.stationary == stationary, "match trainer or mobile frame")
	for i in 300:
		if i == 169:
			ride.release()
		var steer := Vector3.FORWARD.rotated(Vector3.UP, .69 if i >= 128 else 0.0)
		var direction := steer if i > 45 and i < 154 else Vector3.ZERO
		var live := ride.tick(DT, Vector2.ZERO, direction)
		if ride.mounted():
			if stationary:
				if mount_at == Vector3.ZERO:
					mount_at = player.position
				excursion = maxf(excursion, maxf(absf(ride._bank), (player.position - mount_at).slide(Vector3.UP).length()))
			max_bank = maxf(max_bank, absf(ride._bank))
			acceleration = maxf(acceleration, ride._rise)
			var face: Vector3 = gait.pose.turns.Neck * gait.pose.turns.Head * Vector3.BACK
			into_corner = maxf(into_corner, -face.x * signf(ride._bank))
			for side: String in ["L", "R"]:
				var s := 1.0 if side == "L" else -1.0
				var size := gait.pose.size
				var pad := Vector3(0, -gait.pose.rest["Ankle_"+side].y, .08 * size)
				var foot := _marker("Ankle_"+side, pad)
				var grip := _marker("Hand_Attach_"+side)
				if s > 0 or ride.dab == 0:
					max_error = maxf(max_error, foot.distance_to(Geometry.pedal(s, ride.crank) * size))
				elif ride.dab == 1.0:
					dab_ticks += 1
					var toe := _sole("Toe_R", .045)
					dab_error = maxf(dab_error, absf(toe.y - player.position.y))
				max_error = maxf(max_error, grip.distance_to(Geometry.grip(s) * size))
		var extra := {}
		if export_detail:
			record.stage.frame(extra, player.facing)
			record.stage.bicycle(bike)
			extra.bike = record.transform_row(bike.global_transform)
			extra.crank = ride.crank
			extra.mount = ride.mount
			extra.dab = ride.dab
			extra.rise = ride._rise
			extra.speed = ride.speed
			extra.bank = ride._bank
			extra.distance = ride._distance
			extra.scale = bike.scale.x
		record.capture(player.facing.global_transform, extra)
		if not live:
			break
	_check(not ride.active, "ride and park")
	if not stationary:
		_check(acceleration > .70 and into_corner > .10 and dab_ticks >= 3, "rise, look into bank and plant a foot")
	if stationary:
		_check(excursion < .001 and mount_at != Vector3.ZERO, "trainer stays level and stationary")
	ride.reset()
	bike.source.global_transform = original
	if bike.collider:
		bike.collider.global_transform = original
	if not stationary:
		bike.racked = true


func kick() -> void:
	if not _begin("kick"):
		return
	for i in 65:
		var seconds := i * DT
		var weight := Kick.blend(seconds)
		gait.update(DT, 0, action.kicking.pose_sampler.sample.bind(seconds), weight)
		if weight >= 1.0:
			max_plant = maxf(max_plant, _marker("Ankle_L").distance_to(gait.pose.rest.Ankle_L))
		if i == roundi(Kick.CONTACT / DT):
			var instep := _marker("Ankle_R", Kick.INSTEP * gait.pose.size)
			var goal := Kick.ball_position(gait.pose) - Vector3.BACK * Football.RADIUS
			max_contact = maxf(max_contact, goal.distance_to(instep))
		var ball := Kick.ball_position(gait.pose)
		var extra := {"ball":[ball.x, ball.y, ball.z], "contact":Kick.CONTACT}
		if export_detail and not action.equipment_index.balls.is_empty():
			# Show the airborne part of the practice shot in the contact view.
			# This sampler never moves a live gameplay ball.
			var t := maxf(0.0, seconds - Kick.CONTACT)
			var v := (Vector3.BACK + Vector3.UP * .23).normalized() * 12.0
			var centre := ball + t * v + Vector3.DOWN * (4.9 * t * t)
			var spin := Basis(Vector3.RIGHT, .4 * v.z * t / Football.RADIUS)
			record.stage.frame(extra, player.facing)
			record.stage.ball(action.equipment_index.balls[0].skin, Transform3D(spin, centre))
		record.capture(player.facing.global_transform, extra)


func race() -> void:
	var actor := Athlete.new()
	actor.gait = gait
	if _begin("launch"):
		actor.motion.set_gate()
		var marks := {}
		for i in 155:
			if i == 35:
				actor.motion.release(false)
			var speed := clampf((i - 35) * DT * 8.5, 0, 22)
			actor.position.z += speed * DT
			actor.animate(DT, actor.motion.coast(DT, speed, false), actor.position.z)
			for side: String in ["L", "R"]:
				if i > (48 if side == "L" else 35):
					continue
				var toe := actor.transform * _sole("Toe_" + side, .045)
				if not marks.has(side):
					marks[side] = toe
				gate_gap = maxf(gate_gap, absf(toe.y))
				gate_slip = maxf(gate_slip, toe.distance_to(marks[side]))
			record.capture(actor.transform)
	if _begin("finish"):
		gait.speed = 22
		var last := 22.0
		for i in 266:
			var pace := actor.motion.coast(DT, 22 if i < 12 else 0, i >= 12)
			actor.animate(DT, pace)
			actor.position.z = actor.motion.runout if i >= 12 else (i - 11) * 22.0 * DT
			record.capture(actor.transform)
			if pace > last or last - pace > .16:
				_check(false, "finish pace discontinuity")
			last = pace
		_check(last < .01 and actor.motion.runout > 25, "complete visual coast")
	actor.free()

# Drive the same control code and CharacterBody3D used by the playable trial.
func dash(bank: bool) -> void:
	if not _begin("bank" if bank else "dash", Practice.START, Vector3.RIGHT):
		return
	for i in 10:
		_ground(Vector3.ZERO)
	var travel := Travel.new()
	var cap := .0
	var lean := Vector2.ZERO
	var lift := 0.0
	for i in 300:
		var direction := Vector3.RIGHT
		var pull := i < 191
		if bank:
			pull = i < 223
			# Steer into a bend, unwind and enter the opposite bend.
			var yaw := .615 * (smoothstep(151, 171, i) - 2 * smoothstep(173, 204, i) + smoothstep(205, 225, i))
			direction = direction.rotated(Vector3.UP, yaw)
		if i >= (223 if bank else 222):
			direction = Vector3.ZERO
		var previous: float = player.facing.rotation.y
		var motion := travel.motion(direction, player.velocity, player.facing, DT, false, pull)
		var yaw_rate := angle_difference(previous, player.facing.rotation.y) / DT
		var before := player.position
		player.ground.move(player, motion, DT, gait, true)
		var actual := (player.position - before) / DT
		var pace := actual.slide(Vector3.UP).length()
		player.ground.animate(gait, DT, pace, player.velocity.y, yaw_rate, actual.y)
		cap = maxf(cap, pace)
		var q := gait.pose.turns
		var torso: Vector3 = q.Hip * q.Waist * q.Spine * q.Chest * Vector3.UP
		lean.x = minf(lean.x, torso.x)
		lean.y = maxf(lean.y, torso.x)
		lift = maxf(lift, torso.z)
		record.capture(player.facing.global_transform, {"speed":pace,"turn":yaw_rate})
	_check(absf(cap - Travel.MAX_RUN_SPEED) < .01 and lift > .67, "full pace and power lean")
	_check(player.velocity.length() < .01 and player.is_on_floor(), "brake and stand")
	if bank:
		_check(lean.x < -.13 and lean.y > .13, "lean both ways")


func report() -> void:
	if record.peaks.has("launch"):
		print("Starting line toe slip ", gate_slip*1000, " mm, gap ", gate_gap*1000, " mm")
		_check(maxf(gate_slip, gate_gap) < .001, "load both toes in the stall, then push off the front foot")
	if record.peaks.has("kick"):
		print("Strike at tick ", roundi(Kick.CONTACT / DT), ", instep ", max_contact * 1000, " mm, plant ", max_plant * 1000, " mm")
		_check(max_contact < .001 and max_plant < .001, "instep and planted foot within 1 mm")
	if record.peaks.has("bike") or record.peaks.has("trainer"):
		print("Bicycle bank ", rad_to_deg(max_bank), " degrees, peak contact error ", max_error*1000, " mm")
		_check(max_error < .001, "maintain all four contacts")
		if record.peaks.has("bike"):
			_check(max_bank > .02, "bank moving bicycle")
			print("Planted bicycle toe gap ", dab_error*1000, " mm")
			_check(dab_error < .002, "braking foot grounded at rest")
