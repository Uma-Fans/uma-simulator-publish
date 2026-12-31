# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/catalog/types/ProfileList.gd")
const ROUTE := "listprofiles"
const REQUEST := ""


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "ProfileList", {}, false, false)
	return Response.new(result) if result != null else null
