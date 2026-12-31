## Queue only visible tiles. Detail and fitting-room requests take priority.
## Import on a worker, then build at most one neutral model per rendered frame.
extends Node

signal changed(slug: String)

const Roster := preload("res://game/main/player/character_roster.gd")
const Wardrobe := preload("res://game/main/player/wardrobe.gd")
const Stage := preload("res://game/main/ui/portraits/portrait_stage.gd")
const CACHE_LIMIT := 48

var wardrobe := Wardrobe.new()
var _view: Stage
var _cache: Dictionary[String, Texture2D] = {}
var _pending := {}
var _live: Array[Dictionary] = []
var _rendering := ""
var _trim_after_capture := false
var _task := -1
var _job: Wardrobe.Prepared
var _receiver: Callable
var _fallback := false
var _obsolete := false


func _ready() -> void:
	set_process(false)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func refresh(slug: String) -> void:
	changed.emit(slug)


# Visible tiles hold their own texture. Drop reusable copies and the studio
# framebuffer without interrupting an in-flight readback or live preview.
func trim() -> void:
	_cache.clear()
	if not _rendering.is_empty():
		_trim_after_capture = true
	elif _view:
		_view.queue_free()
		_view = null


static func cache_key(slug: String, style_id: String) -> String:
	return slug + "/" + style_id


func request(slug: String, receive: Callable) -> void:
	if slug.is_empty() or DisplayServer.get_name() == "headless":
		return
	var key := cache_key(slug, wardrobe.resolve(slug))
	if _cache.has(key):
		receive.call(_cache[key])
		return
	if not _pending.has(key):
		_pending[key] = []
	_pending[key].append(receive)
	set_process(true)


func request_live(slug: String, style: String, receive: Callable, fallback := true) -> void:
	_live.push_front({"slug": slug, "style": style, "receive": receive, "fallback": fallback})
	set_process(true)


# A held browse key may enqueue many candidates before a single decode
# completes. Drop old requests before scene creation, preserving the base.
func cancel_live(receiver: Callable) -> void:
	for i in range(_live.size() - 1, -1, -1):
		if _live[i].receive == receiver:
			_live.remove_at(i)
	if _task >= 0 and _receiver == receiver:
		_obsolete = true


func _start(slug: String, style: String, receiver: Callable, fallback := true) -> void:
	_obsolete = false
	_fallback = fallback and not style.is_empty()
	_job = wardrobe.prepare(slug, style)
	_receiver = receiver
	_task = WorkerThreadPool.add_task(_job.decode)


func _process(_delta: float) -> void:
	if not _rendering.is_empty():
		return
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			if not _obsolete:
				_deliver()
			_job = null
			_receiver = Callable()
		return
	while not _live.is_empty():
		var item: Dictionary = _live.pop_front()
		if item.receive.is_valid():
			_start(item.slug, item.style, item.receive, item.fallback)
			return
	while not _pending.is_empty():
		var key: String = _pending.keys()[0]
		if not _pending[key].any(func(cb: Callable) -> bool: return cb.is_valid()):
			_pending.erase(key)
			continue
		_start(key.get_slice("/", 0), key.get_slice("/", 1), Callable())
		return
	set_process(false)


func _deliver() -> void:
	if not _receiver.is_null():
		if _receiver.is_valid():
			var live := _job.instantiate(false)
			if not live and _fallback:
				request_live(_job.slug, "", _receiver)
			else:
				_receiver.call(live)
		return
	var key := cache_key(_job.slug, _job.style)
	if not _pending[key].any(func(cb: Callable) -> bool: return cb.is_valid()):
		_pending.erase(key)
		return
	var model := _job.instantiate(false)
	if not model:
		if _fallback:
			var original := cache_key(_job.slug, "")
			if not _pending.has(original):
				_pending[original] = []
			_pending[original].append_array(_pending[key])
		_pending.erase(key)
		return
	if not _view:
		_view = Stage.new()
		_view.thumbnail = true
		add_child(_view)
	_rendering = key
	_view.present(model, _job.slug, false)
	RenderingServer.frame_post_draw.connect(_capture.bind(model), CONNECT_ONE_SHOT)


func _capture(model: Node3D) -> void:
	var image := _view.get_texture().get_image()
	model.queue_free()
	if image and not image.is_empty():
		image.generate_mipmaps()
		if _cache.size() >= CACHE_LIMIT:
			_cache.erase(_cache.keys()[0])
		_cache[_rendering] = ImageTexture.create_from_image(image)
		for callback: Callable in _pending[_rendering]:
			if callback.is_valid():
				callback.call(_cache[_rendering])
	_pending.erase(_rendering)
	_rendering = ""
	if _trim_after_capture:
		_trim_after_capture = false
		trim()
