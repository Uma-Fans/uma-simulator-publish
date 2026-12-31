extends RefCounted

## Presentation estimates only. Protocol 3 exposes neither the physics revision
## nor a contact normal, the paid drive fraction or a forecast of the route.
const Limits := preload("res://game/main/apis/race/RaceConstants.gd")
const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const Runner := preload("res://game/main/apis/race/models/RunnerSnapshot.gd")
const Phase := preload("res://game/main/apis/race/models/RacePhase.gd")
const Entry := preload("res://game/main/apis/race/models/RaceEntry.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const Athlete := preload("res://game/main/racing/runners/athlete.gd")
const Art := preload("res://game/main/ui/skills/skill_icon.gd")
const FX := preload("res://game/main/racing/skills/race_skill_fx.gd")

var normal := 20.0
var driving := false
var pushing := false
var spurt := false
var blocked := false
var draft := 0.0
var pulse := 0.0
var efficiency := 1.0
var push_cost := 0.0
var hp_per_second := -1.0
var sprint_metres := 0.0
var budget := 0
var rivals: FX
var _pedal := 0.0
var _push_seconds := 0.0
var _player := 0
var _tick := -1
var _blocked_until := -1
var _entries: Dictionary[int, Entry] = {}
var _previous: Dictionary[int, Runner] = {}
var _flashes: Dictionary[int, int] = {}


func setup(world: Node3D, grid: Array[Entry], controlled: int, quality: Settings.Quality) -> void:
	_player = controlled
	budget = 3 if quality == Settings.Quality.HIGH else 2 if quality == Settings.Quality.BALANCED else 0
	for entry in grid:
		_entries[entry.runnerId] = entry
	if budget:
		rivals = FX.new()
		rivals.configure_rivals(budget)
		world.add_child(rivals)


func skill(id: int, kind: int, incoming: bool) -> void:
	if not incoming and (kind == Art.Kind.SIGNATURE or Art.effect(id) in [Art.Kind.SPEED, Art.Kind.ACCELERATION]):
		pulse = 1.0


func observe(frame: RaceSnapshot, length: float) -> void:
	if frame.tick <= _tick:
		return
	var contiguous := _tick >= 0 and frame.tick == _tick + 1
	var recent := _tick >= 0 and frame.tick - _tick <= 3 and not frame.finished
	if not recent:
		_flashes.clear()
	var hero: Runner
	for runner in frame.field:
		var id := runner.runnerId
		if id == _player:
			hero = runner
		elif recent and rivals and _previous.has(id) and runner.finishTime == null:
			for key in runner.active:
				if key not in _previous[id].active and key in _entries[id].skills:
					_flashes[id] = key
					break
	if hero:
		spurt = hero.spurt and hero.finishTime == null and not frame.finished
		_estimate(hero, length, frame.tick - _tick if recent else 0)
		_traffic(hero, frame, contiguous)
	# Always advance the baseline, including offscreen, distant and capped rivals.
	for runner in frame.field:
		_previous[runner.runnerId] = runner
	_tick = frame.tick


func _traffic(hero: Runner, frame: RaceSnapshot, contiguous: bool) -> void:
	draft = 0.0
	blocked = false
	if not contiguous or frame.finished or hero.finishTime != null or not _previous.has(_player):
		_blocked_until = -1
		return
	var old := _previous[_player]
	var nearest := 5.0
	var pinched := false
	for rival in frame.field:
		var gap := rival.metres - hero.metres
		var offset := absf(rival.lane - hero.lane)
		if gap <= 0 or gap >= nearest or offset >= .8 or rival.finishTime != null:
			continue
		if gap < 1.5:
			pinched = pinched or (gap < .94 and offset < .65)
		elif hero.speed >= 5 and rival.speed >= 5 and hero.metres > old.metres \
				and _previous.has(rival.runnerId) and rival.metres > _previous[rival.runnerId].metres:
			nearest = gap
			draft = minf(1, (5 - gap) / 2) * (1 - offset / .8)
	# The server's blocked bit alone also covers unobstructed drafting.
	if not driving or not pinched:
		_blocked_until = -1
	elif hero.blocked and (old.speed - hero.speed > .32 or hero.metres <= old.metres):
		_blocked_until = frame.tick + 4
	blocked = frame.tick <= _blocked_until
	if blocked:
		draft = 0.0


static func surcharge(length: float) -> float:
	if length < 1600.0:
		return maxf(.68, .32 + .52 * clampf((length - 1200.0) / 400.0, 0.0, 1.0))
	return .48 + .36 * pow(1600.0 / length, 3)


static func campus_surcharge(length: float, debt: float, seconds := 0.0) -> float:
	var sustained := .70 * smoothstep(4, 9, seconds)
	var premium := minf(.55, -.40 + .70 * smoothstep(55, 135, debt) + sustained)
	return surcharge(length) * (1.0 + premium)


# Nominal flat pace for the lens and local motion forecast only. Do not
# guess the server's skill, surface adjustment or per-section draw.
func _normal(hero: Runner, length: float) -> float:
	var base := 20.0 - (length - 2000.0) / 1000.0
	if not _entries.has(_player):
		return base
	if _entries.size() > 1 and hero.phase < Phase.Value.LATE:
		# v6 pack reference. Personal catch-up, yielding and the physics
		# revision of a resumed race are not part of the public snapshot.
		return .97 * base + .045
	var entry := _entries[_player]
	var factor := Vector3(.978, .991, .975)
	match entry.style:
		"FrontRunner":
			factor = Vector3(1.0, .98, .962)
		"LateSurger":
			factor = Vector3(.938, .998, .994)
		"EndCloser":
			factor = Vector3(.931, 1, 1)
	var late := hero.phase >= Phase.Value.LATE
	var bonus := sqrt(500.0 * (entry.stats.speed + 400)) * .002 if late else 0.0
	return base * factor[mini(2, hero.phase)] + bonus + .045


func _estimate(hero: Runner, length: float, steps: int) -> void:
	normal = _normal(hero, length)
	# Use elapsed race ticks, not the time between network packets. Ignore
	# resets, net heals and impossible jumps. Feedback owns heal banners.
	if steps <= 0 or not _previous.has(_player) or hero.speed < .01:
		hp_per_second = -1.0
	else:
		var seconds := float(steps) / Limits.TICK_RATE
		var rate := (_previous[_player].hp - hero.hp) / seconds
		if rate < 0 or rate > 300:
			hp_per_second = -1.0
		elif hp_per_second < 0:
			hp_per_second = rate
		else:
			hp_per_second = lerpf(hp_per_second, rate, 1.0 - exp(-seconds / .30))
	# P3 has no input history on resume. Count only observed strides and
	# present this as an estimate, never as a server meter.
	if hero.phase < Phase.Value.LATE and hero.speed > 0 and hero.hp > 0:
		var excess := clampf((hero.speed - normal) / 2.8, 0, 1)
		for i in steps:
			var decay := .10 - .075 * smoothstep(4, 9, _push_seconds)
			_pedal = 1.0 if pushing else maxf(0, _pedal - decay)
			var paid := maxf(_pedal, excess)
			_push_seconds += paid * paid / Limits.TICK_RATE
	var early := minf(hero.metres, 2.0 * length / 3.0)
	var debt := hero.maxHp - hero.hp - .91 * early - 2.05 * (hero.metres - early)
	var budget := .70 + .30 * smoothstep(1000.0, 1600.0, length)
	efficiency = 1.0 - smoothstep(180.0, 280.0, debt / budget)
	if hero.hp <= 0:
		efficiency = 0.0
	var remaining := maxf(0, length - hero.metres)
	var late := minf(remaining, length / 3.0)
	var cruise := .92 * (remaining - late) + 1.4 * late
	# Preview only the additional effort premium for the next three seconds.
	# Do not count a future heal, wake, terrain roll or an unearned speed gain.
	var distance := minf(remaining, 3.0 * maxf(hero.speed, 0))
	var approach := minf(remaining - late, distance)
	var premium := .92 * approach * campus_surcharge(length, debt, _push_seconds)
	push_cost = premium + 1.4 * (distance - approach) * .08
	var extra := premium if pushing else 0.0
	sprint_metres = clampf((hero.hp - cruise - extra) / .65, 0.0, late)


func animate(delta: float, camera: Camera3D, actors: Dictionary[int, Athlete]) -> void:
	pulse = maxf(0, pulse - delta / .42)
	if not rivals:
		return
	for id in _flashes:
		var actor := actors[id]
		if actor.position.distance_squared_to(actors[_player].position) <= 22.0 * 22.0 \
				and camera.is_position_in_frustum(actor.global_position + Vector3.UP):
			rivals.announce(actor, _flashes[id])
	_flashes.clear()
	rivals.animate_rivals(delta, camera, actors[_player].position)
