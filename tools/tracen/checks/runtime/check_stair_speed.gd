# All 96 residence flights. Run on the packed campus with --headless --fixed-fps 60.
extends "res://tools/tracen/checks/runtime/check_school_seam.gd"


func _run() -> void:
	await _residences([12.0, 14.5, 20.0])
	print("Residence stair speed %d/%d (96 flights, three lanes, three speeds, both ways)" %
			[checks - failed, checks])
	quit(1 if failed or checks != 1728 else 0)


func _residences(rates: Array) -> void:
	var game := _start_game()
	await _ticks(12)
	player.set_physics_process(false)
	for host in game.get_node("Campus").get_child(0).get_children():
		if not "Maple floors, switchbacks" in str(host.get_meta("source_name", "")):
			continue
		for level in 3:
			var height := 0.45 + level * 3.5
			# Measure along the centre of each flight, between the two newels.
			_stair(host, height, Vector2(0, 4.58), 1.226, 3.037, 1, rates)
			_stair(host, height, Vector2(-6.5, 34.88), 2.068, 2.605, -1, rates)
	print("Stalls %d, unsupported %d, longest %d frames, lateral %.4f m" % [
		stalls, unsupported, longest, lateral
	])


func _stair(host: Node3D, height: float, landing: Vector2, width: float, run: float,
		side: int, rates: Array) -> void:
	# The upper flight runs back towards the gallery. Use the actual instance
	# transform to keep the same offsets in the east and west residences.
	for flight in [-1, 1]:
		var x: float = landing.x + side * flight * width * 0.504
		var hall := landing.y + side * 0.43
		var turn := landing.y - side * (run + 0.43)
		var low := height if flight == -1 else height + 1.75
		var a := host.to_global(Vector3(x, low, -hall if flight == -1 else -turn))
		var b := host.to_global(Vector3(x, low + 1.75, -turn if flight == -1 else -hall))
		for offset in [-0.2, 0.0, 0.2]:
			var shift := Vector3.UP.cross(b - a).normalized() * float(offset)
			var start := _floor_point(a + shift)
			var end := _floor_point(b + shift)
			for speed in rates:
				_cross(start, end, speed)
				_cross(end, start, speed)
