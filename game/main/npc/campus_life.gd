extends Node3D

const I18n := preload("res://game/main/i18n/i18n.gd")
const Book := preload("res://game/main/career/book.gd")
const Guide := preload("res://game/main/ui/hud.gd")
const Walker := preload("res://game/main/npc/walker.gd")
const Paths := preload("res://game/main/npc/campus_routes.gd")
const Doors := preload("res://game/main/campus/doors/doors.gd")
const FreeRoam := preload("res://game/main/npc/free_roam.gd")
const Clock := preload("res://game/main/campus/academy_clock.gd")
const WalkerModels := preload("res://game/main/npc/walker_models.gd")
const CharacterMaterials := preload("res://game/main/rendering/character_materials.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const TALK_DISTANCE := 2.65
const KEEP_NEAR := 14.0

@onready var career: Book = $"../Career"
@onready var guide: Guide = $"../HUD/Guide"
@onready var doors: Doors = $"../Doors"
@onready var clock: Clock = $"../Clock"

var walkers: Dictionary[int, Walker] = {}
var nearby := 0
var _day := ""
var _refresh := true
var _restoring := false
var _level_clock := 0.0
var _player_slug := ""
var _speaker := 0
var _talk_left := 0.0
var models := WalkerModels.new()
var _people: Array[Walker] = []
var _crowd := PackedVector3Array()
var _motions := PackedVector3Array()
var _push := PackedVector3Array()
var _anchors := PackedVector3Array()
var _pairs: Array[Vector2i] = []


func _ready() -> void:
	I18n.events.language_changed.connect(_language_changed)
	career.season.changed.connect(_schedule)
	career.season.cleared.connect(_clear)
	career.player.character_changed.connect(_switch_classmate)
	get_tree().physics_frame.connect(models.begin_physics)
	CharacterMaterials.prewarm(self, career.player.model)


func _language_changed() -> void:
	for walker in walkers.values():
		walker.profile = FreeRoam.profile(walker.profile.slug, walker.runner_id)
		walker.refresh_tag()
	if nearby:
		guide.show_contact(walkers[nearby], walkers[nearby].profile.name)
		if _speaker:
			guide.prompts.greeting = FreeRoam.greeting(clock.minutes, walkers[_speaker].tip)


func _selected_slug() -> String:
	var player := career.player
	return player.roster[player.selected] if player.selected >= 0 else ""


func _switch_classmate(_title: String, _index: int, _count: int) -> void:
	if career.season.campus_snapshot or _refresh or not _day.is_empty():
		return
	var slug := _selected_slug()
	# Swap just the selected classmate. Everyone else keeps their route,
	# position and loaded model when Tab or the gallery changes the player.
	for w: Walker in walkers.values():
		if slug and FreeRoam.identity(w.profile.slug) == FreeRoam.identity(slug):
			w.detail(false)
			w.profile = FreeRoam.profile(_player_slug, w.runner_id)
			_level_clock = 0.0
			if nearby == w.runner_id:
				_set_nearby(0)
			break
	_player_slug = slug


func _schedule() -> void:
	var saved := career.season.campus_snapshot
	var stamp := "%s-%d" % [saved.view.careerId, saved.view.turn] if saved else ""
	if stamp != _day:
		_clear()
		_day = stamp


func _clear() -> void:
	models.clear()
	_restoring = false
	_anchors.clear()
	for walker: Walker in walkers.values():
		walker.hide()
		walker.queue_free()
	walkers.clear()
	_people.clear()
	guide.show_classmates(PackedVector3Array())
	_day = ""
	_refresh = true
	_level_clock = 0.0
	_set_nearby(0)


# While the campus is covered, retain everything needed for the first frame
# back. Only release distant, off-camera bodies, never routes or colliders.
func trim_caches() -> void:
	models.trim()
	if Settings.memory_tier != Settings.MemoryTier.EXPERIMENTAL or not get_viewport().disable_3d:
		return
	var camera := get_viewport().get_camera_3d()
	if not camera:
		return
	var planes := camera.get_frustum()
	for w: Walker in walkers.values():
		if not w.visual or w.global_position.distance_squared_to(career.player.global_position) <= KEEP_NEAR * KEEP_NEAR:
			continue
		var centre := w.global_position + Vector3.UP
		for plane in planes:
			# Keep a margin for the whole moving character, hair and nameplate.
			if plane.distance_to(centre) > 2.0:
				w.detail(false)
				_restoring = true
				break
	if models.busy():
		models.cancel()
		_restoring = true


func _spawn_local() -> void:
	_player_slug = _selected_slug()
	var slugs := FreeRoam.classmates(career.player.roster, _player_slug)
	for group: Dictionary in FreeRoam.GROUPS:
		for i: int in group.count:
			var id := walkers.size() + 1
			var slug := slugs[id - 1] if id <= slugs.size() else ""
			var npc := Walker.new()
			add_child(npc)
			npc.place(id, group.activity, FreeRoam.profile(slug, id), FreeRoam.route(group, i),
					doors, (i + 0.5) / group.count, group.tip)
			walkers[id] = npc


func _spawn() -> void:
	_refresh = false
	var saved := career.season.campus_snapshot
	if not saved:
		_spawn_local()
		return
	var slots: Dictionary[String, int] = {}
	var paths: Dictionary[int, PackedInt32Array] = {}
	for runner in saved.view.runners:
		if runner.plan == null:
			continue
		var id := runner.record.runnerId
		var job := Paths.activity(runner.plan)
		var index := int(slots.get(job,0))
		var route := Paths.for_plan(runner.plan,index)
		slots[job] = index+1
		var key := Paths.ROUTES.find(route)
		if not paths.has(key):
			paths[key] = PackedInt32Array()
		paths[key].append(id)
	for key: int in paths:
		var ids := paths[key]
		for i: int in ids.size():
			var id := ids[i]
			var npc := Walker.new()
			add_child(npc)
			var runner := saved.profile(id)
			npc.place(id, Paths.activity(saved.runners[id].plan), FreeRoam.profile(runner.slug, id),
					Paths.ROUTES[key], doors, (i + 0.5) / ids.size())
			walkers[id] = npc


func _physics_process(delta: float) -> void:
	if career.state not in [Book.State.CAMPUS,Book.State.WORKOUT] or guide.help_open:
		return
	if _refresh:
		_spawn()
		_people.assign(walkers.values())
		_crowd.resize(_people.size() + 1)
		_motions.resize(_crowd.size())
		_push.resize(_crowd.size())
	var camera := get_viewport().get_camera_3d()
	models.poll(career.player.global_position)
	_level_clock -= delta
	var survey := _level_clock <= 0
	if survey or (_restoring and not models.busy()):
		models.update(walkers, career.player.global_position, camera)
		_restoring = _restoring and models.busy()
	if survey:
		_level_clock = 0.12
	var training := career.state == Book.State.WORKOUT
	var player := career.player.global_position
	var closest := TALK_DISTANCE
	var candidate := 0
	_talk_left -= delta
	if _speaker and _talk_left <= 0:
		_set_nearby(nearby)
	# Read every position before moving anyone. A pair meeting head-on
	# should see the same gap and step aside in opposite directions.
	_crowd[0] = player
	_motions[0] = career.player.velocity.slide(Vector3.UP)
	var count := 1
	for w in _people:
		var active := not w.route.is_empty() and not (training and career.field.partners.ids.has(w.runner_id))
		if active != w.visible:
			w.visible = active
			w.collision_layer = Walker.WALKER_LAYER if active else 0
		if w.visible:
			_crowd[count] = w.position
			_motions[count] = Vector3.ZERO if w.runner_id == _speaker else w.intended_velocity()
			count += 1
	_avoid(count)
	if survey and not _speaker:
		_greet_passing(_people, player, _motions[0])
	var tags := guide.is_visible_in_tree()
	if survey and tags:
		guide.show_classmates(_crowd.slice(1, count))
	elif survey and training and career.field.hud.radar.visible:
		career.field.hud.radar.classmates = _crowd.slice(1, count)
	var index := 0
	for w in _people:
		if not w.visible:
			continue
		index += 1
		var id := w.runner_id
		var distance := w.position.distance_to(player)
		var in_range := distance < (TALK_DISTANCE if id == _speaker else closest)
		if not training and in_range and w.visual and w.is_visible_in_tree() and _visible(w.position,player):
			candidate = id
			closest = 0.0 if id == _speaker else distance
		if w.visual:
			# Check each active rig every tick so camera turns restore the
			# nearby cadence immediately, independently of model surveys.
			var distant := distance > 30. or (distance > 8. and camera \
					and not camera.is_position_in_frustum(w.global_position + Vector3.UP))
			w.pose_interval = 1. / 15. if distant else (1. / 30. if distance > 16. else 0.)
			w.show_tag(tags and id != _speaker and id != nearby)
		if id == _speaker:
			w.face_player(player, delta)
		else:
			if w.can_notice(distance) and _motions[0].length_squared() > .49 and absf(w.position.y - player.y) < 1.35 and _visible(w.position, player):
				w.notice(career.player)
			w.walk(delta, _push[index].limit_length(.85))
	if nearby != candidate:
		_set_nearby(candidate)


# Run only at the detail refresh rate. At most MAX_MODELS already-loaded
# classmates can qualify. Do the line-of-sight query last, once per pair.
func _greet_passing(people: Array, player: Vector3, travel: Vector3) -> void:
	var candidates: Array[Walker] = []
	for w: Walker in people:
		if not w.can_greet_peer():
			continue
		if travel.length_squared() > .49 and w.position.distance_squared_to(player) < 16:
			continue
		for other in candidates:
			var gap := other.position - w.position
			if gap.length_squared() > 2.6 * 2.6 or absf(gap.y) > .6:
				continue
			# Both must still be approaching. Parallel friends and two
			# people separated by a wall keep walking undisturbed.
			if not other.can_greet_peer() or gap.dot(w.intended_velocity()) < .13 \
					or gap.dot(other.intended_velocity()) > -.13:
				continue
			if _visible(w.position, other.position):
				var reply := w.runner_id > other.runner_id
				w.greet_peer(other, reply)
				other.greet_peer(w, not reply)
				break
		if w.can_greet_peer():
			candidates.append(w)


func _set_nearby(id: int) -> void:
	nearby = id
	_speaker = 0
	_talk_left = 0.0
	guide.show_contact(walkers.get(id), "" if id == 0 else walkers[id].profile.name)


func _visible(a: Vector3, b: Vector3) -> bool:
	var line := PhysicsRayQueryParameters3D.create(a+Vector3.UP,b+Vector3.UP,1)
	return get_world_3d().direct_space_state.intersect_ray(line).is_empty()


# Retain a metre of travel per endpoint beyond the two-metre
# steering radius. Rebuild before either endpoint exceeds that margin.
# Fast player motion and teleports still use fresh positions every tick.
func _refresh_pairs(count: int) -> void:
	if _anchors.size() == count:
		var valid := true
		for i in range(1, count):
			if _crowd[i].distance_squared_to(_anchors[i]) > 1.:
				valid = false
				break
		if valid:
			return
	_anchors = _crowd.slice(0, count)
	_pairs.clear()
	for i in range(1, count):
		for j in range(1, i):
			if _anchors[i].distance_squared_to(_anchors[j]) <= 16.:
				_pairs.append(Vector2i(i, j))


func _avoid(count: int) -> void:
	_refresh_pairs(count)
	_push.fill(Vector3.ZERO)
	for index in range(1, count):
		_steer(index, 0)
	for pair in _pairs:
		_steer(pair.x, pair.y)


func _steer(index: int, other: int) -> void:
	# Exchanging the pair negates both gap and closing. Preserve neighbour
	# summation order and ignore the player's resulting push (slot 0).
	var gap := _crowd[other] - _crowd[index]
	if gap.length_squared() > 4.:
		return
	var closing := _motions[index] - _motions[other]
	if gap.dot(closing) <= 0.:
		return
	var right := closing.normalized().cross(Vector3.UP)
	var side := gap.dot(right)
	var strength := (1. - smoothstep(.34, .94, absf(side))) * (1. - smoothstep(.9, 2., gap.length()))
	var steer := right * strength * (-1. if side > .025 else 1.)
	_push[index] += steer
	_push[other] -= steer


func _exit_tree() -> void:
	get_tree().physics_frame.disconnect(models.begin_physics)
	models.close()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo or event.physical_keycode != KEY_F:
		return
	if career.state != Book.State.CAMPUS or guide.help_open or get_viewport().gui_get_focus_owner() is LineEdit:
		return
	get_viewport().set_input_as_handled()
	if not nearby:
		var activity := career.player.activity
		if activity.target or activity.mode != activity.Mode.GROUND:
			career.player.use_target()
		return
	if career.season.campus_snapshot:
		career.show_book()
		career.inspect_runner(nearby)
	else:
		_speaker = nearby
		_talk_left = 3.5
		var friend := walkers[nearby]
		var player := career.player
		if player.gait.speed < .08 and not player.ground.airborne:
			var toward: Vector3 = friend.global_position - player.global_position
			player.gait.turn.start(player.facing, atan2(toward.x, toward.z))
		player.gait.gesture.greet(player.facing, friend)
		if friend.visual and friend.visual.gait:
			friend.visual.gait.gesture.greet(friend.visual, player, true)
		guide.prompts.greeting = FreeRoam.greeting(clock.minutes, friend.tip)
