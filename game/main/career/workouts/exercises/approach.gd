## Workout-specific arrival rules. Walking is optional and never earns a grade.
extends RefCounted

const Journey := preload("res://game/main/ui/navigation/campus_journey.gd")
const LAYOUT := Journey.Paths.LAYOUT
const HOME := Journey.Paths.HOME
const EAST := Journey.Paths.EAST
const PATHS := Journey.Paths.PATHS
const RETURN_PATHS := Journey.Paths.RETURN_PATHS

const PLACES := {
	"Sprint": "100 m straight", "Study": "Reading room", "Swimming": "Indoor pool",
	"Cycling": "East cycle shelter", "Football": "West goal",
}

var direct := false
var journey := Journey.new()
var _arrived := false


func next(at: Vector3, activity: String, run_up := Vector3.INF) -> Vector3:
	var entrance: Vector2 = PATHS[activity][-1]
	if activity == "Sprint" and run_up.is_finite():
		entrance = Vector2(run_up.x, run_up.z)
	var gap := Vector2(at.x, at.z).distance_to(entrance)
	var here := gap < .95
	var nearby := gap <= 24.0
	match activity:
		"Study":
			# The upstairs corridors run directly above the library aisle.
			var downstairs := absf(at.y - LAYOUT.library.entrance.y) < 1.65
			var aisle := absf(at.x - LAYOUT.library.aisleX) < 2 and at.z <= entrance.y and at.z > -134
			here = downstairs and (here or aisle)
			nearby = nearby and downstairs
		"Sprint":
			# When arriving from the finish, keep guiding down the straight
			# until the runner is behind the actual start or resume line.
			var line_x: float = entrance.x + LAYOUT.sprint.marks[0].x - LAYOUT.sprint.entrance.x
			var behind := at.x >= entrance.x and at.x <= line_x + .035
			here = here or (behind and absf(at.z - LAYOUT.sprint.entrance.z) < LAYOUT.sprint.halfWidth)
		"Swimming":
			here = here or (absf(at.x - entrance.x) < 9 and at.z <= entrance.y + .5 and at.z >= LAYOUT.pool.bounds.minZ)
	_arrived = here or (_arrived and nearby)
	if direct or _arrived:
		journey.clear()
		return Vector3.INF
	return journey.follow(at, entrance)
