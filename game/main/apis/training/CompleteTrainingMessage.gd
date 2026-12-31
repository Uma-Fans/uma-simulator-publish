# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/training/types/CompleteTrainingResponse.gd")
const ROUTE := "completetraining"
const REQUEST := "CompleteTrainingRequest"

var careerId: String
var expectedRevision: int
var requestId: String
var sessionId: String
var samples: Array


func _init(p_careerId: String, p_expectedRevision: int, p_requestId: String, p_sessionId: String, p_samples: Array) -> void:
	careerId = p_careerId
	expectedRevision = p_expectedRevision
	requestId = p_requestId
	sessionId = p_sessionId
	samples = p_samples


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "CompleteTrainingResponse", {"careerId": careerId, "expectedRevision": expectedRevision, "requestId": requestId, "sessionId": sessionId, "samples": samples}, true, true)
	return Response.new(result) if result != null else null
