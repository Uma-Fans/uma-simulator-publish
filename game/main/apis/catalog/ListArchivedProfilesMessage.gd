# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/catalog/types/ProfileList.gd")
const ROUTE := "listarchivedprofiles"
const REQUEST := "CatalogRequest"

var catalogVersion: String


func _init(p_catalogVersion: String) -> void:
	catalogVersion = p_catalogVersion


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "ProfileList", {"catalogVersion": catalogVersion}, false, false)
	return Response.new(result) if result != null else null
