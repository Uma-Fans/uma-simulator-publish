# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/career/types/TurnResult.gd")
const ROUTE := "rest"
const REQUEST := "CareerCommand"

var careerId: String
var expectedRevision: int
var requestId: String


func _init(p_careerId: String, p_expectedRevision: int, p_requestId: String) -> void:
	careerId = p_careerId
	expectedRevision = p_expectedRevision
	requestId = p_requestId


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "TurnResult", {"careerId": careerId, "expectedRevision": expectedRevision, "requestId": requestId}, true, true)
	return Response.new(result) if result != null else null
