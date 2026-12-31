# Exercise both margins of Maple Street with the live player capsule at 60 Hz.
extends "res://tools/tracen/checks/runtime/check_school_seam.gd"


func _run() -> void:
	_start_game()
	await _ticks(12)
	player.set_physics_process(false)
	# Sample the entire retail frontage every 50 cm, including the 98
	# stations that previously had enough room for a crossing on both sides.
	for side in [-1, 1]:
		var offset := Vector3.FORWARD * float(side)
		for i in range(509, 661):
			var center := Vector3(i * 0.5, 0.147, -11.32)
			_street(center + offset * 1.8, center + offset * 2.48)
		# Maintain full speed along the outside of each guide strip.
		for i in range(19):
			var edge := Vector3(254.25 + 4 * i, 0.147, -11.32) + offset * 2.48
			_street(edge, edge + Vector3.RIGHT * 4)
	print("Maple Street %d/%d (2432 transverse, 304 longitudinal)" % [checks - failed, checks])
	print("Stalls %d, unsupported %d, longest %d frames, lateral %.4f m" % [
		stalls, unsupported, longest, lateral
	])
	quit(1 if failed or checks != 2736 else 0)


func _street(a: Vector3, b: Vector3) -> void:
	a = _floor_point(a)
	b = _floor_point(b)
	for speed in [2.0, 6.0, 14.5, 20.0]:
		_cross(a, b, speed)
		_cross(b, a, speed)
