# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/career/types/CareerView.gd")
const ROUTE := "startcareer"
const REQUEST := "StartCareerRequest"

var profileId: int
var requestId: String


func _init(p_profileId: int, p_requestId: String) -> void:
	profileId = p_profileId
	requestId = p_requestId


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "CareerView", {"profileId": profileId, "requestId": requestId}, true, true)
	return Response.new(result) if result != null else null
