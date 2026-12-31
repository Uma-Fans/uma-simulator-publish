## Resolve a saved workout only against its pinned layout. Verify physical positions
## and stable identifiers before touching campus objects or recording any progress.
extends RefCounted

const Session := preload("res://game/main/apis/training/models/TrainingSessionView.gd")
const Point := preload("res://game/main/apis/training/models/FieldPoint.gd")
const Venues := preload("res://game/main/career/workouts/venue_data.gd")
const CURRENT := Venues.CURRENT


static func world(mark: Dictionary) -> Vector3:
	return Vector3(mark.x,mark.y,mark.z)


static func _mm(value: float, layout: Dictionary) -> int:
	return floori(value * int(layout.unitsPerMetre) + .5)


static func volume_position(marker: Vector3, layout: Dictionary) -> Dictionary:
	var units := float(layout.unitsPerMetre)
	return {"x":_mm(marker.x,layout)/units, "z":_mm(marker.z,layout)/units}


static func same_shelf(mark: Dictionary, marker: Vector3, layout: Dictionary) -> bool:
	if not marker.is_finite() or absf(marker.y - mark.y) > layout.library.heightTolerance:
		return false
	var limit := (float(layout.library.markerToleranceMm)+1)/float(layout.unitsPerMetre)
	if absf(marker.x - mark.x) > limit or absf(marker.z - mark.z) > limit:
		return false
	var dx := _mm(marker.x,layout) - _mm(mark.x,layout)
	var dz := _mm(marker.z,layout) - _mm(mark.z,layout)
	var radius := int(layout.library.markerToleranceMm)
	return dx*dx + dz*dz < radius*radius


static func find_book(spots: Array, mark: Dictionary, layout: Dictionary) -> Dictionary:
	var found := {}
	for spot: Dictionary in spots:
		if spot.kind == "read" and spot.get("shelf",false) and same_shelf(mark,spot.marker,layout):
			if found or not is_instance_valid(spot.get("book")):
				return {}
			found = spot
	return found


static func scene_problem(player: CharacterBody3D, kind: String, layout: Dictionary) -> String:
	if not layout:
		return "career.training.unknown_targets"
	var gear = player.activity
	match kind:
		"Sprint":
			if not player.practice or not player.practice.matches_lane(layout.sprint):
				return layout.sprint.marks[0].id
		"Swimming":
			var basin: MeshInstance3D = gear.pool.basin
			if not is_instance_valid(basin) or basin.global_position.distance_to(world(layout.pool.basin)) > .01:
				return layout.pool.basin.id
			for mark: Dictionary in layout.pool.marks:
				if not gear.pool.inside(world(mark)):
					return mark.id
		"Cycling":
			for bike in gear.equipment_index.bikes:
				if not bike.stationary and is_instance_valid(bike.source):
					return ""
			return layout.cycle.marks[0].id
		"Football":
			var goals: Array = gear.equipment_index.west_goals
			if goals.size() != 1 or not is_instance_valid(goals[0]) or not goals[0].is_visible_in_tree() \
					or goals[0].global_position.distance_to(world(layout.football.goal)) > .01:
				return layout.football.goal.id
			if gear.equipment_index.balls.is_empty():
				return layout.football.ball.id
		"Study":
			var seen := []
			for mark: Dictionary in layout.library.shelves:
				var found := find_book(gear.furniture_index.spots,mark,layout)
				if not found or found.book in seen:
					return mark.id
				seen.append(found.book)
		_:
			return "career.training.unknown_activity"
	return ""


static func resolve(session: Dictionary, layouts: Dictionary = Venues.DATA.layouts) -> Dictionary:
	if not session.has("layoutVersion"):
		return {}
	return for_session(Session.new(session), layouts)


static func for_session(session: Session, layouts: Dictionary = Venues.DATA.layouts) -> Dictionary:
	var version := session.layoutVersion
	var layout: Dictionary = layouts.get(str(version),{})
	if not layout or int(layout.version) != version:
		return {}
	return layout if _matches(session,layout,1) or _matches(session,layout,-1) else {}


static func _at(p: Point, x: float, z: float) -> bool:
	return absf(p.x-x) < .00001 and absf(p.z-z) < .00001


static func _matches(session: Session, layout: Dictionary, side: int) -> bool:
	if session.targets.size() != 5:
		return false
	var zones: Array = layout.football.zones.duplicate()
	for i: int in session.targets.size():
		var t := session.targets[i]
		var action: String
		var radius: float
		match session.activity:
			"Sprint", "Swimming", "Cycling":
				var route: Dictionary
				match session.activity:
					"Sprint":
						route = layout.sprint
						action = "Hurdle" if route.marks[i+1].id in route.hurdles else "Run"
					"Swimming":
						route = layout.pool
						action = "Swim"
					"Cycling":
						route = layout.cycle
						action = "Ride"
				if t.startId != route.marks[i].id or t.finishId != route.marks[i+1].id:
					return false
				radius = route.halfWidth if action == "Hurdle" else route.motion.radius
				for j in [i,i+1]:
					var mark: Dictionary = route.marks[j]
					var dx: float = route.offsets[j]*side if action == "Swim" else 0
					var dz: float = route.offsets[j]*side if session.activity == "Sprint" else 0
					if not _at(t.start if j == i else t.finish,mark.x+dx,mark.z+dz):
						return false
			"Football":
				var spot: Dictionary = layout.football.spots[i]
				var goal: Dictionary = layout.football.goal
				if t.startId != spot.id or t.finishId != goal.id:
					return false
				if not _at(t.start,spot.x,goal.z+(spot.z-goal.z)*side):
					return false
				var zone := zones.find_custom(func(d: float) -> bool: return _at(t.finish,goal.x,goal.z+d))
				if zone < 0:
					return false
				zones.remove_at(zone)
				action = "Shoot"
				radius = layout.football.motion.radius
			"Study":
				var room: Dictionary = layout.library
				var first := (i%2)*3
				if t.startId != room.shelves[4-first].id or t.finishId != room.shelves[first+1].id:
					return false
				if t.books.size() != 3 or not _at(t.start,room.aisleX,room.shelves[4-first].z) \
						or not _at(t.finish,room.aisleX,room.shelves[first+1].z):
					return false
				for j in 3:
					var shelf: Dictionary = room.shelves[first+j]
					if t.books[j].shelfId != shelf.id or not _at(t.books[j].shelf,shelf.x,shelf.z):
						return false
				action = "Read"
				radius = room.motion.radius
			_:
				return false
		if t.action != action or absf(t.radius-radius) >= .00001:
			return false
	return true
