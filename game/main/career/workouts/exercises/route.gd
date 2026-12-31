## A continuous run, swim or ride. Crossings are sampled in physics time.
## Sending a split never pauses the player's next section.
extends "res://game/main/career/workouts/exercises/exercise.gd"

const Practice := preload("res://game/main/activities/practice.gd")
const STRAIGHT := Practice.START
var _armed := false
var _previous: Vector3
var _bike: Node3D
var _resting := false
var _station := Vector3.INF
var _boosting := false


func setup() -> void:
	match kind:
		"Sprint":
			entrance = Venue.world(layout.sprint.entrance)
			entrance_yaw = -PI*.5
		"Swimming":
			entrance = Venue.world(layout.pool.entrance)
			boost = 1.0
		"Cycling":
			entrance = Venue.world(layout.cycle.marks[0])
			entrance_yaw = PI
	_previous = player.global_position
	_show_start()


func stop() -> void:
	player.activity.pool.fast_stroke = false
	if kind == "Sprint" and (_armed or active):
		player.practice.trial = Practice.Trial.OFF
	active = false
	_armed = false


func _height(i: int) -> float:
	match kind:
		"Swimming": return layout.pool.marks[i].y
		"Cycling": return layout.cycle.marks[i].y
		_: return layout.sprint.marks[i].y


func _show_start() -> void:
	var position := point(target.start,_height(index))
	if kind == "Sprint":
		entrance = position + Venue.world(layout.sprint.entrance) - Venue.world(layout.sprint.marks[0])
		position.x -= .67
	destination = position
	_station = position
	markers.clear()
	if kind == "Sprint":
		markers.bar(position+Vector3.UP*.018, Vector3(1.15,.016,2.72),Markers.MINT)
		markers.post(position + Vector3.BACK*2,Markers.MINT)
		markers.post(position - Vector3.BACK*2,Markers.MINT)
		if index > 0:
			markers.gate(point(target.finish),target.radius,target.action == "Hurdle",true)
	elif kind == "Swimming":
		markers.ring(position + Vector3.UP*.09, target.radius, Markers.MINT)
	else:
		markers.ring(position + Vector3.UP*.038, target.radius, Markers.MINT)


func _show_course() -> void:
	markers.clear()
	for i in range(index,mini(targets.size(),index+2)):
		var leg := targets[i]
		var goal := point(leg.finish,_height(i+1))
		if i == index:
			destination = goal
		match kind:
			"Sprint": markers.gate(goal,leg.radius,leg.action == "Hurdle",i != index)
			"Swimming": markers.buoys(goal,leg.radius,i != index)
			"Cycling": markers.ride(goal,point(leg.start),leg.radius,i != index,layout.cycle.marks[i+1].id)


func tick(delta: float) -> void:
	var at := player.global_position
	if not active:
		match kind:
			"Sprint": _approach_line(at)
			"Swimming": _approach_water(at)
			"Cycling": _approach_bike(at)
		if active:
			trace.begin(at)
			_show_course()
			_describe(at)
	elif kind == "Cycling" and not markers.gate_matches(layout.cycle.marks[index+1],target.radius):
		stop()
		cue("career.workouts.moved")
		_show_start()
	elif not _on_course(at) or horizontal(at,_previous) > .50:
		stop()
		cue("career.workouts.off_course")
		_show_start()
	else:
		if kind == "Swimming":
			_stroke(delta)
		trace.track(delta,at)
		_describe(at)
		var crossed := at.x >= float(target.finish.x) if kind == "Sprint" else remaining <= float(target.radius)
		if crossed:
			_split(at)
	_previous = at


func _on_course(at: Vector3) -> bool:
	match kind:
		"Sprint":
			return player.activity.mode == Mode.GROUND and absf(at.z - STRAIGHT.z) <= Practice.HALF_WIDTH \
					and at.x >= float(target.start.x) - layout.sprint.backstep \
					and at.y >= layout.sprint.motion.minY and at.y <= layout.sprint.motion.maxY
		"Swimming":
			var basin: Dictionary = layout.pool.bounds
			return player.activity.mode == Mode.SWIM and player.activity.pool.swimming() \
					and at.x > basin.minX and at.x < basin.maxX and at.z > basin.minZ and at.z < basin.maxZ
		"Cycling":
			var road: Dictionary = layout.cycle.bounds
			return _riding() and player.activity.riding.bike == _bike \
					and at.x >= road.minX and at.x <= road.maxX and at.z >= road.minZ and at.z <= road.maxZ \
					and at.y >= layout.cycle.motion.minY and at.y <= layout.cycle.motion.maxY
	return false


func _approach_line(at: Vector3) -> void:
	destination = _station
	var line := player.practice
	var in_lane := absf(at.z - STRAIGHT.z) < Practice.HALF_WIDTH and absf(at.y - STRAIGHT.y) < .24
	detail = I18n.landmark("100 m straight") if index == 0 else I18n.t("career.workouts.resume_at", [20*index])
	metric = ""
	headline = I18n.t("career.workouts.behind") if index == 0 else I18n.t("career.workouts.mint")
	instruction = campus_hint(I18n.t("career.workouts.cruise"))
	if player.activity.mode != Mode.GROUND:
		return
	if index == 0:
		if line.trial == Practice.Trial.READY:
			_armed = true
		elif line.trial == Practice.Trial.RUNNING and in_lane and at.x < STRAIGHT.x+.35:
			_armed = true
		elif line.trial == Practice.Trial.OFF:
			_armed = false
		if line.near_start(at) and not _armed:
			instruction = I18n.t("career.workouts.marks")
		if _armed:
			headline = I18n.t("career.workouts.flags")
			instruction = I18n.t("career.workouts.sprint")
			if in_lane and at.x >= STRAIGHT.x and at.x < STRAIGHT.x+.35:
				active = true
				_armed = false
	else:
		if _armed and in_lane and at.x >= float(target.start.x) - 1.6:
			headline = I18n.t("career.workouts.again")
			instruction = I18n.t("career.workouts.sprint")
			active = at.x >= float(target.start.x) and at.x <= float(target.start.x)+.35
			if active:
				_armed = false
		else:
			_armed = false
			if _at_split():
				instruction = I18n.t("career.workouts.next_mark")


func _at_split() -> bool:
	var at := player.global_position
	return kind == "Sprint" and index > 0 and index < targets.size() and not active \
			and player.activity.mode == Mode.GROUND and player.is_on_floor() \
			and absf(at.z - STRAIGHT.z) < Practice.HALF_WIDTH and absf(at.y - STRAIGHT.y) < .24 \
			and at.x >= float(target.start.x)-1.5 and at.x <= float(target.start.x)+.035


func use_mark() -> bool:
	if not _at_split():
		return false
	_armed = true
	player.orbit.rotation.y = -PI*.5
	player.facing.rotation.y = PI*.5
	return true


func _approach_water(at: Vector3) -> void:
	var swimming := player.activity.mode == Mode.SWIM and player.activity.pool.swimming()
	detail = I18n.t("career.workouts.pool")
	metric = ""
	destination = _station if swimming else Venue.world(layout.pool.edge)
	headline = I18n.t("career.workouts.swim_ring") if swimming else I18n.t("career.workouts.indoor")
	instruction = I18n.t("career.workouts.swim_start") if swimming else campus_hint(I18n.t("career.workouts.pool_edge"))
	if swimming and horizontal(at,_station) <= float(target.radius):
		active = true


func _riding() -> bool:
	return player.activity.mode == Mode.BIKE and not player.activity.riding.bike.stationary \
			and player.activity.riding.mounted()


func _approach_bike(at: Vector3) -> void:
	detail = I18n.t("career.workouts.circuit")
	metric = ""
	if _riding():
		headline = I18n.t("career.workouts.ride_ring")
		instruction = I18n.t("career.workouts.camera")
		destination = _station
		if horizontal(at,_station) <= float(target.radius) and at.y < layout.cycle.motion.maxY:
			active = true
			_bike = player.activity.riding.bike
		return
	headline = I18n.t("career.workouts.bike")
	instruction = campus_hint(I18n.t("career.workouts.saddle"))
	if player.activity.mode == Mode.BIKE and player.activity.riding.bike.stationary:
		instruction = I18n.t("career.workouts.gym")
	var closest := INF
	for cycle in player.activity.equipment_index.bikes:
		if cycle.stationary or cycle.visible or not cycle.source.is_visible_in_tree():
			continue
		var bike_at := cycle.source.global_position
		var cost := bike_at.distance_to(at) + .74*bike_at.distance_to(entrance)
		if cost < closest:
			destination = bike_at + Vector3.UP*.86
			closest = cost
	if player.activity.target.get("kind") == "bike" and not player.activity.target.stationary:
		destination = player.activity.target.marker


func _stroke(delta: float) -> void:
	var holding := Input.is_key_pressed(KEY_SHIFT)
	if not holding:
		_resting = false
	_boosting = holding and not _resting and not Input.get_vector("walk_left","walk_right","walk_forward","walk_back").is_zero_approx()
	boost = clampf(boost + delta * (-.38 if _boosting else .15), 0, 1)
	if boost == 0.0:
		_resting = true
	player.activity.pool.fast_stroke = _boosting and not _resting


func _describe(at: Vector3) -> void:
	remaining = horizontal(at,destination)
	headline = I18n.t("career.workouts.prompt." + target.prompt)
	metric = "%.2f s   /   %.2f s" % [trace.seconds,float(target.parMs)/1000.0]
	match kind:
		"Sprint":
			detail = "%d / 100 m" % clampi(int(at.x - STRAIGHT.x),0,100)
			if target.action == "Hurdle":
				instruction = I18n.t("career.workouts.gold")
				if destination.x-at.x < 5.3:
					headline = I18n.t("career.workouts.jump")
			else:
				instruction = I18n.t("career.workouts.run_flags")
		"Swimming":
			detail = I18n.t("career.workouts.outward") if index < 3 else I18n.t("career.workouts.back")
			instruction = I18n.t("career.workouts.swim")
			if _resting:
				instruction = I18n.t("career.workouts.recover")
			elif index == 3 and at.z < -64.5:
				instruction = I18n.t("career.workouts.turn")
		"Cycling":
			detail = "%.1f km/h" % (player.activity.riding.speed*3.6)
			instruction = I18n.t("career.workouts.ride")


func _split(at: Vector3) -> void:
	var split := trace.seconds
	var clean := true
	var key := ""
	if kind == "Sprint":
		if target.action == "Hurdle":
			clean = at.y >= layout.sprint.clearance
			key = "career.workouts.cleared" if clean else "career.workouts.clipped"
		elif absf(at.z-destination.z) > float(target.radius):
			clean = false
			key = "career.workouts.miss"
	if kind == "Swimming" and index == 2:
		key = "career.workouts.turn_back"
	if key.is_empty():
		cue("career.workouts.time", 1.25, split)
	else:
		cue(key, 1.25)
	record(trace.finish(at), "", clean)
	if index < targets.size():
		trace.begin(at)
		_show_course()
		_describe(at)
	else:
		player.activity.pool.fast_stroke = false
