## One immutable catalog version owns its indexes and validated course cache.
## A different save may select an archived catalog without changing New Career.
extends RefCounted

const ProfileList := preload("res://game/main/apis/catalog/types/ProfileList.gd")
const Catalog := preload("res://game/main/apis/catalog/models/ProfileList.gd")
const Profile := preload("res://game/main/apis/catalog/models/StartingProfile.gd")
const Course := preload("res://game/main/apis/catalog/models/CourseSummary.gd")
const PathData := preload("res://game/main/apis/catalog/models/CoursePath.gd")
const Line := preload("res://game/main/racing/course/course_line.gd")

var info: Catalog
var profiles: Dictionary[int, Profile] = {}
var courses: Dictionary[int, Course] = {}
var _paths: Dictionary[int, PathData] = {}


func _init(response: ProfileList) -> void:
	info = response.typed()
	for profile in info.profiles:
		profiles[profile.profileId] = profile
	for course in info.courses:
		courses[course.courseId] = course
	profiles.make_read_only()
	courses.make_read_only()


func valid() -> bool:
	return not profiles.is_empty() and profiles.size() == info.profiles.size() \
			and not courses.is_empty() and courses.size() == info.courses.size()


func installed(id: int) -> PathData:
	if id not in courses:
		return null
	if id in _paths:
		return _paths[id]
	var local := Line.packaged(id, info.version)
	return accept(id, local) if local else null


func accept(id: int, path: PathData) -> PathData:
	if id not in courses or id != path.courseId or not path.version.begins_with(info.version + "-") \
			or path.version != courses[id].pathVersion:
		return null
	if path.points.size() < 2 or path.points[0].metres != 0.0 or path.points[-1].metres != courses[id].length \
			or path.period < 0 or not is_finite(path.width) or path.width <= 0.0:
		return null
	var prior := -1.0
	for point in path.points:
		if not is_finite(point.metres) or point.metres <= prior or not is_finite(point.yaw) \
				or not is_finite(point.curvature) or not Vector3(point.x, point.y, point.z).is_finite():
			return null
		prior = point.metres
	_paths[id] = path
	return path
