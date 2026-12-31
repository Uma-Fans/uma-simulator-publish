# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/catalog/types/CoursePath.gd")
const ROUTE := "getcourse"
const REQUEST := "CourseRequest"

var courseId: int
var catalogVersion: Variant


func _init(p_courseId: int, p_catalogVersion: Variant) -> void:
	courseId = p_courseId
	catalogVersion = p_catalogVersion


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "CoursePath", {"courseId": courseId, "catalogVersion": catalogVersion}, false, false)
	return Response.new(result) if result != null else null
