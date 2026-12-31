# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/race/types/RaceAttemptView.gd")
const ROUTE := "retryrace"
const REQUEST := "RetryRequest"

var careerId: String
var expectedRevision: int
var requestId: String
var attemptId: String
var style: String


func _init(p_careerId: String, p_expectedRevision: int, p_requestId: String, p_attemptId: String, p_style: String) -> void:
	careerId = p_careerId
	expectedRevision = p_expectedRevision
	requestId = p_requestId
	attemptId = p_attemptId
	style = p_style


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "RaceAttemptView", {"careerId": careerId, "expectedRevision": expectedRevision, "requestId": requestId, "attemptId": attemptId, "style": style}, true, true)
	return Response.new(result) if result != null else null
