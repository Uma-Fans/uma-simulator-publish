extends Node

signal snapshot(frame: RaceSnapshot)
signal intermediate(frame: RaceSnapshot)
signal interrupted(reason: RaceExit)

const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const Attempt := preload("res://game/main/apis/race/models/RaceAttemptView.gd")
const Codec := preload("res://game/main/apis/race/RaceStreamCodec.gd")
const Limits := preload("res://game/main/apis/race/RaceConstants.gd")
const RaceExit := preload("res://game/main/apis/race_exit.gd")
const ErrorCode := RaceExit.ErrorCode
const Transport := preload("res://game/main/apis/transport.gd")
const Wire := preload("res://game/main/apis/wire.gd")

var exit_reason := RaceExit.new(RaceExit.Kind.CANCELLED)
var _expected: Array[int] = []
var _expected_attempt := ""
var _accepted := -1
var _peer: WebSocketPeer
var _sequence := 0
var _tick := -1
var _attempt := ""
var _replay := false
var _deadline := 0
var _client: Transport
var _origin := ""
var _token := ""


func expect_field(attempt: Attempt) -> void:
	_expected_attempt = attempt.attemptId
	_expected.clear()
	for entry in attempt.field:
		_expected.append(entry.runnerId)


func connect_race(client: Transport, career: String, attempt: String, version: String,
		replay := false, manual := false) -> void:
	disconnect_race()
	exit_reason = RaceExit.new(RaceExit.Kind.CANCELLED)
	_accepted = -1
	if _expected_attempt != attempt:
		_expected.clear()
		_expected_attempt = attempt
	_client = client
	_origin = client.origin
	_token = client.token
	_peer = WebSocketPeer.new()
	_peer.handshake_headers = PackedStringArray(["Authorization: Bearer " + client.token])
	_peer.inbound_buffer_size = 524288
	_peer.outbound_buffer_size = 16384
	_attempt = attempt
	_replay = replay
	_tick = -1
	_sequence = 0
	var url := client.origin.replace("https://", "wss://").replace("http://", "ws://")
	url += Limits.path(career, attempt, version, replay, manual)
	_deadline = Time.get_ticks_msec() + 12000
	var tls := TLSOptions.client(client.trusted_ca) if client.trusted_ca and url.begins_with("wss://") else null
	var error := _peer.connect_to_url(url,tls)
	if error != OK:
		_fail(error_string(error))


func control(pace: float, steering: float, effort: float) -> int:
	if _replay or _tick < 0 or not _peer or _peer.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return -1
	var input := Codec.control(_sequence, pace, steering, effort)
	if not input:
		_fail("Invalid race control fields.", ErrorCode.Value.BAD_REQUEST)
		return -1
	if _peer.send_text(JSON.stringify(input.to_wire())) != OK:
		_fail("Connection interrupted while sending controls.")
		return -1
	_sequence += 1
	return _sequence - 1


func _process(_delta: float) -> void:
	if not _peer:
		return
	if not is_instance_valid(_client) or _origin != _client.origin or _token != _client.token:
		_fail("Session ended. Sign in to resume.")
		return
	_peer.poll()
	var newest: RaceSnapshot
	while _peer and _peer.get_available_packet_count() > 0:
		var data: Variant = JSON.parse_string(_peer.get_packet().get_string_from_utf8())
		if Wire.accepts("ApiError", data):
			var code := ErrorCode.parse(data.code)
			if code == ErrorCode.Value.UNAUTHORIZED:
				_client.report_error(code, data.message)
			_fail(data.message, code, RaceExit.Kind.FAILED)
			return
		var frame := Codec.snapshot(data, _attempt, _expected)
		if not frame:
			_fail("Incompatible race stream.", ErrorCode.Value.INCOMPATIBLE)
			return
		if frame.tick <= _tick:
			continue
		if frame.accepted < _accepted:
			_fail("Race acknowledgement went backwards.", ErrorCode.Value.INCOMPATIBLE)
			return
		if _expected.is_empty():
			for runner in frame.field:
				_expected.append(runner.runnerId)
		_tick = frame.tick
		_accepted = frame.accepted
		_sequence = maxi(_sequence, frame.accepted + 1)
		_deadline = Time.get_ticks_msec() + 8000
		# The grid is the baseline for launch skills and the first command.
		# Only the newest packet needs a HUD / state update, but each
		# validated anchor still matters to the playback curve.
		if frame.tick == 0:
			_publish(frame)
		else:
			if newest:
				intermediate.emit(newest)
			newest = frame
	if newest:
		_publish(newest)
	if exit_reason.kind == RaceExit.Kind.COMPLETED:
		disconnect_race()
	elif _peer and (_peer.get_ready_state() == WebSocketPeer.STATE_CLOSED or Time.get_ticks_msec() > _deadline):
		_fail("Race connection lost. Reconnect to continue from the last checkpoint.")


func _publish(frame: RaceSnapshot) -> void:
	if frame.finished:
		exit_reason = RaceExit.new(RaceExit.Kind.COMPLETED)
	snapshot.emit(frame)


func _fail(message: String, code := ErrorCode.Value.UNAVAILABLE, kind := RaceExit.Kind.TRANSPORT_FAILED) -> void:
	exit_reason = RaceExit.new(kind, message, code)
	disconnect_race()
	interrupted.emit(exit_reason)


func disconnect_race() -> void:
	if _peer:
		if is_instance_valid(_client) and _client.is_inside_tree():
			_client.close_stream(_peer)
		else:
			_peer.close()
	_peer = null
	_token = ""


func _exit_tree() -> void:
	disconnect_race()
