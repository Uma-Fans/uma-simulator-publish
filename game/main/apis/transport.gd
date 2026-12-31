extends Node

signal rejected(code: ErrorCode.Value, detail: String)

const ErrorCode := preload("res://game/main/apis/system/models/ErrorCode.gd")
const Wire := preload("res://game/main/apis/wire.gd")
const PROTOCOL := Wire.Contracts.PROTOCOL
const Login := preload("res://game/main/apis/account/SignInMessage.gd")
const DAY_MS := 86400000

var origin := ""
var token := "":
	set(value):
		if token != value:
			_epoch += 1
		token = value
var last_error := ""
# A managed installation may pin its own CA. The normal client uses platform trust.
var trusted_ca: X509Certificate
var _epoch := 0
var _issue_day := -1
var _rollover_ms := 0
var _closing: Dictionary[WebSocketPeer, int] = {}


func _ready() -> void:
	set_process(false)


# The race scene can disappear before a TLS close handshake completes.
func close_stream(peer: WebSocketPeer) -> void:
	peer.close()
	if peer.get_ready_state() == WebSocketPeer.STATE_CLOSING:
		_closing[peer] = Time.get_ticks_msec() + 2400
		set_process(true)


func _process(_delta: float) -> void:
	for peer: WebSocketPeer in _closing.keys():
		peer.poll()
		if peer.get_ready_state() == WebSocketPeer.STATE_CLOSED or Time.get_ticks_msec() > _closing[peer]:
			_closing.erase(peer)
	if _closing.is_empty():
		set_process(false)


static func random_id() -> String:
	return Crypto.new().generate_random_bytes(16).hex_encode()


func use_session(login: Login.Response) -> void:
	token = login.token
	_issue_day = login.issueDay
	_rollover_ms = Time.get_ticks_msec() + login.dayRemainingMs


# Anchor to the authenticated server day. The user's wall clock and time zone are irrelevant.
func request_id() -> String:
	if token.is_empty() or _issue_day < 0:
		return ""
	var elapsed := Time.get_ticks_msec() - _rollover_ms
	var day := _issue_day + (1 + floori(float(elapsed)/DAY_MS) if elapsed >= 0 else 0)
	return str(day) + "." + random_id()


func select_server(url: String) -> void:
	_epoch += 1
	token = ""
	_issue_day = -1
	_rollover_ms = 0
	last_error = ""
	origin = url.trim_suffix("/")


func report_error(code: ErrorCode.Value, detail: String) -> Variant:
	last_error = detail
	rejected.emit(code, detail)
	return null


func compatible(local: bool) -> bool:
	var epoch := _epoch
	var reply := await _exchange(origin + "/health", PackedStringArray(), "", HTTPClient.METHOD_GET, true)
	if epoch != _epoch:
		return false
	if reply.is_empty() or reply[0] != HTTPRequest.RESULT_SUCCESS or reply[1] != 200:
		report_error(ErrorCode.Value.UNAVAILABLE,"Cannot check the game server version. Verify the server address.")
		return false
	var info: Variant = JSON.parse_string(reply[3].get_string_from_utf8())
	if not info is Dictionary or info.get("protocol") != PROTOCOL or info.get("local") != local:
		report_error(ErrorCode.Value.INCOMPATIBLE,"Update the game and server together. This game uses protocol %d." % PROTOCOL)
		return false
	return true


func send_message(route: String, request_type: String, response_type: String, body: Dictionary, authenticated: bool, retryable: bool) -> Variant:
	if not Wire.accepts_input(request_type, body):
		return report_error(ErrorCode.Value.BAD_REQUEST, "Invalid fields in " + route)
	if authenticated and token.is_empty():
		return report_error(ErrorCode.Value.UNAUTHORIZED, "Sign in to use this career.")
	var epoch := _epoch
	var payload := JSON.stringify(body)
	var headers := PackedStringArray(["Content-Type: application/json"])
	if authenticated:
		headers.append("Authorization: Bearer " + token)
	var url := origin + "/api/v%d/" % PROTOCOL + route
	var reply := await _exchange(url, headers, payload, HTTPClient.METHOD_POST, route != Login.ROUTE,
			authenticated and retryable)
	if epoch != _epoch:
		return null
	if reply.is_empty() or reply[0] != HTTPRequest.RESULT_SUCCESS:
		return report_error(ErrorCode.Value.UNAVAILABLE, "Connection interrupted. Reconnect to resume.")
	return _decode(reply, response_type)


# Protocol 3 has reads, receipted commands, exact-session logout and single-attempt login.
# Share one reconnect budget. Only receipted commands may repeat after an uncertain reply.
func _exchange(url: String, headers: PackedStringArray, payload: String, method: HTTPClient.Method,
		reconnect: bool, retry_reply := false) -> Array:
	var epoch := _epoch
	var reply := await _request(url, headers, payload, method)
	if epoch != _epoch or reply.is_empty():
		return reply
	# The bundled loopback service can hit the same pre-connection failure as hosted play.
	var local_or_hosted := origin.begins_with("http://127.0.0.1:") or origin.begins_with("https://")
	var connect_failed: bool = reconnect and local_or_hosted and \
			reply[0] == HTTPRequest.RESULT_CANT_CONNECT and reply[1] == 0
	if connect_failed or (retry_reply and _interrupted(reply)):
		await get_tree().create_timer(0.25).timeout
		if epoch == _epoch:
			return await _request(url, headers, payload, method)
	return reply


func _interrupted(reply: Array) -> bool:
	return (reply[0] in [HTTPRequest.RESULT_CONNECTION_ERROR,
			HTTPRequest.RESULT_NO_RESPONSE, HTTPRequest.RESULT_TIMEOUT, HTTPRequest.RESULT_CHUNKED_BODY_SIZE_MISMATCH]
			or reply[1] in [502,503,504])


func _request(url: String, headers: PackedStringArray, payload: String, method := HTTPClient.METHOD_POST) -> Array:
	var request := HTTPRequest.new()
	if trusted_ca and origin.begins_with("https://"):
		request.set_tls_options(TLSOptions.client(trusted_ca))
	request.timeout = 18.0
	request.max_redirects = 0
	request.body_size_limit = 4194304
	add_child(request)
	var error := request.request(url, headers, method, payload)
	if error != OK:
		request.queue_free()
		return []
	var reply: Array = await request.request_completed
	request.queue_free()
	return reply


func _decode(reply: Array, response_type: String) -> Variant:
	var decoded: Variant = JSON.parse_string(reply[3].get_string_from_utf8())
	if reply[1] != 200:
		if Wire.accepts("ApiError", decoded):
			return report_error(ErrorCode.parse(decoded.code), decoded.message)
		return report_error(ErrorCode.Value.UNAVAILABLE, "Unexpected server response (%d)." % reply[1])
	if not Wire.accepts(response_type, decoded):
		return report_error(ErrorCode.Value.INCOMPATIBLE, "Unexpected " + response_type + ". Check the client and server versions.")
	last_error = ""
	return decoded
