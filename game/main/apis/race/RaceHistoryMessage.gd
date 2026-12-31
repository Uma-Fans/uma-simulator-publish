# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/race/types/ReviewList.gd")
const ROUTE := "racehistory"
const REQUEST := "CareerRequest"

var careerId: String


func _init(p_careerId: String) -> void:
	careerId = p_careerId


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "ReviewList", {"careerId": careerId}, true, false)
	return Response.new(result) if result != null else null
