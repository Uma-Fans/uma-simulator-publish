# At 60 Hz, 6 m/s is just below the capsule sweep subdivision threshold.
extends "res://tools/tracen/checks/runtime/check_stair_speed.gd"


func _run() -> void:
	await _residences([6.0])
	print("Residence stairs at 6 m/s %d/%d (96 flights, three lanes, both ways)" %
			[checks - failed, checks])
	quit(1 if failed or checks != 576 else 0)
