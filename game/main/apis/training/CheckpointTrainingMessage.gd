# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/training/types/TrainingSessionView.gd")
const ROUTE := "checkpointtraining"
const REQUEST := "CheckpointRequest"

var careerId: String
var expectedRevision: int
var requestId: String
var sessionId: String
var index: int
var sample: Dictionary


func _init(p_careerId: String, p_expectedRevision: int, p_requestId: String, p_sessionId: String, p_index: int, p_sample: Dictionary) -> void:
	careerId = p_careerId
	expectedRevision = p_expectedRevision
	requestId = p_requestId
	sessionId = p_sessionId
	index = p_index
	sample = p_sample


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "TrainingSessionView", {"careerId": careerId, "expectedRevision": expectedRevision, "requestId": requestId, "sessionId": sessionId, "index": index, "sample": sample}, true, true)
	return Response.new(result) if result != null else null
