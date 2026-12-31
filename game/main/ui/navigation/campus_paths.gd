## Undirected routes in world XZ metres. One graph serves both walk and workout HUDs.
extends AStar2D

const Walks := preload("res://game/main/npc/campus_routes.gd")
const Links := preload("res://game/main/ui/navigation/walk_links.gd")
const WalkSurface := preload("res://game/main/ui/navigation/walk_surface.gd")

# Free walks end at the interaction sites. Eligibility remains with ActivityController.
const PLACES := {
	"Cycle shelter": Vector3(49.01, 0.06, -38.89),
	"Reading room": Vector3(-32.01, 0.10, -127.06),
	"Dining lodge": Vector3(-53.69, 0.10, -51.64),
	"West 1 dorm": Vector3(-56.89, 0.45, 55.45),
	"Swimming pool": Vector3(144, 1.73, -44),
	"Gym cycles": Vector3(162.42, 0.05, -54.09),
	"Practice field": Vector3(-148.42, 0.03, -57.2),
	"Gate wall": Vector3(24.5, 0.04, 0.72),
	"100 m start": preload("res://game/main/activities/practice.gd").START,
	"Courtyard bench": Vector3(6.36, 0.105, -68.3),
}

# Hand-walked training entrances and the last legs back from each venue.
const LAYOUT := preload("res://game/main/career/workouts/venue_data.gd").CURRENT
const HOME := Vector2(-2.1,-68.5)
# Pass the south end of the reading bench before turning into the arcade.
const EAST := [HOME, Vector2(4.4, -63.5), Vector2(6, -62.15), Vector2(9, -61.55),
		Vector2(13, -60.5), Vector2(33, -56.5), Vector2(45.5, -46)]
const PATHS := {
	"Sprint": [HOME, Vector2(-6,-83.5), Vector2(-18.5,-95), Vector2(-22.5,-96.5), Vector2(-43,-120.5),
			Vector2(-44,-151.5), Vector2(-71,-161.5), Vector2(-74.5,-191.5), Vector2(-78,-200),
			Vector2(-78,-239.5), Vector2(LAYOUT.sprint.entrance.x,LAYOUT.sprint.entrance.z)],
	"Study": [HOME, Vector2(0,-78), Vector2(-6.22,-84), Vector2(-6.22,-90), Vector2(0,-98),
			Vector2(0,-119), Vector2(LAYOUT.library.entrance.x,LAYOUT.library.entrance.z)],
	"Swimming": EAST + [Vector2(87.5,-35), Vector2(94,-31), Vector2(144,-29), Vector2(LAYOUT.pool.entrance.x,LAYOUT.pool.entrance.z)],
	"Cycling": EAST + [Vector2(LAYOUT.cycle.marks[0].x,LAYOUT.cycle.marks[0].z)],
	"Football": [HOME, Vector2(-5.5,-71), Vector2(-12.5,-76), Vector2(-39,-81.5), Vector2(-46,-86),
			Vector2(-59,-85.5), Vector2(-71,-79.5), Vector2(-98,-66), Vector2(-100,-61.5), Vector2(LAYOUT.football.entrance.x,LAYOUT.football.entrance.z)],
}

# Include the way back from the final mark. For example, a player who finished
# the 100 m needs to retrace the straight before leaving through the rail opening.
const RETURN_PATHS := [
	PATHS.Sprint + [Vector2(54,-245.25)],
	PATHS.Study + [Vector2(-31.7,-132)],
	PATHS.Swimming + [Vector2(144,-67)],
	PATHS.Cycling + [Vector2(57,-42)],
	PATHS.Football + [Vector2(-157,-36)],
]

var edges: Array[PackedVector2Array] = []
var _ids := {}
var _links: Links
var _destinations := {}


func _init() -> void:
	for place: Vector3 in PLACES.values():
		_destinations[Vector2(place.x, place.z)] = place.y
	for venue: Dictionary in [LAYOUT.sprint.entrance, LAYOUT.library.entrance, LAYOUT.pool.entrance,
			LAYOUT.cycle.marks[0], LAYOUT.football.entrance]:
		_destinations[Vector2(venue.x, venue.z)] = venue.y
	for path: Array in PATHS.values():
		_road(path)
	for walk: Array in Walks.ROUTES:
		_road(walk)

	# Crossings and arcade openings. The two walks around the fountain stay
	# separate until they reach the plaza north of the basin.
	_road([Walks.COURT[0], HOME, Walks.EAST_COURT[0], EAST[1]])
	_road([Walks.COURT[4], Walks.EAST_COURT[4]])
	_road([PATHS.Sprint[1], Walks.COURT[2]])
	_road([Walks.DINING[0], HOME, Walks.FRONT[0]])
	_road([Walks.EAST_COURT[0], Vector2(4.3, -67.2), Vector2(6.36, -67.2), PLACES["Courtyard bench"]])
	_road([Walks.DINING[-1], PLACES["Dining lodge"]])
	_road([Walks.LIBRARY[1], PATHS.Study[-1], Walks.LIBRARY[2],
			PLACES["Reading room"], Walks.LIBRARY[-1]])
	_road([Walks.LIBRARY[2], RETURN_PATHS[1][-1]])

	# South gate, dormitory lobby and the two turns inside West 1 (check_access).
	_road([Walks.FRONT[-2], Vector2(0, 7), Walks.FRONT[-1], Walks.DORMS[0]])
	_road([Vector2(0, 7), Vector2(24.5, 7), PLACES["Gate wall"]])
	_road([Walks.DORMS[-1], Vector2(-53.615, 51.726), Vector2(-57.5, 51.726),
			Vector2(-57.5, 55.454), PLACES["West 1 dorm"]])

	# Deck access ends before the water. The fitness hall has its own doors.
	_road([PATHS.Swimming[-1], Walks.POOL[1]])
	_road([Walks.POOL[-1], PLACES["Swimming pool"]])
	_road([Walks.POOL[0], Vector2(167.55, -27.6), Walks.GYM[1]])
	_road([Walks.GYM[-1], PLACES["Gym cycles"]])
	_road([PATHS.Swimming[-4], Walks.SHELTER[0], RETURN_PATHS[3][-1], Walks.SHELTER[1]])
	_road([Walks.SHELTER[-1], PLACES["Cycle shelter"]])

	# Enter the pitch and the south straight through the gaps in their rails.
	_road([RETURN_PATHS[4][-1], PATHS.Football[-1], Walks.PITCH[1]])
	_road([Walks.PITCH[0], PLACES["Practice field"]])
	_straight()
	_road([PLACES["100 m start"], Walks.STRAIGHT[0]])


func _straight() -> void:
	# A resumed sprint has its own run-up behind the next timing mark.
	# Both lateral variants join the same straight, just like the T shortcut.
	var lane: Dictionary = LAYOUT.sprint
	var entry: Vector2 = PATHS.Sprint[-1]
	var start := Vector2(lane.marks[0].x, lane.marks[0].z)
	var road := [entry, start]
	for i in range(1, lane.marks.size() - 1):
		var mark: Dictionary = lane.marks[i]
		var middle := Vector2(mark.x, mark.z) + entry - start
		road.append(middle)
		for side: int in [-1, 1]:
			var run_up := Vector2(mark.x, mark.z + side * lane.offsets[i]) + entry - start
			_destinations[run_up] = lane.entrance.y
			_road([middle, run_up])
	_road(road + [RETURN_PATHS[0][-1], Walks.STRAIGHT[-1]])


func _road(line: Array) -> void:
	var previous := -1
	for point: Variant in line:
		var pos: Vector2 = Vector2(point.x, point.z) if point is Vector3 else point
		if not _ids.has(pos):
			_ids[pos] = _ids.size()
			add_point(_ids[pos], pos)
		var id: int = _ids[pos]
		if previous != -1 and previous != id and not are_points_connected(previous, id):
			connect_points(previous, id)
			edges.append(PackedVector2Array([get_point_position(previous), pos]))
		previous = id


func between(a: Vector2, b: Vector2) -> PackedVector2Array:
	return get_point_path(_ids[a], _ids[b])


func _resolve(goal: Vector2) -> Vector2:
	# A split from saved decimal metres can round differently from the same
	# point computed by adding the run-up vector. Respect the venue's mm grid.
	if _ids.has(goal):
		return goal
	var nearest := get_point_position(get_closest_point(goal))
	return nearest if nearest.distance_to(goal) < .001 else Vector2.INF


func on_target_floor(goal: Vector2, y: float) -> bool:
	var end := _resolve(goal)
	return is_finite(y) and end.is_finite() and (not _destinations.has(end) or absf(y - _destinations[end]) < .2)


func prepare_links() -> void:
	if not _links and ResourceLoader.exists(Links.FILE):
		_links = load(Links.FILE)


## Project onto whole road segments, including long straights. Test the join
## against the real capsule and compare the A* cost through both ends.
func route(at: Vector3, goal: Vector2, floor_map: WalkSurface) -> PackedVector2Array:
	goal = _resolve(goal)
	if not goal.is_finite():
		return []
	var origin := Vector2(at.x, at.z)
	var level := floor_map.height(origin, at.y)
	if not is_finite(level):
		return []
	if Links.layer(level) > 0:
		return await _off_road(origin, level, goal, floor_map)
	# A clear last leg on an open field doesn't need a perpendicular turn
	# to join the centre line. Test its full length, including any railings.
	if origin.distance_to(goal) <= 24 and on_target_floor(goal, await floor_map.connection(origin, level, goal)):
		return PackedVector2Array([origin, goal])
	var choices: Array[Vector2] = []
	for i in edges.size():
		var edge := edges[i]
		var p := Geometry2D.get_closest_point_to_segment(origin, edge[0], edge[1])
		choices.append(Vector2(p.distance_to(origin), i))
	choices.sort()
	var best := PackedVector2Array()
	var cost := INF
	var tested := {}
	# On a walk, keep its verified line. Off it, accept a short lead-in in
	# the direction of travel instead of first walking perpendicular to it.
	var radius := choices[0].x + (.10 if choices[0].x < .2 else 5.0)
	for choice in choices:
		if choice.x > radius and not best.is_empty():
			break
		if tested.size() >= 10 or choice.x > 22.0:
			break
		var edge := edges[int(choice.y)]
		var p := Geometry2D.get_closest_point_to_segment(origin, edge[0], edge[1])
		if not tested.has(p):
			tested[p] = is_finite(await floor_map.connection(origin, level, p))
		if not tested[p]:
			continue
		var road := _toward(p, edge, goal)
		var length := choice.x + _length(road)
		if length < cost:
			cost = length
			best = road
	if not best.is_empty():
		best.insert(0, origin)
		return best
	return await _off_road(origin, level, goal, floor_map)


func _off_road(origin: Vector2, level: float, goal: Vector2, floor_map: WalkSurface) -> PackedVector2Array:
	if floor_map.cancelled:
		return []
	# A wall may hide the nearest walk. Follow the static ground survey back
	# to the network instead of drawing an unchecked line through the building.
	prepare_links()
	if not _links or _links.road_hash != hash(edges):
		return []
	var cells := await _links.attach(origin, level, floor_map)
	if cells.is_empty():
		return []
	var connection := await _links.simplify(cells, origin, level, floor_map)
	if connection.is_empty():
		return []
	var joined := edges[_links.directions[cells[-1]] - Links.ROAD]
	var anchor := Geometry2D.get_closest_point_to_segment(connection[-1], joined[0], joined[1])
	if not is_finite(await floor_map.connection(connection[-1], _links.height(cells[-1]), anchor)):
		return []
	connection.append_array(_toward(anchor, joined, goal))
	return connection


func _toward(p: Vector2, edge: PackedVector2Array, goal: Vector2) -> PackedVector2Array:
	var left := between(edge[0], goal)
	var right := between(edge[1], goal)
	var result := left if p.distance_to(edge[0]) + _length(left) < p.distance_to(edge[1]) + _length(right) else right
	result.insert(0, p)
	return result


static func _length(path: PackedVector2Array) -> float:
	var metres := 0.0
	for i in range(1, path.size()):
		metres += path[i].distance_to(path[i - 1])
	return metres
