extends SceneTree

const STUDIO := "res://tools/wardrobe/studio.tscn"
const Player := preload("res://game/main/player/player.gd")
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)


func _press(player: Player, key: Key, shift := false) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.shift_pressed = shift
	event.physical_keycode = key
	player._unhandled_input(event)


func _wait_outfit(player: Player) -> void:
	for tick in 360:
		if not player.outfit_pending:
			return
		await physics_frame
	_check(false, "Outfit did not settle")


func _run() -> void:
	var scene: Node = load(STUDIO).instantiate()
	root.add_child(scene)
	var player: Player = scene.get_node("Player")
	player.orbit.capture(false)
	for tick in 5:
		await physics_frame
	var slot := player.selected
	var count := player.roster.size()
	if slot < 0 or player.wardrobe.choices.size() != 16:
		push_error("Install hishi-akebono and all 15 of her wardrobe variants. For the base roster, run check_local.gd.")
		quit(1)
		return
	var rest := player.gait.pose.rest.duplicate()
	var size := player.gait.pose.size
	_check(player.roster[slot] == "hishi-akebono", "wrong wearer")
	_check(player.wardrobe.choices.size() == 16, "expected original, 4 common and 11 fitted variants")
	var start := player.position
	Input.action_press("walk_forward")
	for tick in 25:
		await physics_frame
	_check(start.distance_to(player.position) > 0.5, "no ground travel")
	var names := {}
	for i in range(1, 16):
		var before := player.global_transform
		var speed := player.gait.speed
		var phase := player.gait.phase
		_press(player, KEY_J)
		_check(player.global_transform == before and player.gait.phase == phase and player.gait.speed == speed, "motion reset")
		await _wait_outfit(player)
		var outfit := player.wardrobe.label()
		names[outfit] = true
		_check(player.wardrobe.index == i and player.gait.wardrobe_motion != null and player.model.get_meta("wardrobe_variant") == (i > 4), "outfit " + str(i))
		_check(player.selected == slot and player.roster.size() == count, "roster changed")
		if i <= 4:
			_check(absf(player.gait.pose.size - size) < 0.035, "common size")
			for frame in 60:
				player.gait.update(1.0 / 60.0, 6.0)
			await physics_frame
			continue
		_check(absf(player.gait.pose.size - size) < 0.001, "body scale")
		for bone in ["Head", "Hip", "Thigh_L", "Thigh_R", "Knee_L", "Knee_R", "Ankle_L", "Ankle_R"]:
			_check(rest[bone].distance_to(player.gait.pose.rest[bone]) < 0.001, "rest " + bone)
		var rig := player.gait.pose.rig
		var cloth := PackedInt32Array()
		for j in rig.get_bone_count():
			var name := str(rig.get_bone_name(j))
			if "Skirt" in name or "Pants" in name or "Sleeve" in name or "Ribbon" in name or "Jacket" in name:
				cloth.append(j)
		for pace: float in [2.0, 6.0, 10.5]:
			var moved := false
			var valid := true
			var first := {}
			for frame in 64:
				player.gait.update(1.0 / 60.0, pace)
				for joint in cloth:
					var q := rig.get_bone_pose_rotation(joint)
					valid = valid and q.is_finite() and q.is_normalized()
					if frame == 24:
						first[joint] = q
					if frame > 24 and q.angle_to(first[joint]) > 0.003:
						moved = true
			_check(valid and moved, "%s cloth at %.1f (%d bones)" % [outfit, pace, cloth.size()])
		print("Outfit ", i, "  ", outfit, "  garment joints ", cloth.size(), "  scale ", player.gait.pose.size)
		var back := -1
		for j in cloth:
			var key := str(rig.get_bone_name(j))
			if "Skirt" in key and key.ends_with("_B_00"):
				back = j
				break
		if i != 15:
			_check(back >= 0, "missing rear panel")
		if back >= 0:
			_check_hem(player, rig, back)
		await physics_frame
	_check(names.size() == 15, "duplicate outfit titles")
	Input.action_release("walk_forward")
	_press(player, KEY_J)
	await _wait_outfit(player)
	_check(player.wardrobe.index == 0 and player.gait.wardrobe_motion == null, "wrap")
	player.wardrobe_locked = true
	_press(player, KEY_J)
	_check(player.wardrobe.index == 0, "wardrobe lock")
	player.wardrobe_locked = false
	_press(player, KEY_J, true)
	await _wait_outfit(player)
	_check(player.wardrobe.index == 15, "reverse")
	if count > 1:
		player.select_character(slot + 1)
		_check(player.selected != slot and player.gait.wardrobe_motion == null, "variant leaked to another wearer")
		_check(player.wardrobe.index == 0, "other wearer inherited outfit")
		player.select_character(slot)
	else:
		player.select_character(slot)
	await _wait_outfit(player)
	_check(player.wardrobe.index == 15, "remember")
	for tick in 45:
		await physics_frame
	_check(player.gait.speed < 0.01 and player.is_on_floor(), "variant did not stop")
	_check(await _rest_arms_clear(player), "Both arms should hang outside the torso throughout idle")
	_press(player, KEY_SPACE)
	for tick in 10:
		await physics_frame
	_check(player.ground.airborne and player.position.y > 0.3, "jump failed")
	_press(player, KEY_J, true)
	_check(player.wardrobe.index == 15 and player.ground.airborne and player.outfit_pending, "defer jump switch")
	await _wait_outfit(player)
	_check(player.wardrobe.index == 14 and not player.ground.airborne, "apply after landing")
	_press(player, KEY_0)
	await _wait_outfit(player)
	_check(player.wardrobe.index == 0 and player.gait.wardrobe_motion == null, "restore")
	for tick in 65:
		await physics_frame
	_check(player.gait.speed < 0.01 and player.is_on_floor(), "stop")
	scene.queue_free()
	await process_frame
	print("Wardrobe: %d/%d passed" % [checks - failures, checks])
	quit(1 if failures else 0)


func _rest_arms_clear(player: Player) -> bool:
	var rig := player.gait.pose.rig
	# The body sways during the 9.2 s idle cycle. Check each arm against
	# its moving shoulder and elbow, independent of the last decode time.
	for tick in 10 * Engine.physics_ticks_per_second:
		await physics_frame
		var frame := player.model.global_transform.affine_inverse() * rig.global_transform
		for side: String in ["L", "R"]:
			var sign_x := 1.0 if side == "L" else -1.0
			var upper := frame * rig.get_bone_global_pose(rig.find_bone("Arm_" + side)).origin
			var elbow := frame * rig.get_bone_global_pose(rig.find_bone("Elbow_" + side)).origin
			var wrist := frame * rig.get_bone_global_pose(rig.find_bone("Wrist_" + side)).origin
			if not (sign_x * (elbow.x - upper.x) > 0 and sign_x * (wrist.x - elbow.x) > 0
					and wrist.y < elbow.y and elbow.y < upper.y and wrist.y < 1.2):
				printerr("Folded resting arm %s at tick %d: %s / %s / %s" % [side, tick, upper, elbow, wrist])
				return false
	return true


func _check_hem(player: Player, rig: Skeleton3D, back: int) -> void:
	var gait := player.gait
	gait.reset()
	var rest := rig.get_bone_pose_rotation(back)
	for i in 90:
		gait.update(1.0 / 60, 6.0)
	var raised := rig.get_bone_pose_rotation(back)
	_check(raised.angle_to(rest) > 0.09, "rear hem did not lift in run")
	gait.update(1.0 / 60, 0.0)
	_check(raised.angle_to(rig.get_bone_pose_rotation(back)) < 0.08, "hem snapped on stop")
	for i in 120:
		gait.update(1.0 / 60, 0.0)
	var final := rig.get_bone_pose_rotation(back)
	_check(rest.angle_to(final) < 0.006, "rear hem failed to settle")
	print("Hem ", player.wardrobe.index, " run delta ", snappedf(rad_to_deg(rest.angle_to(raised)), 0.1),
			" deg, settled delta ", snappedf(rad_to_deg(rest.angle_to(final)), 0.01))
