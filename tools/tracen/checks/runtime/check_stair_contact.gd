# A one-tick loss on just one flight can be hidden in the maximum across
# all routes. Apply a zero-tick budget to both directions of each stair.
extends "res://tools/walk/checks/campus/check_speed.gd"

const RATES := [7, 8, 9, 10.5, 11, 12, 13, 14, 15, 16, 17, 17.5, 18, 18.5, 19, 19.5, Speed.MAX_RUN_SPEED]


func _run() -> void:
	_start_game()
	await _ticks(9)
	player.set_physics_process(false)
	for label in ["café stair", "upper stair", "front stair", "rear stair"]:
		lost = 0
		peak_stall = 0
		var path: Array = ROUTES[label]
		for rate: float in RATES:
			for side in 2:
				var previous := lost
				_cross(label, path[side], path[1 - side], rate)
				if lost > previous:
					print(label, " from ", path[side], " at ", rate, " m/s unsupported ", lost)
		_check(lost == 0 and peak_stall == 0, "%s stalled %d, unsupported %d" % [label, peak_stall, lost])
	print("Stair contact %d/%d (136 runs)" % [checks - failed, checks])
	quit(1 if failed or checks != 548 else 0)
