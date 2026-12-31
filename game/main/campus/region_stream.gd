## Independent visual resources for the cells around a player. A mesh shared
## by several cells is loaded and charged once. No physics nodes are replaced.
extends RefCounted

signal memory_pressure

const Index := preload("res://game/main/campus/region_index.gd")
const MIB := 1024 * 1024
const CELL := 32.
const MAX_PENDING := 4
const MAX_ATTACH := 4
const RELEASE_FRAMES := 5
# Measured separately from the fixed base and character/viewport allocations.
# These are limits on additional geometry, not estimates of physical VRAM.
const DETAIL_MIB := [400, 144, 72]
# Soft watermarks for Godot allocations. A platform-specific adapter budget
# may be lower. Retain a small near set on experimental even where the base
# alone exceeds its soft target. High follows the explicit quality choice.
const WATERMARK_MIB := [0, 1856, 928]
const NEAR_MIB := [0, 0, 24]
const RECOVERY_MIB := 32
const DISTANCE := [128., 48., 32.]
const MARGIN := 16.


class Detail:
	var id: int
	var cost: int
	var path: String
	var simple: ArrayMesh
	var instances: Array[MeshInstance3D] = []
	var distance := INF
	var score := INF
	var failed := false

	func swap(mesh: ArrayMesh) -> void:
		for instance in instances:
			instance.mesh = mesh


class Placement:
	var asset: Detail
	var rect: Rect2

	func distance_to(at: Vector2) -> float:
		return at.distance_to(at.clamp(rect.position, rect.end))


var _cells: Dictionary[Vector2i, Array] = {}
var _assets: Array[Detail] = []
var _active: Dictionary[int, Detail] = {}
var _pending: Dictionary[int, Detail] = {}
var _wanted: Dictionary[int, Detail] = {}
var _queue: Array[Detail] = []
var _retired: Dictionary[int, int] = {}
var _last := Vector2.INF
var _velocity := Vector2.ZERO
var _tier: int
var _frame := 0
var _suspended := false
var _limit: int
var _projected := 0
var _recover_after := 0
var pressure_events := 0
var reserved_bytes := 0
var peak_bytes := 0
var loads := 0
var evictions := 0
var discarded := 0
var failures := 0


func _init(map: Node3D, tier: int) -> void:
	_tier = tier
	_limit = DETAIL_MIB[tier] * MIB
	var costs: PackedInt64Array = map.get_meta("region_bytes")
	for i in costs.size():
		var asset := Detail.new()
		asset.id = i
		asset.path = Index.detail_path(i)
		asset.cost = costs[i]
		_assets.append(asset)
	for part in map.get_children():
		if not part.has_meta("region_mesh"):
			continue
		var asset := _assets[part.get_meta("region_mesh")]
		asset.simple = part.mesh
		asset.instances.append(part)
		var bounds: AABB = part.transform * part.get_aabb()
		var placement := Placement.new()
		placement.asset = asset
		placement.rect = Rect2(Vector2(bounds.position.x, bounds.position.z), Vector2(bounds.size.x, bounds.size.z))
		var start := Vector2i((placement.rect.position / CELL).floor())
		var end := Vector2i((placement.rect.end / CELL).floor())
		for x in range(start.x, end.x + 1):
			for z in range(start.y, end.y + 1):
				var key := Vector2i(x, z)
				if not _cells.has(key):
					_cells[key] = []
				_cells[key].append(placement)


func active_ids() -> Array[int]:
	return _active.keys()


func pending_count() -> int:
	return _pending.size()


func settled() -> bool:
	return _queue.is_empty() and _pending.is_empty() and _retired.is_empty()


func update(at: Vector3, velocity: Vector3, hidden: bool) -> void:
	_frame += 1
	if _retired.has(_frame):
		reserved_bytes -= _retired[_frame]
		_retired.erase(_frame)
	if not hidden:
		var here := Vector2(at.x, at.z)
		var motion := Vector2(velocity.x, velocity.z)
		# Refresh once on stopping so a final short step gets the correct
		# nearby set even if it fell within the two-metre survey interval.
		var stopped := motion.is_zero_approx() and not _velocity.is_zero_approx()
		var moved := stopped or _last.distance_squared_to(here) >= 4. or _velocity.distance_squared_to(motion) >= 16.
		var revised := false
		if WATERMARK_MIB[_tier] and (moved or _suspended or _queue or _pending or _frame % 30 == 1):
			revised = _adjust_limit(_device_usage())
		if revised or _suspended or moved:
			_suspended = false
			_last = here
			_velocity = motion
			_plan(here, motion)
	_collect()
	if not hidden:
		_request()


func _device_usage() -> int:
	var device := RenderingServer.get_rendering_device()
	return device.get_memory_usage(RenderingDevice.MEMORY_TOTAL) if device else 0


func _adjust_limit(observed: int) -> bool:
	if observed <= 0:
		return false
	# During a burst the device may already report some pending uploads.
	# Keep the larger of the observed and reserved totals, never sum both.
	_projected = observed if _pending.is_empty() else maxi(observed, _projected)
	var headroom: int = WATERMARK_MIB[_tier] * MIB - _projected
	var maximum: int = DETAIL_MIB[_tier] * MIB
	var target := clampi(reserved_bytes + headroom, NEAR_MIB[_tier] * MIB, maximum)
	if target < _limit:
		if _limit == maximum:
			pressure_events += 1
			memory_pressure.emit()
		_limit = target
		_recover_after = _frame + 120
		return true
	# Gradually restore detail even when only part of the allowance fits.
	# Leave spare room after recovery to avoid reloading on small oscillations.
	var recovered := mini(maximum, reserved_bytes + headroom - RECOVERY_MIB * MIB)
	if recovered > _limit and _frame >= _recover_after and _retired.is_empty() and _pending.is_empty():
		_limit = recovered
		return true
	return false


func _plan(here: Vector2, velocity: Vector2) -> void:
	var radius: float = DISTANCE[_tier]
	var search := Vector2.ONE * (radius + MARGIN)
	var start := Vector2i(((here - search) / CELL).floor())
	var end := Vector2i(((here + search) / CELL).floor())
	var ahead := here + velocity.limit_length(20.) * .8
	for asset in _assets:
		asset.distance = INF
		asset.score = INF
	for x in range(start.x, end.x + 1):
		for z in range(start.y, end.y + 1):
			for placement: Placement in _cells.get(Vector2i(x, z), []):
				var asset := placement.asset
				var distance := placement.distance_to(here)
				asset.distance = minf(asset.distance, distance)
				# Preserve all directions close up. A fast approach only
				# advances the queue, a camera turn never evicts a neighbour.
				asset.score = minf(asset.score, minf(distance, placement.distance_to(ahead) + 8.))
	var candidates: Array[Detail] = []
	for asset in _assets:
		if not asset.failed and (asset.score <= radius or
				(asset.distance <= radius + MARGIN and _active.has(asset.id))):
			candidates.append(asset)
	candidates.sort_custom(func(a: Detail, b: Detail) -> bool:
		return a.score < b.score if a.score != b.score else a.id < b.id)
	_queue.clear()
	_wanted.clear()
	var remaining := _limit
	for asset in candidates:
		if asset.cost > remaining:
			continue
		remaining -= asset.cost
		_wanted[asset.id] = asset
		if not _active.has(asset.id) and not _pending.has(asset.id):
			_queue.append(asset)
	for id in _active.keys():
		if not _wanted.has(id):
			_evict(_active[id])


func _request() -> void:
	while _queue and _pending.size() < MAX_PENDING:
		var asset := _queue.front() as Detail
		if reserved_bytes + asset.cost > _limit:
			return
		_queue.pop_front()
		if not ResourceLoader.exists(asset.path) or ResourceLoader.load_threaded_request(asset.path, "ArrayMesh") != OK:
			_missing(asset)
			continue
		_pending[asset.id] = asset
		reserved_bytes += asset.cost
		_projected += asset.cost
		peak_bytes = maxi(peak_bytes, reserved_bytes)


func _collect() -> void:
	var count := 0
	for id in _pending.keys():
		var asset := _pending[id]
		var status := ResourceLoader.load_threaded_get_status(asset.path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		# Collect even an obsolete or failed job to release the loader's reference.
		var mesh := ResourceLoader.load_threaded_get(asset.path) as ArrayMesh
		_pending.erase(id)
		if not _wanted.has(id):
			discarded += 1
			_retire(asset.cost)
		elif status != ResourceLoader.THREAD_LOAD_LOADED or not Index.bind_detail(mesh, asset.simple):
			_missing(asset)
			_retire(asset.cost)
		else:
			asset.swap(mesh)
			_active[id] = asset
			loads += 1
		count += 1
		if count >= MAX_ATTACH:
			break


func _missing(asset: Detail) -> void:
	asset.failed = true
	failures += 1
	push_warning("Keeping simple campus scenery. Could not load " + asset.path)


func _retire(cost: int) -> void:
	var until := _frame + RELEASE_FRAMES
	_retired[until] = _retired.get(until, 0) + cost


func _evict(asset: Detail) -> void:
	asset.swap(asset.simple)
	_active.erase(asset.id)
	_retire(asset.cost)
	evictions += 1


func trim() -> void:
	_suspended = true
	_queue.clear()
	_wanted.clear()
	for asset in _active.values():
		_evict(asset)


func close() -> void:
	# Only the teardown path may wait. Normal play always polls instead.
	for asset in _pending.values():
		ResourceLoader.load_threaded_get(asset.path)
	_pending.clear()
