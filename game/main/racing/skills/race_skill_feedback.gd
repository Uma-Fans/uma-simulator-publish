extends RefCounted

## Protocol 3 exposes active effects plus IDs used in the last 30 ticks.
## It does not identify the caster or give start times, branches or gross heals.
## Keep inference here so an event stream can call trigger() directly.
signal triggered(id: int, kind: int, incoming: bool)

const Art := preload("res://game/main/ui/skills/skill_icon.gd")
const RunnerSnapshot := preload("res://game/main/apis/race/models/RunnerSnapshot.gd")
const RaceConstants := preload("res://game/main/apis/race/RaceConstants.gd")
const BANNER_SECONDS := 2.1
const HZ := float(RaceConstants.TICK_RATE)

class Notice:
	var id: int
	var incoming: bool
	var net_hp: float
	var start_tick: int
	var priority: int
	var duration: int
	var remaining: int
	var age := 0.0


var notices: Array[Notice] = []
var last_recovery := 0.0
var _tick := -1
var _hp := 0.0
var _active: Dictionary[int, bool] = {}
var _owned: Dictionary[int, bool] = {}
var _has_loadout := false


func set_owned(ids: Array[int]) -> void:
	_owned.clear()
	for id in ids:
		_owned[id] = true
	_has_loadout = true


func observe(tick: int, runner: RunnerSnapshot, length: float) -> void:
	if tick <= _tick:
		return
	var active: Dictionary[int, bool] = {}
	for id in runner.active:
		active[id] = true
	for notice in notices:
		# Skip stale banners when a replay or connection jumps ahead.
		notice.age = maxf(notice.age, (tick - notice.start_tick) / HZ)
		if not active.has(notice.id):
			notice.remaining = 0
		else:
			notice.remaining = maxi(0, notice.remaining - (tick - _tick))
	last_recovery = maxf(0.0, runner.hp - _hp) if _tick >= 0 else 0.0
	# A fresh grid contains pre-race passives. Resuming mid-race instead
	# establishes a silent baseline, even if an effect is still running.
	var announce := _tick >= 0 or tick == 0
	_tick = tick
	if announce:
		var heals := 0
		for id: int in active:
			if not _active.has(id) and Art.effect(id) == Art.Kind.RECOVERY:
				heals += 1
		for id: int in active:
			if _active.has(id):
				continue
			var incoming := _has_loadout and not _owned.has(id) and (
					Art.effect(id) == Art.Kind.DISRUPTION or id == 110581)
			var duration := ceili(Art.seconds_per_km(id) * length / 1000.0 * HZ)
			var gain := last_recovery if heals == 1 and Art.effect(id) == Art.Kind.RECOVERY else 0.0
			trigger(id, duration, incoming, gain)
		# Repeated activations can hide in the recent-ID window. Simultaneous
		# heals cannot be split. Report a positive delta just once.
		if last_recovery > 0.0 and heals != 1:
			trigger(0, 0, false, last_recovery)
	_hp = runner.hp
	_active = active


func trigger(id: int, duration_ticks: int, incoming: bool, net_hp: float) -> void:
	for i in notices.size():
		if notices[i].id == id:
			notices.remove_at(i)
			break
	var notice := Notice.new()
	notice.id = id
	notice.start_tick = _tick
	notice.duration = duration_ticks
	notice.remaining = duration_ticks
	notice.incoming = incoming
	notice.net_hp = net_hp
	# Keep incoming effects and net recoveries legible during a burst.
	notice.priority = 2 if incoming or net_hp > 0 else int(Art.kind(id) == Art.Kind.SIGNATURE)
	var index := 0
	while index < notices.size() and notices[index].start_tick == _tick and notices[index].priority > notice.priority:
		index += 1
	notices.insert(index, notice)
	triggered.emit(id, Art.Kind.RECOVERY if id == 0 else Art.kind(id), incoming)


func advance(delta: float) -> bool:
	var redraw := false
	for i in range(notices.size() - 1, -1, -1):
		var notice := notices[i]
		redraw = redraw or notice.age < BANNER_SECONDS
		notice.age += delta
		if notice.age >= BANNER_SECONDS and notice.remaining <= 0:
			notices.remove_at(i)
			redraw = true
	return redraw


func visible_count() -> int:
	return notices.size()


func remaining_ticks(id: int) -> int:
	for notice in notices:
		if notice.id == id:
			return notice.remaining
	return 0
