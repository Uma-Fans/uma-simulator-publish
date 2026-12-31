# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/career/types/CareerList.gd")
const ROUTE := "listcareers"
const REQUEST := ""


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "CareerList", {}, true, false)
	return Response.new(result) if result != null else null
