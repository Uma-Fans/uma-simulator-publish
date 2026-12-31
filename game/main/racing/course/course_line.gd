extends RefCounted

const PathData := preload("res://game/main/apis/catalog/models/CoursePath.gd")
const Wire := preload("res://game/main/apis/wire.gd")
const LocalServer := preload("res://game/main/apis/local_server.gd")

var length: float
var width: float
var period: int
var outside: float
var stations := PackedFloat32Array()
var centres := PackedVector3Array()
var angles := PackedFloat32Array()
var _bend := PackedFloat32Array()
var turf := PackedByteArray()


static func packaged(course_id: int, catalog: String) -> PathData:
	var path := LocalServer.stage_directory().path_join("courses/%d.json" % course_id)
	if not FileAccess.file_exists(path):
		return null
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not Wire.accepts("CoursePath", data):
		return null
	var course := PathData.new(data)
	if course.courseId != course_id or not course.version.begins_with(catalog + "-"):
		return null
	return course


func _init(path: PathData, direction: String) -> void:
	outside = -1.0 if direction == "Right" else 1.0
	width = path.width
	period = path.period
	for point in path.points:
		stations.append(point.metres)
		centres.append(Vector3(point.x, point.y, point.z))
		angles.append(point.yaw)
		_bend.append(absf(point.curvature))
		turf.append(int(point.surface == "Turf"))
	length = stations[-1]


# Same sign as Camera3D's yaw for the basis returned by sample().
func camera_yaw(metres: float) -> float:
	var m := clampf(metres, 0.0, length)
	var i := clampi(stations.bsearch(m) - 1, 0, stations.size() - 2)
	return -lerp_angle(angles[i], angles[i+1], inverse_lerp(stations[i], stations[i+1], m))


func sample(metres: float, lane: float) -> Transform3D:
	var m := clampf(metres, 0.0, length)
	var index := clampi(stations.bsearch(m) - 1, 0, stations.size() - 2)
	var t := inverse_lerp(stations[index], stations[index+1], m)
	var yaw := lerp_angle(angles[index], angles[index+1], t)
	var base := centres[index].lerp(centres[index+1], t)
	var right := Vector3(cos(yaw), 0, sin(yaw))
	var forward := Vector3(sin(yaw), 0, -cos(yaw))
	var position := base + right * (lane - width * 0.5) * outside
	return Transform3D(Basis(right, Vector3.UP, -forward), position)


# Invert the horizontal map used by sample(). Fitted bends may have a
# different visible and logical length. Heading is positive toward the outside.
func stride(at: Vector2, heading: float) -> Vector2:
	return project_stride(stride_frame(at), heading)


# The short-horizon predictor holds the sampling point fixed. Look up its
# metric and Jacobian only once for all 10–20 substeps in a display frame.
func stride_frame(at: Vector2) -> Vector3:
	var i := clampi(stations.bsearch(at.x, false) - 1, 0, stations.size() - 2)
	var metric := 1.0 + _bend[i] * at.y
	var span := stations[i+1] - stations[i]
	var rate := angle_difference(angles[i], angles[i+1]) / span
	var yaw := angles[i] + rate * (at.x - stations[i])
	var along := (centres[i+1] - centres[i]) / span
	var forward := Vector3(sin(yaw), 0, -cos(yaw))
	var normal := Vector3(cos(yaw), 0, sin(yaw)) * outside
	along -= forward * ((at.y - width * .5) * outside * rate)
	return Vector3(metric, maxf(.001, along.dot(forward)), along.dot(normal))


static func project_stride(frame: Vector3, heading: float) -> Vector2:
	if is_zero_approx(heading):
		return Vector2(1.0 / frame.x, 0)
	var ds := cos(heading) / frame.y
	var dy := sin(heading) - ds * frame.z
	return Vector2(ds, dy) / Vector2(ds * frame.x, dy).length()


func mesh_end() -> float:
	return minf(length, period) if period > 0 else length
