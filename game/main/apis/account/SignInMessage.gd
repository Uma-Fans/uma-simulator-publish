# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const Response := preload("res://game/main/apis/account/types/SignInResponse.gd")
const ROUTE := "signin"
const REQUEST := "SignInRequest"

var name: String
var secret: String
var register: bool


func _init(p_name: String, p_secret: String, p_register: bool) -> void:
	name = p_name
	secret = p_secret
	register = p_register


func send(client: Node) -> Response:
	var result: Variant = await client.send_message(ROUTE, REQUEST, "SignInResponse", {"name": name, "secret": secret, "register": register}, false, false)
	return Response.new(result) if result != null else null
