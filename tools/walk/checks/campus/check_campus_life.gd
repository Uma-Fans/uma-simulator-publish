## Free exploration must work with a full roster, a partial one or no GLBs.
extends "res://tools/walk/walk_driver.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")
const Life := preload("res://game/main/npc/campus_life.gd")
const FreeRoam := preload("res://game/main/npc/free_roam.gd")
const SolarCycle := preload("res://game/main/rendering/solar_cycle.gd")

var life: Life


func _run() -> void:
	var game := _start_game()
	life = game.get_node("CampusLife")
	if OS.get_cmdline_user_args().has("--observe"):
		await _observe_routes()
		quit(int(failed > 0))
		return
	var clock := life.clock
	_check(clock.minutes == 840. and life.guide.minute == 840, "14:00 on entry")
	await _ticks(80)
	_check(life.walkers.size() == 36 and life.get_child_count() == 36, "one local crowd")
	_check(life.walkers.values().all(func(w): return w.visible and w.is_on_floor()), "walkable spawn points")
	_check(life.walkers.values().all(func(w):
		return (w.collision_mask & w.collision_layer) != 0 and (player.collision_mask & w.collision_layer) == 0),
			"only classmates collide with one another")
	var lanes := {}
	for walker in life.walkers.values():
		if walker.activity == "Sprint":
			var z: float = walker.route[0].z
			_check(z > player.practice.START.z + player.practice.HALF_WIDTH and z < -237.5, "outside timed lane")
			lanes[z] = true
	_check(lanes.size() == 5, "five separate practice lanes")
	var models := life.walkers.values().filter(func(w): return w.visual != null)
	_check(models.size() >= 4 and models.size() <= 12, "nearby classmates have models, bounded detail")
	_check(models.all(func(w): return w.visual.gait != null), "animated rigs even without private assets")
	_check_cast()
	var first := life.walkers[1]
	_check(FreeRoam.greeting(360., first.tip) != FreeRoam.greeting(1320., first.tip), "greetings follow campus time")
	var before := first.position
	await _ticks(20)
	_check(first.position.distance_to(before) > .3, "walks before login")
	player.position = first.position + Vector3(1.3, 0, 1.4)
	await _ticks(3)
	_check(life.nearby == 1 and life.guide.prompts.nearby == first.profile.name, "proximity selects the nearest walker")
	_tap(KEY_F)
	before = first.position
	await _ticks(30)
	_check(life.guide.prompts.greeting.contains(first.tip) and first.position == before, "F stops for a local greeting")
	for language: String in ["en", "ja", "zh_CN"]:
		var prior := life.guide.prompts.greeting
		I18n.set_language(language)
		_check(life.guide.prompts.greeting != prior and life.guide.prompts.greeting.contains(first.tip)
				and life.guide.prompts.nearby == first._tag.text and first.position == before,
				"Localized live greeting and nameplate " + language)
	_check(player.gait.gesture.kind == player.gait.Gesture.Kind.GREET, "player greets during free roam")
	_check(first.visual.gait.gesture.kind == player.gait.Gesture.Kind.GREET, "classmate gestures in reply")
	var facing := (player.position - first.position).slide(Vector3.UP).normalized()
	_check(first.visual.basis.z.dot(facing) > .99, "turns to face the player")
	var outbound := life.walkers[3]
	var returning := life.walkers[4]
	var clearance := INF
	for tick in 200:
		await physics_frame
		clearance = minf(clearance, outbound.position.distance_to(returning.position))
	_check(outbound.position.z < returning.position.z and clearance > .51, "oncoming walkers pass with capsule clearance")
	_check(life.guide.prompts.greeting.is_empty() and first.position.distance_to(before) > .2, "resumes the route")
	_tap(KEY_H)
	await _ticks(2)
	_check(not first._tag.visible and not life.guide.visible, "H hides labels and clock")
	_tap(KEY_H)
	if player.roster.size() > 1:
		var initial: int = player.selected
		_tap(KEY_TAB)
		await _ticks(10)
		_check(player.selected != initial and life.walkers[1] == first, "Tab keeps existing walkers")
		_check_cast()
		_tap(KEY_TAB, true)
		await _ticks(10)
		_check_cast()
	_check(not life.career.season.snapshot and life.career.season.local.child_pid == -1
			and life.career.season.client.token.is_empty(), "no career or server required")
	await _check_time()
	_check_lighting(game.get_node("Bounce").cycle)
	await _check_encounters()
	await _check_peers()
	_check_loading()
	print("Academy life (%d local models): %d/%d passed" % [player.roster.size(), checks - failed, checks])
	quit(int(failed > 0))


func _check_loading() -> void:
	# Finish each job explicitly so swaps are deterministic at any CPU speed.
	if life.models.busy():
		life.models.finish(player.global_position)
	var walker := life.walkers[1]
	var slug: String = walker.profile.slug
	if not Life.WalkerModels.Roster.shared_rig(slug):
		return
	walker.detail(false)
	walker.position = player.global_position
	life.models.update(life.walkers, player.global_position)
	_check(life.models.pending == walker and not walker.visual, "decoding defers scene creation")
	walker.profile = FreeRoam.profile("", walker.runner_id)
	life.models.finish(player.global_position)
	_check(not walker.visual and not life.models.busy(), "discard a model after a classmate swap")
	walker.profile = FreeRoam.profile(slug, walker.runner_id)
	life.models.update(life.walkers, player.global_position)
	life.models.finish(player.global_position)
	_check(walker.visual and walker.visual.gait and walker.visual.get_child(0).name == slug,
			"install the requested model on the main thread")
	walker.detail(false)
	life.models.update(life.walkers, player.global_position)
	life._clear()
	life.models.finish(player.global_position)
	_check(not walker.visual and not life.models._rig and life.walkers.is_empty(), "cleared roster stays empty")


func _check_cast() -> void:
	var seen := {}
	if player.selected >= 0:
		seen[FreeRoam.identity(player.roster[player.selected])] = true
	for walker in life.walkers.values():
		var slug: String = walker.profile.slug
		if slug:
			var key := FreeRoam.identity(slug)
			_check(slug in player.roster and not seen.has(key), "unique local classmate " + slug)
			seen[key] = true
		else:
			_check(walker.profile.name == I18n.t("campus.student", [walker.runner_id]), "named practice rig")


func _check_time() -> void:
	var clock := life.clock
	clock.set_time(1439.5)
	await _ticks(60)
	_check(is_equal_approx(clock.minutes, .5) and life.guide.minute == 0, "midnight wraps in the HUD")
	var before := clock.minutes
	_key(KEY_T, true)
	await _ticks(60)
	_check(clock.fast and life.guide.fast_time and is_equal_approx(clock.minutes - before, 60.), "T advances one hour")
	_key(KEY_T, false)
	_tap(KEY_R)
	await _ticks(60)
	_check(not clock.fast and is_equal_approx(clock.minutes - before, 61.), "release and reset keep normal speed")
	for key in [KEY_B, KEY_O, KEY_P]:
		if key == KEY_P and player.roster.is_empty():
			continue
		before = clock.minutes
		var walker := life.walkers[1]
		var position := walker.position
		_tap(key)
		await _ticks(8)
		_check(clock.minutes == before and walker.position == position, "menu pauses the campus " + OS.get_keycode_string(key))
		_tap(KEY_ESCAPE)
		await _ticks(6)
		_check(clock.minutes > before, "time resumes after " + OS.get_keycode_string(key))
	clock.set_time(21.5 * 60.)
	var hands: Array = clock._clocks._hands[1]
	_check(hands.size() == 12, "twelve classroom clocks")
	for hand: MeshInstance3D in hands:
		var original := Vector3.UP.rotated(Vector3.RIGHT, TAU * 8. / 60.)
		_check((hand.basis * original).is_equal_approx(Vector3.DOWN), "minute hand points to six at 21:30")
	var hour: MeshInstance3D = clock._clocks._hands[0][0]
	var ten_oh_eight := Vector3.UP.rotated(Vector3.RIGHT, TAU * (10. + 8. / 60.) / 12.)
	_check((hour.basis * ten_oh_eight).is_equal_approx(Vector3.UP.rotated(Vector3.RIGHT, TAU * 9.5 / 12.)),
			"hour hand travels between numerals")


func _check_lighting(cycle: SolarCycle) -> void:
	cycle.update(840.)
	var afternoon := cycle.sun.light_energy
	_check(cycle.sun.basis.z.is_equal_approx(cycle._baked_direction), "14:00 matches the baked direction")
	_check(cycle.lamps.strength == 0. and not cycle.lamps.lamps.is_empty(), "garden lights off in daylight")
	cycle.update(18. * 60.)
	_check(cycle.lamps.strength > 0. and cycle.lamps.strength < 1., "lights fade in at dusk")
	_check(cycle.sun.basis.z.x < 0., "sunset in the west")
	cycle.update(0.)
	_check(cycle.sun.light_energy > 0. and cycle.sun.light_energy < afternoon, "moonlight at midnight")
	_check(cycle.lamps.lamps.all(func(lamp): return lamp.visible and lamp.light_energy > 0.), "night path lighting")
	_check(not cycle.lamps.floodlights.is_empty() and cycle.lamps.floodlights[0].visible, "stadium lighting")
	cycle.update(7. * 60.)
	_check(cycle.sun.basis.z.x > 0. and cycle.lamps.strength == 0., "sun rises in the east and lights switch off")


# Use the actual line of sight, velocity, pose throttling and door panel.
# Isolate the route from the roster clock after testing the live schedule.
func _check_encounters() -> void:
	var walker: Life.Walker = life.walkers[1]
	player.set_physics_process(false)
	var point := Vector3(-10, .09, -56)
	walker.position = point
	walker.route = [point, point + Vector3.BACK * 8]
	walker._step = 1
	walker.target = 1
	walker._rest = 4.6
	player.position = point + Vector3(1.7, 0, 5.81)
	player.velocity = Vector3.ZERO
	await _ticks(10)
	walker.visual.rotation.y = 0
	var gait := walker.visual.gait
	gait.reset()
	var wait := gait.pose.clock
	var noticed := 0
	var ear := 0.0
	var eyes := 0.0
	var nod := 0.0
	for tick in 100:
		player.position = point + Vector3(1.7, 0, maxf(-2.3, 5.81 - tick / 3.0))
		player.velocity = Vector3.FORWARD * (20 if tick < 25 else 0)
		await physics_frame
		if gait.gesture.kind == gait.Gesture.Kind.NOTICE:
			noticed += 1
			ear = maxf(ear, gait.pose.turns.Ear_01_L.angle_to(Quaternion.IDENTITY))
			eyes = maxf(eyes, gait.face.eyes.x)
			nod = maxf(nod, gait.pose.turns.Head.angle_to(Quaternion.IDENTITY))
	_check(noticed >= 68 and noticed <= 80 and walker._noticed, "one non-blocking passing response")
	_check(ear > .16 and nod > .22 and (eyes > .58 or not gait.face.active), "attention turns head, ear and gaze")
	_check(walker._rest > 0 and gait.pose.clock > wait + 1.5 and not walker.can_notice(3.2), "resting clock and approach hysteresis")
	_check(not walker.can_notice(6) and walker.can_notice(3.2), "leaving range re-arms a glance")
	var doors := walker._doors
	var visitor := Life.Walker.new()
	life.get_parent().add_child(visitor)
	var start := Vector3(7.97, .119, -120.86)
	visitor.place(101, walker.activity, walker.profile, [start, start + Vector3.FORWARD * 3.4], doors, 0.0, walker.tip_key)
	visitor.detail(true)
	var found := doors.nearby(start, Vector3.FORWARD)
	if found.has("node") and found.node.want_open:
		doors.toggle(found.node)
		await _ticks(35)
	_check(found.has("node") and not found.node.want_open, "NPC test starts with a closed classroom door")
	var reach := false
	var pivot := false
	var halt := false
	for tick in 225:
		visitor.walk(1.0 / 60)
		var motion := visitor.visual.gait
		if motion.gesture.kind == gait.Gesture.Kind.DOOR:
			reach = reach or (is_instance_valid(motion.gesture._target) and motion.gesture.progress > .3)
		pivot = pivot or motion.turn.running
		halt = halt or visitor._rest > 0
		await physics_frame
	_check(reach and found.has("node") and found.node.want_open, "NPC reach follows its own moving latch")
	_check(halt and pivot and visitor.stalls == 0, "NPC plants at the route end beyond the doorway")
	visitor.free()
	player.set_physics_process(true)


func _check_peers() -> void:
	var a := Life.Walker.new()
	var b := Life.Walker.new()
	var path := Vector3(-10, .095, -56)
	for actor in [a, b]:
		life.get_parent().add_child(actor)
		var sign_x := -1.0 if actor == a else 1.0
		var start := path + Vector3(sign_x * .55, 0, sign_x * 1.65)
		var end := start + Vector3.FORWARD * sign_x * 9
		var id := 1 if actor == a else 2
		actor.place(200 + id, "Walk", life.walkers[id].profile, [start, end], life.doors, 0.0)
		actor.pose_interval = 1.0 / 15
		actor.detail(true)
		_check(actor.pose_interval == 0.0, "new visual does not inherit a distant pose interval")
		actor.pose_interval = 1.0 / 15
	var distant := path + Vector3.RIGHT * 34
	life._greet_passing([a,b], distant, Vector3.ZERO)
	_check(a.can_greet_peer() and b.can_greet_peer(), "do not exchange nods beyond 2.6 m")
	a.position.z += .72
	b.position.z -= .72
	life._greet_passing([a,b], path, Vector3.BACK * 2)
	_check(a.can_greet_peer() and b.can_greet_peer(), "player approaching takes priority")
	var poses := 0
	var mutual := false
	var glance := 0.0
	var smile := 0.0
	var pitch := 0.0
	for tick in 105:
		if tick % 8 == 0:
			life._greet_passing([b,a], distant, Vector3.ZERO)
		var first := a.visual.gait
		var reply := b.visual.gait
		var before := first.pose.clock
		a.walk(1.0 / 60)
		b.walk(1.0 / 60)
		if first.pose.clock > before:
			poses += 1
		if first.gesture.kind == first.Gesture.Kind.PEER and reply.gesture.kind == first.Gesture.Kind.PEER:
			mutual = mutual or (first.gesture.progress > reply.gesture.progress and first.gesture.progress > .28)
			glance = maxf(glance, minf(absf(first.face.eyes.x), absf(reply.face.eyes.x)))
			pitch = maxf(pitch, first.pose.turns.Head.get_euler().x)
			smile = maxf(smile, reply.face.smile)
		await physics_frame
	_check(mutual and pitch > .05, "two staggered passing nods")
	_check((glance > .43 and smile > .36) or not a.visual.gait.face.active, "reciprocal gaze and smile")
	_check(a.position.z > b.position.z and poses <= 27 and poses >= 20, "no route pause or extra LOD samples")
	_check(not a.can_greet_peer() and a.visual.gait.gesture.kind == a.visual.gait.Gesture.Kind.NONE, "release and social cooldown")
	a.free()
	b.free()

# An optional longer run leaves all routes, positions and timing untouched.
# Count one arrival per pair, including encounters that start just before cut.
func _observe_routes() -> void:
	var seen: Dictionary[int, int] = {}
	var last: Dictionary[int, int] = {}
	var pairs := 0
	var maximum := 0
	var intervals := {}
	for tick in 90 * 60:
		await physics_frame
		var loaded := 0
		for w: Life.Walker in life.walkers.values():
			if not w.visual:
				continue
			loaded += 1
			var gait := w.visual.gait
			var gesture := gait.gesture
			if gesture.kind != gait.Gesture.Kind.PEER:
				seen.erase(w.runner_id)
				continue
			if seen.has(w.runner_id):
				continue
			var other := gesture._target as Life.Walker
			var id := w.runner_id
			seen[id] = tick
			_check(tick - last.get(id, -600) >= 450, "peer cooldown respected")
			last[id] = tick
			_check(other and other.visual and other.visual.gait.gesture._target == w,
					"both classmates notice each other")
			if not other or id > other.runner_id:
				continue
			pairs += 1
			# We observe after both have taken a movement step.
			_check(w.position.distance_to(other.position) <= 2.6 + (w.pace + other.pace) / 60.0,
					"peer appeared within passing distance")
			_check(w.pace < 2.3 and other.pace < 2.3, "only strolling classmates")
			intervals[roundi(w.pose_interval * 60)] = true
			intervals[roundi(other.pose_interval * 60)] = true
		maximum = maxi(maximum, loaded)
	_check(maximum <= Life.WalkerModels.MAX_MODELS, "encounters stay within the existing model budget")
	_check(pairs > 0 and intervals.has(0) and intervals.has(2) and intervals.has(4),
			"observed natural exchanges at all three detail rates")
	print("Stationary observer, pairs %d, peak models %d, %d/%d passed" % [
			pairs, maximum, checks - failed, checks])
