# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/race/types/RaceAttemptView.gd")
const ROUTE := "reviewrace"
const REQUEST := "RaceHistoryRequest"

var careerId: String
var attemptId: String


func _init(p_careerId: String, p_attemptId: String) -> void:
	careerId = p_careerId
	attemptId = p_attemptId


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "RaceAttemptView", {"careerId": careerId, "attemptId": attemptId}, true, false)
	return Response.new(result) if result != null else null
