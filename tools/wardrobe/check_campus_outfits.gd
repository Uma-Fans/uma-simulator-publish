extends "res://tools/walk/walk_driver.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")

# Full campus exercise. Use real input and several steady-state strides.
func _run() -> void:
	var game := _start_game()
	await _ticks(12)
	var slot: int = player.roster.find("hishi-akebono")
	if slot < 0:
		push_error("Install hishi-akebono before testing wardrobe.")
		quit(1)
		return
	player.select_character(slot)
	var origin: Vector3 = player.position
	var size: float = player.gait.pose.size
	var stand := player.gait.pose.rest.duplicate() as Dictionary
	var count: int = player.roster.size()
	_check(player.wardrobe.choices.size() == 16, "wardrobe loaded")
	if player.wardrobe.choices.size() != 16:
		quit(1)
		return
	for i in range(1, 16):
		_tap(KEY_R)
		await _ticks(8)
		_key(KEY_W, true)
		await _ticks(9)
		var before: Vector3 = player.position
		var phase: float = player.gait.phase
		_tap(KEY_J)
		_check(player.position == before and player.gait.phase == phase, "continuity")
		await _wait_outfit()
		_check(player.wardrobe.index == i, "J selects suit %d" % i)
		_check(absf(size - player.gait.pose.size) < (0.035 if i <= 4 else 0.001), "size")
		_check(stand.Head.distance_to(player.gait.pose.rest.Head) < (0.04 if i <= 4 else 0.001), "head height")
		_check(player.roster.size() == count and player.selected == slot, "roster unchanged")
		_check(game.get_node("HUD/Guide").character == I18n.character("hishi-akebono"), "HUD wearer")
		var rig: Skeleton3D = player.gait.pose.rig
		var thigh := rig.find_bone("Thigh_L")
		var q := rig.get_bone_pose_rotation(thigh)
		await _ticks(24)
		_check(q.angle_to(rig.get_bone_pose_rotation(thigh)) > 0.005, "walk cycle")
		_check(absf(player.velocity.length() - 2.0) < 0.1, "walk speed")
		_key(KEY_SHIFT, true)
		await _ticks(25)
		_check(absf(player.velocity.length() - 6.0) < 0.1, "run speed")
		_check(player.position.distance_to(origin) > 2.5 and player.is_on_floor(), "floor")
		_key(KEY_SHIFT, false)
		_key(KEY_W, false)
		_tap(KEY_TAB)
		await _ticks(3)
		_check(player.wardrobe.index == 0 and not player.gait.wardrobe_motion, "other wearer")
		_tap(KEY_TAB, true)
		await _ticks(3)
		await _wait_outfit()
		_check(player.wardrobe.index == i and player.selected == slot, "return")
	_tap(KEY_0)
	await _wait_outfit()
	_check(player.wardrobe.index == 0 and not player.gait.wardrobe_motion, "restore")
	var switched := 0
	for other in player.roster.size():
		player.select_character(other)
		var n: int = player.wardrobe.choices.size()
		if n <= 1:
			continue
		_tap(KEY_J)
		await _wait_outfit()
		_check(player.wardrobe.index == 1 and player.selected == other, "switch " + player.roster[other])
		_tap(KEY_J, true)
		await _wait_outfit()
		_check(player.wardrobe.index == 0, "reverse " + player.roster[other])
		switched += 1
		await _ticks(1)
	print("Campus entries with outfits: ", switched)
	print("Campus wardrobe: %d/%d passed" % [checks - failed, checks])
	quit(1 if failed else 0)


func _wait_outfit() -> void:
	for tick in 360:
		if not player.outfit_pending:
			return
		await physics_frame
	_check(false, "Outfit did not settle")
