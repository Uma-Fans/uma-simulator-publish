## Exercise the imported campus and physical markers, including intentionally stale copies.
extends "res://tools/backend/career/field_driver.gd"

const Stride := preload("res://game/main/player/stride_speed.gd")
const Venue := preload("res://game/main/career/workouts/venue_binding.gd")
const LAYOUT := Venue.CURRENT


func _run() -> void:
	var game := _start_game()
	await _ticks(8)
	var sessions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://backend/target/field-drills.json"))
	_check(sessions.size() == 5, "Five real session fixtures")
	_check(is_equal_approx(LAYOUT.sprint.motion.speed, Stride.MAX_RUN_SPEED), "Sprint evidence matches campus pace")
	for kind: String in sessions:
		var session: Dictionary = sessions[kind]
		_check(Venue.resolve(session) == LAYOUT,kind + " targets bind to the packaged layout")
		var problem := Venue.scene_problem(player,kind,LAYOUT)
		_check(problem.is_empty(),kind + " scene binding " + problem)
		var moved := session.duplicate(true)
		moved.targets[3].finish.z += .3
		_check(Venue.resolve(moved).is_empty(),kind + " stale target rejected")
		for key in ["startId","finishId"]:
			var wrong := session.duplicate(true)
			wrong.targets[1][key] = "different"
			_check(Venue.resolve(wrong).is_empty(),kind + " wrong " + key)
		var missing := session.duplicate(true)
		missing.erase("layoutVersion")
		_check(Venue.resolve(missing).is_empty(),kind + " missing layout")
	var changed: Dictionary = LAYOUT.duplicate(true)
	changed.version = 2
	_check(Venue.resolve(sessions.Cycling,{"1":LAYOUT,"2":changed}) == LAYOUT,"pinned layout with identical geometry")
	_check(Venue.resolve(sessions.Cycling,{"1":changed}).is_empty(),"version mismatch")
	changed.cycle.marks[1].x += 2
	_check(Venue.resolve(sessions.Cycling,{"1":LAYOUT,"2":changed}) == LAYOUT,"old layout preserved")
	_check(Venue.resolve(sessions.Cycling,{"2":changed}).is_empty(),"missing original layout")
	var renamed: Dictionary = sessions.Study.duplicate(true)
	renamed.targets[0].books[0].title = "Edited label"
	_check(Venue.resolve(renamed) == LAYOUT,"book labels independent of shelf identity")
	renamed.targets[0].books[0].shelfId = renamed.targets[0].books[1].shelfId
	_check(Venue.resolve(renamed).is_empty(),"wrong shelf with correct coordinates")
	_shelves()
	_equipment()
	_gates(game,sessions.Cycling)
	print("Campus venues: %d/%d passed." % [checks-failed,checks])
	quit(1 if failed else 0)


func _floor(at: Vector3, label: String) -> void:
	var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.45,at-Vector3.UP*.52,player.collision_mask)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not hit.is_empty() and hit.normal.y > .65,label + " walkable floor at " + str(at))


func _shelves() -> void:
	var shelves: Array = LAYOUT.library.shelves
	var spots: Array = player.activity.furniture_index.spots
	var mark: Dictionary = shelves[0]
	var origin := Venue.world(mark)
	for d: float in [.085,.09,.095]:
		for delta in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
			_check(Venue.same_shelf(mark,origin+delta*d,LAYOUT) == (d < .09),"planar boundary " + str(d))
	_check(not Venue.same_shelf(mark,origin+Vector3.UP*.1,LAYOUT),"upstairs marker")
	_check(Venue.find_book([],mark,LAYOUT).is_empty(),"missing volume")
	var first := Venue.find_book(spots,mark,LAYOUT)
	if first.is_empty():
		_check(false,"no real book at " + mark.id)
		return
	_check(Venue.find_book([first,first.duplicate()],mark,LAYOUT).is_empty(),"ambiguous volume")
	var actual: Vector3 = first.marker
	first.marker += Vector3.RIGHT*.25
	_check(Venue.scene_problem(player,"Study",LAYOUT) == mark.id,"moved campus shelf detected")
	first.marker = actual
	for shelf: Dictionary in shelves:
		var volume := Venue.find_book(spots,shelf,LAYOUT)
		if volume:
			_floor(volume.approach,shelf.id)


func _equipment() -> void:
	for mark: Dictionary in LAYOUT.sprint.marks + LAYOUT.cycle.marks + LAYOUT.football.spots:
		_floor(Venue.world(mark),mark.id)
	for entrance: Dictionary in [LAYOUT.library.entrance,LAYOUT.sprint.entrance,LAYOUT.pool.entrance,
			LAYOUT.football.entrance,LAYOUT.pool.edge]:
		_floor(Venue.world(entrance),entrance.id)
	_check(player.activity.equipment_index.bikes.any(func(b) -> bool:
		return not b.stationary and b.source.global_position.distance_to(Venue.world(LAYOUT.cycle.marks[0])) < 8),
		"east shelter has an accessible road bike")
	_check(player.activity.equipment_index.balls.any(func(b) -> bool:
		return b.global_position.distance_to(Venue.world(LAYOUT.football.ball)) < .05),"west training ball")
	var goals: Array = player.activity.equipment_index.west_goals
	if goals.size() == 1:
		var pos: Vector3 = goals[0].global_position
		goals[0].global_position.z += .3
		_check(Venue.scene_problem(player,"Football",LAYOUT) == LAYOUT.football.goal.id,"displaced goal")
		goals[0].global_position = pos
		goals.append(goals[0])
		_check(Venue.scene_problem(player,"Football",LAYOUT) == LAYOUT.football.goal.id,"duplicate goal")
		goals.pop_back()
	var lane: Vector3 = player.practice.global_position
	player.practice.global_position.z -= .3
	_check(Venue.scene_problem(player,"Sprint",LAYOUT) == LAYOUT.sprint.marks[0].id,"displaced track")
	player.practice.global_position = lane
	var basin: MeshInstance3D = player.activity.pool.basin
	if basin:
		var at := basin.global_position
		basin.global_position.x += .4
		_check(Venue.scene_problem(player,"Swimming",LAYOUT) == LAYOUT.pool.basin.id,"displaced basin")
		basin.global_position = at


func _gates(game: Node, session: Dictionary) -> void:
	var workout := Workout.new()
	game.add_child(workout)
	workout.prepare(player,session,[])
	var route: Route = workout.exercise
	for i in session.targets.size():
		route.index = i
		route._show_course()
		var mark: Dictionary = LAYOUT.cycle.marks[i+1]
		var gates := route.markers.get_children().filter(func(node: Node) -> bool:
			return node.get_meta("venue_id","") == mark.id)
		_check(gates.size() == 1,mark.id + " has one physical hoop")
		if gates.size() == 1:
			var hoop: MeshInstance3D = gates[0]
			_check(route.markers.gate_matches(mark,LAYOUT.cycle.motion.radius),mark.id + " is at the registered gate")
			hoop.position.z += .20
			_check(not route.markers.gate_matches(mark,LAYOUT.cycle.motion.radius),"moved hoop rejected " + mark.id)
	workout.release()
