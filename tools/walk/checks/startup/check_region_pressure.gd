## Replay the same positions with a controlled device reading, including when
## the OS budget is smaller than the assets visible in the previous frame.
extends SceneTree

const Stream := preload("res://game/main/campus/region_stream.gd")
const Index := preload("res://game/main/campus/region_index.gd")
const COURT := Vector3(0, 0, -78)
const SHELF := Vector3(-31.8, 1, -127)
var failures := 0
var checks := 0


class SimulatedDevice extends Stream:
	var used := 0

	func _device_usage() -> int:
		return used


func _initialize() -> void:
	_run.call_deferred()


func _check(value: bool, label: String) -> void:
	checks += 1
	if not value:
		push_error(label)
		failures += 1


func _settle(stream: Stream, at: Vector3) -> void:
	# Fixed FPS can advance thousands of simulated frames while the loader
	# is still reading a single mesh. Bound the IO wait in real time.
	var deadline := Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		stream.update(at, Vector3.ZERO, false)
		if stream.settled():
			return
		if stream.pending_count() > 0:
			OS.delay_msec(1)
		await process_frame
	_check(false, "Failed to settle at %s (%d loads pending)" % [at, stream.pending_count()])


func _run() -> void:
	Index.Settings.memory_tier = Index.Settings.MemoryTier.LOW
	var base := Index.instantiate()
	if not base or not Index.available():
		push_error("A regional pack is required")
		quit(1)
		return
	var stream := SimulatedDevice.new(base, 1)
	await _settle(stream, COURT)
	var normal := stream.active_ids()
	var full := stream.reserved_bytes
	_check(not normal.is_empty() and full > 0, "No counters uses fixed detail budget")
	_check(stream.failures == 0, "Initial load")
	# Charge incoming jobs before the first resource becomes visible.
	stream.trim()
	for i in Stream.RELEASE_FRAMES:
		stream.update(COURT, Vector3.ZERO, true)
	stream.used = (Stream.WATERMARK_MIB[1] - 16) * Stream.MIB
	stream.update(COURT, Vector3.ZERO, false)
	_check(stream.pending_count() > 0 and stream.reserved_bytes <= 16 * Stream.MIB, "Pending admission")
	stream.used = (Stream.WATERMARK_MIB[1] + 100) * Stream.MIB
	stream.update(COURT, Vector3.ZERO, false)
	_check(stream.reserved_bytes > 0, "Outgoing cost remains charged")
	await _settle(stream, COURT)
	_check(stream.reserved_bytes == 0 and stream.active_ids().is_empty(), "Only simple geometry under pressure")
	_check(stream.pressure_events == 1, "Single pressure notification")
	stream.used = (Stream.WATERMARK_MIB[1] - 64) * Stream.MIB
	for i in 30:
		stream.update(COURT, Vector3.ZERO, false)
	_check(stream.reserved_bytes == 0, "No immediate churn")
	for i in 150:
		stream.update(COURT, Vector3.ZERO, false)
	await _settle(stream, COURT)
	_check(stream.reserved_bytes > 0 and stream.reserved_bytes < full, "Partial recovery before full budget")
	stream.used = 1200 * Stream.MIB
	for i in 30:
		stream.update(COURT, Vector3.ZERO, false)
	await _settle(stream, COURT)
	_check(stream.reserved_bytes == full, "Restored after headroom stabilised")
	var previous: Array[int] = []
	for lap in 6:
		await _settle(stream, SHELF)
		await _settle(stream, COURT)
		var current := stream.active_ids()
		current.sort()
		_check(lap == 0 or previous == current, "Same settled resources after lap %d" % lap)
		_check(stream.reserved_bytes <= Stream.DETAIL_MIB[1] * Stream.MIB, "Within cap during repeated laps")
		previous = current
	# Break just one optional path. Other cells must still load and all
	# instances of the missing mesh must retain their compact version.
	var missing := stream._assets[previous[0]]
	stream.trim()
	missing.path = Index.ROOT + "absent_test_mesh.res"
	await _settle(stream, COURT)
	_check(stream.failures == 1 and stream.active_ids().size() > 0, "Missing detail is isolated")
	for instance in missing.instances:
		_check(instance.mesh == missing.simple, "Kept compact geometry")
	await _settle(stream, SHELF)
	await _settle(stream, COURT)
	_check(stream.failures == 1, "Broken asset not requested on every crossing")
	stream.close()
	base.free()
	await _experimental()
	print("Pressure and missing detail %d/%d passed" % [checks - failures, checks])
	quit(int(failures != 0))


func _experimental() -> void:
	var tier := Index.Settings.MemoryTier.EXPERIMENTAL
	Index.Settings.memory_tier = tier
	var base := Index.instantiate()
	_check(base != null, "Experimental base")
	if not base:
		return
	var stream := SimulatedDevice.new(base, tier)
	await _settle(stream, COURT)
	var full := stream.reserved_bytes
	var near: int = Stream.NEAR_MIB[tier] * Stream.MIB
	_check(full > near and full <= Stream.DETAIL_MIB[tier] * Stream.MIB, "Normal experimental allowance")
	stream.used = 1024 * Stream.MIB
	for point in [SHELF, COURT, SHELF, COURT]:
		await _settle(stream, point)
		_check(stream.reserved_bytes > 0 and stream.reserved_bytes <= near, "Keep nearby scenery under pressure")
		for asset in stream._assets:
			if asset.distance < 1. and asset.cost <= near and not stream._active.has(asset.id):
				_check(stream.reserved_bytes + asset.cost > near, "No affordable foreground mesh was skipped")
	_check(stream.pressure_events == 1, "Pressure remains active across crossings")
	stream.used = 720 * Stream.MIB
	for i in 160:
		stream.update(COURT, Vector3.ZERO, false)
	await _settle(stream, COURT)
	_check(stream.reserved_bytes >= full and stream.failures == 0, "Recovered experimental detail")
	stream.close()
	base.free()
