## A single slot from background decode through budgeted main-thread attachment.
extends RefCounted

const Walker := preload("res://game/main/npc/walker.gd")
const Roster := preload("res://game/main/player/character_roster.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const MAX_MODELS := 12
const KEEP_SPARES := 3
const UNLOAD_DISTANCE := 55.0
# Reserve the rest of a 60 Hz frame for the rig, animation and rendering.
# Scene generation itself cannot be interrupted once it starts.
const ATTACH_BEFORE_USEC := 4000
const MAX_DEFERRALS := 3

var pending: Walker
var attach_count := 0
var attach_usec := 0
var deferred_count := 0
var _rig: Roster.SharedRig
var _task := -1
var _slug := ""
var _frame := -1
var _started := 0
var _last_poll := -1
var _deferrals := 0
# Each placement or profile swap creates a new Profile. A reused slot
# number can never pick up a previous classmate's mesh or nameplate.
var _parked: Dictionary[Walker.Profile, Walker.Parked] = {}
var reuse_count := 0


func busy() -> bool:
	return _task != -1 or pending != null


func cancel() -> void:
	pending = null


func clear() -> void:
	cancel()
	trim()


# The current cast and any background decode stay intact. A parked body
# chosen for reuse has no decode in progress, so re-survey it next time.
func trim() -> void:
	if pending and _parked.has(pending.profile):
		cancel()
	for cached in _parked.values():
		cached.body.free()
	_parked.clear()


func close() -> void:
	clear()
	if busy():
		finish(Vector3.ZERO)


func _release_oldest() -> void:
	var oldest: Walker.Profile = _parked.keys()[0]
	_parked[oldest].body.free()
	_parked.erase(oldest)


func begin_physics() -> void:
	# Catch-up physics ticks share one rendering budget.
	var frame := Engine.get_process_frames()
	if frame != _frame:
		_frame = frame
		_started = Time.get_ticks_usec()
		# A race can suspend campus polling while a cancelled import finishes.
		# Drain the job here without waiting or attaching a hidden actor.
		if not pending and _task >= 0 and WorkerThreadPool.is_task_completed(_task):
			finish(Vector3.ZERO)
		# Teleports can retire the entire cast at once. Drain the excess
		# outside the detail survey, once per display frame at most.
		if _parked.size() > KEEP_SPARES and not (pending and _parked.has(pending.profile)):
			_release_oldest()


func poll(player: Vector3) -> void:
	if not busy() or _last_poll == _frame:
		return
	if _task != -1 and not WorkerThreadPool.is_task_completed(_task):
		return
	_last_poll = _frame
	if pending and Time.get_ticks_usec() - _started >= ATTACH_BEFORE_USEC and _deferrals < MAX_DEFERRALS:
		_deferrals += 1
		deferred_count += 1
		return
	finish(player)


func finish(player: Vector3) -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	# A character swap, a roster replacement or a teleport can invalidate
	# the request while the file is being decoded.
	if is_instance_valid(pending) and pending.visible and not pending.visual and not pending.route.is_empty() \
			and pending.profile.slug == _slug and pending.position.distance_to(player) <= UNLOAD_DISTANCE:
		var started := Time.get_ticks_usec()
		var cached: Walker.Parked = _parked.get(pending.profile)
		if cached:
			_parked.erase(pending.profile)
			reuse_count += 1
		pending.detail(true, _rig, cached)
		attach_usec += Time.get_ticks_usec() - started
		attach_count += 1
	pending = null
	_rig = null


func update(walkers: Dictionary[int, Walker], player: Vector3, camera: Camera3D = null) -> void:
	var ids := walkers.keys()
	# Give loaded models a few metres of leeway so two distant walkers
	# trading places do not keep reloading each other's GLBs.
	var priority := {}
	for id: int in ids:
		var w := walkers[id]
		priority[id] = player.distance_to(w.position) - (4. if w.visual else 0.) if w.visible else INF
	ids.sort_custom(func(a: int,b: int) -> bool:
		return priority[a] < priority[b])
	# Visibility only affects queue order. Turning the camera cannot evict
	# already-loaded neighbours, and greeters always come first.
	var next: Walker
	var best := INF
	for i: int in ids.size():
		var w: Walker = walkers[ids[i]]
		var distance := w.position.distance_to(player)
		if not w.visible or i >= MAX_MODELS or distance > UNLOAD_DISTANCE:
			if w == pending:
				cancel()
			if w.visual:
				if Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL:
					# Do not reserve detached GLBs after the normal distance cutoff.
					w.detail(false)
					continue
				if _parked.size() >= MAX_MODELS + KEEP_SPARES:
					_release_oldest()
				_parked[w.profile] = w.park()
		elif not w.visual and not busy() and distance < 46. and not w.route.is_empty():
			var score := distance
			if distance > 5.3 and camera and not camera.is_position_in_frustum(w.global_position + Vector3.UP):
				score += 10.
			if score < best:
				best = score
				next = w
	if next:
		pending = next
		_deferrals = 0
		_slug = next.profile.slug
		if _parked.has(next.profile):
			return
		_rig = Roster.shared_rig(_slug)
		if _rig:
			_task = WorkerThreadPool.add_task(_rig.decode)
