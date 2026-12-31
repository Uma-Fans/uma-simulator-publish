## Check the prompt the player saw, including a contested seat and a blocked exit.
extends "res://tools/walk/walk_driver.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")
const Activity := preload("res://game/main/activities/activity_controller.gd")
const Focus := preload("res://game/main/activities/activity_focus.gd")
const Prompts := preload("res://game/main/ui/campus/campus_prompts.gd")
const DT := 1.0 / 60.0
var action: Activity


func _run() -> void:
	_start_game()
	action = player.activity
	await _ticks(12)
	player.set_physics_process(false)
	_focus()
	_seats()
	_door()
	await _aisle()
	await _wall()
	_shot()
	await _brake()
	print("Target stability %d/%d checks passed" % [checks - failed, checks])
	quit(1 if failed else 0)


func _focus() -> void:
	var focus := Focus.new()
	var a := {"kind": "sit", "node": player, "slot": 2, "action": "sit", "score": .50}
	var b := a.duplicate()
	b.slot = 3
	b.score = .39
	_check(focus.select({}, a, DT) == a, "first prompt appears immediately")
	_check(focus.select(a, b, .35) == a, "11 cm advantage cannot steal the prompt")
	b.score = .37
	for i in 5:
		_check(focus.select(a, b, DT) == a, "hold a brief challenger")
	_check(focus.select(a, b, DT) == b, "13 cm advantage for 100 ms changes slot")
	focus.select(a, b, .08)
	focus.select(a, a, DT)
	_check(focus.select(a, b, .03) == a, "interrupted challenger loses its lead time")
	_check(focus.select({}, b, DT) == b, "invalid incumbent is dropped immediately")
	for key: String in ["kind", "node", "slot", "action"]:
		var stale := a.duplicate()
		stale.erase(key)
		_check(not Focus.same(a, stale), "identity includes " + key)
	var hud := Prompts.new()
	_check(hud._leader_side(a, 1) == 1 and hud._leader_side(a, -13) == 1, "centre jitter retains side")
	_check(hud._leader_side(a, -14) == -1 and hud._leader_side(a, 12) == -1, "crossing switches once")
	_check(hud._leader_side(b, 1) == 1, "new slot chooses its own side")
	hud.free()


func _aim(at: Vector3, direction: Vector3) -> void:
	action.reset()
	player.position = at
	player.facing.rotation.y = atan2(direction.x, direction.z)
	action.refresh_target(DT)


func _seats() -> void:
	# Aim down the dining aisle past a tray, then past another seat on the coach.
	for pair in [
		[Vector3(53.375, .393, -79.694), Vector3(53.375, .879, -78.554)],
		[Vector3(-42.607, 1.2485, 7.517731), Vector3(-43.177, 1.756, 8.505)],
	]:
		_aim(pair[0], pair[1] - pair[0])
		_check(action.target.get("kind") == "sit" and action.target.point.distance_to(pair[1]) < .002,
				"aimed seat beats closer neighbour at %s" % pair[1])
	var aisle := Vector3(53.375, .393, -79.694)
	var tray := Vector3(52.941, 1.236, -79.19)
	_aim(aisle, Vector3.BACK)
	var chair := action.target
	player.facing.rotation.y = atan2(tray.x - aisle.x, tray.z - aisle.z)
	for i in 5:
		action.refresh_target(DT)
	_check(action.nearby().get("kind") == "eat" and Focus.same(chair, action.target),
			"briefly aiming at a tray leaves the displayed chair selected")
	action.request(Activity.Command.USE)
	_check(action.mode == Activity.Mode.FURNITURE and Focus.same(chair, action.furniture.spot),
			"E rechecks the displayed slot while another valid target scores better")
	_aim(aisle, Vector3.BACK)
	player.facing.rotation.y = atan2(tray.x - aisle.x, tray.z - aisle.z)
	for i in 6:
		action.refresh_target(DT)
	_check(action.target.get("kind") == "eat", "deliberate aim moves focus to the tray")


func _door() -> void:
	_aim(Vector3(8.527, .12, -119.82), Vector3.FORWARD)
	_check(action.target.get("kind") == "door", "classroom door in reach")
	if action.target.get("kind") != "door":
		return
	var panel := action.target.node as Activity.Doors.Door
	var was_open := panel.want_open
	panel.want_open = not was_open
	action.request(Activity.Command.USE)
	_check(panel.want_open != was_open, "E cannot execute a reversed action")
	panel.want_open = was_open


func _box(body: StaticBody3D, at: Vector3, size: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	body.add_child(collider)
	body.position = at
	root.add_child(body)
	await _ticks(2)


func _aisle() -> void:
	var at := Vector3(6.36, .105, -68.3)
	_aim(at, Vector3.LEFT)
	_check(action.target.get("kind") == "sit", "bench in reach")
	if action.target.get("kind") != "sit":
		return
	action.target = {}
	action.request(Activity.Command.USE)
	_check(action.mode == Activity.Mode.GROUND, "E without a prompt cannot choose a seat")
	action.refresh_target(DT)
	action.request(Activity.Command.USE)
	var ticks := ceili(action.furniture.duration / DT) + 2
	for i in ticks:
		action.tick(DT, Vector2.ZERO, Vector3.ZERO)
	var blocked := StaticBody3D.new()
	blocked.collision_layer = 1 << 3 # walker
	await _box(blocked, at + Vector3.UP * .5, Vector3(.25, 1, .25))
	var rest := action.furniture.elapsed
	action.request(Activity.Command.USE)
	action.tick(DT, Vector2.ZERO, Vector3.ZERO)
	_check(action.furniture.weight == 1 and action.hint() == I18n.t("campus.hint.blocked", ["E"]), "occupied exit waits")
	_check(action.furniture.elapsed > rest, "waiting keeps the seated idle active")
	action.request(Activity.Command.USE)
	action.tick(DT, Vector2.ZERO, Vector3.ZERO)
	_check(not action.furniture.returning(), "cancel waiting without forcing the exit")
	action.request(Activity.Command.USE)
	action.tick(DT, Vector2.ZERO, Vector3.ZERO)
	blocked.free()
	await _ticks(2)
	for i in ticks:
		action.tick(DT, Vector2.ZERO, Vector3.ZERO)
	_check(action.mode == Activity.Mode.GROUND, "clear exit resumes automatically")
	_near(at, "return to the original aisle")


func _wall() -> void:
	_aim(Vector3(0, 35, .5), Vector3.FORWARD)
	for body: StaticBody3D in [StaticBody3D.new(), AnimatableBody3D.new()]:
		await _box(body, Vector3(0, 36, 0), Vector3(2, 2, .1))
		_check(action.wall.available() == (not body is AnimatableBody3D), "only a fixed wall supports climbing")
		body.free()


func _shot() -> void:
	_aim(Vector3(-148.42, .05, -57.2), Vector3.BACK)
	_check(action.target.get("kind") == "kick", "pitch ball in reach")
	if action.target.get("kind") != "kick":
		return
	var ball := action.target.node as Activity.Kicking.Football
	player.facing.rotation.y = PI
	action.kicking.practice_ball = ball
	action.kicking.practice_aim = Vector3.BACK
	action.request(Activity.Command.USE)
	var peak := 0.0
	# A half turn and an off-grid strike test the lead-in and contact substep.
	var step := 1.0 / 37
	for i in 50:
		var before: float = player.facing.rotation.y
		action.tick(step, Vector2.ZERO, Vector3.ZERO)
		peak = maxf(peak, absf(angle_difference(before, player.facing.rotation.y)) / step)
	_check(peak > 0 and peak <= Activity.Kicking.TURN_RATE, "bounded kick turn")
	_check(ball.linear_velocity.z > 10, "off-grid contact still launches the selected ball")


# Exercise on_foot, since ordinary playback has no physical support surface.
func _brake() -> void:
	var floor := Activity.Gait.Footing.new()
	var gait: Activity.Gait = player.gait
	var peak := 0.0
	var runs: int = player.roster.size() if "--roster" in OS.get_cmdline_user_args() else 1
	for index in runs:
		if runs > 1:
			player.select_character(index)
		for i in 16:
			gait.reset()
			gait.speed = 20.0
			gait.phase = i / 16.0
			gait.on_foot(0, gait.speed, 0, 0, floor, Vector3.ZERO)
			var cycles := 0.0
			for tick in 43:
				var previous := gait.pose.turns.duplicate()
				var old := gait.phase
				gait.on_foot(DT, 0, 0, 0, floor, Vector3.ZERO)
				cycles += fposmod(gait.phase - old, 1.0)
				for joint in gait.pose.turns:
					var q: Quaternion = previous.get(joint, Quaternion.IDENTITY)
					peak = maxf(peak, q.angle_to(gait.pose.turns[joint]))
			_check(cycles <= .50001 and gait.speed == 0.0, "no extra stride on a sudden stop")
		await physics_frame
	print("Grounded stops on %d rigs, peak %.3f degrees/tick" % [runs, rad_to_deg(peak)])
	_check(peak < deg_to_rad(20), "no joint snap on a sudden stop")
