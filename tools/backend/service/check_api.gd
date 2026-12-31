extends SceneTree

const Client := preload("res://game/main/apis/transport.gd")
const Login := preload("res://game/main/apis/account/types/SignInResponse.gd")
const Logout := preload("res://game/main/apis/account/SignOutMessage.gd")
const Profiles := preload("res://game/main/apis/catalog/ListProfilesMessage.gd")
const Wire := preload("res://game/main/apis/wire.gd")
const Stream := preload("res://game/main/apis/race_stream.gd")
const Codec := Stream.Codec
const Limits := Stream.Limits
const RaceExit := Stream.RaceExit
const ErrorCode := RaceExit.ErrorCode
const Phase := preload("res://game/main/apis/race/models/RacePhase.gd")
const Finish := preload("res://game/main/apis/race/models/Finish.gd")
const CareerView := preload("res://game/main/apis/career/models/CareerView.gd")
const Season := preload("res://game/main/career/state/season.gd")


class SaveProbe extends Client:
	var careers: Variant

	func send_message(_route: String, _request_type: String, _response_type: String, _body: Dictionary,
			_authenticated: bool, _retryable: bool) -> Variant:
		return careers


func _save_states(response: Profiles.Response) -> bool:
	var season := Season.new()
	var client := SaveProbe.new()
	season.client.free()
	season.client = client
	season.available = Season.CatalogIndex.new(response)
	var ok := season.save_state == Season.SaveListState.UNLOADED
	var failed := not await season.list_saves()
	ok = ok and failed and season.save_state == Season.SaveListState.FAILED
	client.careers = {"careers":[]}
	var empty := await season.list_saves()
	ok = ok and empty and season.save_state == Season.SaveListState.EMPTY
	client.careers = {"careers":[{"careerId":"slot","profileId":100101,"turn":1,"status":"Exploring","revision":0}]}
	var ready := await season.list_saves()
	ok = ok and ready and season.save_state == Season.SaveListState.READY and season.slots.size() == 1
	client.careers = null
	failed = not await season.list_saves()
	ok = ok and failed and season.save_state == Season.SaveListState.FAILED
	season.clear_destination()
	ok = ok and season.save_state == Season.SaveListState.UNLOADED and season.slots.is_empty()
	client.free()
	season.local.free()
	season.free()
	return ok


func _dated_commands() -> bool:
	var client := Client.new()
	var data := {"token":"fixture","name":"local","expires":1797601234567,"local":true,
			"protocol":3,"catalogVersion":"test","issueDay":24000,"dayRemainingMs":50000}
	if not Wire.accepts("SignInResponse",data) or Client.PROTOCOL != 3 or Logout.ROUTE != "signout":
		client.free()
		return false
	client.use_session(Login.new(data))
	var key := client.request_id()
	var matcher := RegEx.new()
	matcher.compile("^24000[.][0-9a-f]{32}$")
	var today := matcher.search(key) != null and key != client.request_id()
	client._rollover_ms = Time.get_ticks_msec()
	var tomorrow := client.request_id().begins_with("24001.")
	client.select_server("")
	var cleared := client.request_id().is_empty() and client.token.is_empty()
	client.free()
	return today and tomorrow and cleared


func _numbers() -> bool:
	for kind: String in ["int", "int53"]:
		var low := -2147483648 if kind == "int" else -9007199254740991
		var high := 2147483647 if kind == "int" else 9007199254740991
		if not Wire.accepts(kind, low) or not Wire.accepts(kind, float(high)):
			return false
		for invalid: Variant in [low - 1, high + 1, 1.25, "2", NAN, INF]:
			if Wire.accepts(kind, invalid):
				return false
	return true


func _request_shapes() -> bool:
	var trace := []
	var scores := {}
	for i in range(100):
		trace.append({"x": 0, "y": 0, "z": 0, "elapsedMs": i})
		scores[str(i)] = i
	# Exercise.record builds samples by property assignment. Godot stores these
	# as StringName and serializes them as ordinary JSON object keys.
	var sample := {"trace": trace}
	sample.objectId = "goal"
	var decoded: Variant = JSON.parse_string(JSON.stringify(sample))
	if not Wire.accepts_input("DrillSample", decoded) or not Wire.accepts_input("#int", {&"score": 1}):
		return false
	if Wire.accepts_input("#int", {1: 2}) or Wire.accepts_input("DrillSample", {&"unknown": 1}):
		return false
	if not Wire.accepts_input("DrillSample", sample) or not Wire.accepts_input("#int", scores):
		return false
	trace.append(trace.front())
	scores["extra"] = 101
	if Wire.accepts_input("DrillSample", sample) or Wire.accepts_input("#int", scores):
		return false
	if not Wire.accepts("DrillSample", sample) or not Wire.accepts("#int", scores):
		return false
	if not Wire.accepts_input("TrainingMode", "manual") or Wire.accepts("TrainingMode", "manual"):
		return false
	if Wire.accepts_input("CareerRequest", {"careerId": "owned", "userId": "other"}):
		return false
	if Wire.accepts_input("CareerRequest", {"careerId": "owned", 5: true}):
		return false
	var controls := {"sequence": 1, "pace": 0.0, "effort": 0.0, "steering": 0.0}
	if not Wire.accepts_input("RaceInput", controls):
		return false
	controls.steering = NAN
	return not Wire.accepts_input("RaceInput", controls)


func _controls_and_errors() -> bool:
	if Limits.TICK_RATE != 15 or Limits.MAX_TICKS != 6000:
		return false
	if Limits.path("A/B", "a", "v", false, true) != "/api/v3/live/A%2FB/a/v?input=manual":
		return false
	if Limits.path("c", "a", "v", true, true) != "/api/v3/replay/c/a/v":
		return false
	var input := Codec.control(0, -1, 1, 0)
	if not input or not Wire.accepts_input("RaceInput", input.to_wire()):
		return false
	if Codec.control(-1, 0, 0, 0) or Codec.control(2147483647, 0, 0, 0):
		return false
	if Codec.control(1, 1.01, 0, 0) or Codec.control(1, 0, -1.01, 0) or Codec.control(1, 0, 0, -0.1):
		return false
	if ErrorCode.Value.size() != 13 or ErrorCode.LABELS.size() != 13:
		return false
	var client := Client.new()
	var details: Array[String] = []
	var codes: Array[ErrorCode.Value] = []
	client.rejected.connect(func(code: ErrorCode.Value, detail: String) -> void:
		codes.append(code)
		details.append(detail))
	for label: String in ErrorCode.LABELS:
		var message := "Rejected " + label
		var body := JSON.stringify({"code": label, "message": message}).to_utf8_buffer()
		var decoded: Variant = client._decode([OK, 409, [], body], "CareerView")
		var reason := RaceExit.new(RaceExit.Kind.FAILED, message, ErrorCode.parse(label))
		if decoded != null or reason.code_label() != label or codes != [reason.code] \
				or details != [message] or client.last_error != message:
			client.free()
			return false
		codes.clear()
		details.clear()
	client.free()
	var stream := Stream.new()
	var exits: Array[RaceExit] = []
	stream.interrupted.connect(func(reason: RaceExit) -> void: exits.append(reason))
	stream._fail("expired", ErrorCode.Value.UNAUTHORIZED, RaceExit.Kind.FAILED)
	var exit_reason := stream.exit_reason
	stream.free()
	return exits == [exit_reason] and exit_reason.kind == RaceExit.Kind.FAILED \
			and exit_reason.code == ErrorCode.Value.UNAUTHORIZED and exit_reason.message == "expired" \
			and not Wire.accepts("ApiError", {"code": "internal", "message": "test"})


func _fixture(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://backend/target/fixture/%s.json" % name))


func _snapshots() -> bool:
	var expected: Array[int] = []
	var initial := _fixture("field")
	if not Wire.accepts("RaceSnapshot", initial):
		return false
	for entry: Dictionary in initial.field:
		expected.append(int(entry.runnerId))
	for name: String in ["field", "mid", "end"]:
		var raw := _fixture(name)
		var frame := Codec.snapshot(raw, initial.attemptId, expected)
		if not frame or frame.finished != (name == "end"):
			return false
		var runner := frame.field[0]
		if typeof(runner.rank) != TYPE_INT or runner.rank != 1 or typeof(runner.runnerId) != TYPE_INT:
			return false
		if not runner.active.is_typed() or not frame.field.is_read_only() or Phase.label(runner.phase) != raw.field[0].phase:
			return false
		for item in frame.field:
			for id in item.active:
				if typeof(id) != TYPE_INT:
					return false
		if not Wire.accepts("RaceSnapshot", frame.to_wire()):
			return false
		var stream := Stream.new()
		var received: Array[Codec.RaceSnapshot] = []
		stream.snapshot.connect(func(value: Codec.RaceSnapshot) -> void: received.append(value))
		stream._publish(frame)
		var completed := stream.exit_reason.kind == RaceExit.Kind.COMPLETED
		stream.free()
		if received != [frame] or completed != frame.finished:
			return false
	if Codec.snapshot(initial, "different", expected):
		return false
	expected.pop_back()
	if Codec.snapshot(initial, initial.attemptId, expected):
		return false
	expected.clear()
	for field: String in ["runnerId", "rank"]:
		var duplicate := initial.duplicate(true)
		duplicate.field[1][field] = duplicate.field[0][field]
		if Codec.snapshot(duplicate, initial.attemptId, expected):
			return false
	for change: Dictionary in [{"field": []}, {"tick": Limits.MAX_TICKS + 1}, {"accepted": -2}, {"events": []}]:
		if Codec.snapshot(initial.merged(change, true), initial.attemptId, expected):
			return false
	initial.field[0].erase("finishTime")
	if not Codec.snapshot(initial, initial.attemptId, expected):
		return false
	initial.field[0].phase = "early"
	return Codec.snapshot(initial, initial.attemptId, expected) == null


func _careers() -> bool:
	for label: String in ["Exploring", "Racing", "AwaitingRetry", "Training"]:
		var raw := _fixture("career-" + label)
		if not Wire.accepts("CareerView", raw):
			push_error("Valid career rejected in " + label)
			return false
		var view := CareerView.new(raw)
		if not Wire.accepts("CareerView", view.to_wire()):
			return false
		if view.race:
			if typeof(view.race.field[0].runnerId) != TYPE_INT or view.race.weather != int(raw.race.weather):
				return false
			for change: Dictionary in [{"weather": 5}, {"season": 5}, {"controlled": -999}, {"field": []}]:
				if Wire.accepts("RaceAttemptView", raw.race.merged(change, true)):
					return false
			if view.race.result:
				var other := raw.duplicate(true)
				other.race.result.order[0].runnerId = other.race.result.order[1].runnerId
				if Wire.accepts("CareerView", other):
					return false
		var invalid := raw.duplicate(true)
		invalid.runners[0].plan = {"runnerId": 1, "action": "Rest", "activity": "Sprint", "reason": "Recovering"}
		if Wire.accepts("CareerView", invalid):
			return false
		raw.status = "Training" if label == "Exploring" else "Exploring"
		if Wire.accepts("CareerView", raw):
			return false
	var dnf := {"runnerId": 1, "seconds": Limits.DNF, "used": []}
	return Wire.accepts("Finish", dnf) and not Finish.new(dnf).did_finish() and not Wire.accepts("Finish", dnf.merged({"seconds": -2}, true))


func _initialize() -> void:
	if not _controls_and_errors():
		push_error("Invalid control bounds, WebSocket path or ApiError mapping")
		quit(1)
		return
	if not _snapshots() or not _careers():
		push_error("Scala race frames or restored career contracts failed")
		quit(1)
		return
	if not _request_shapes():
		push_error("Request limits, identity, enum or control validation failed")
		quit(1)
		return
	if not _numbers() or not _dated_commands():
		push_error("Protocol 3 login, sign-out or server UTC rollover failed")
		quit(1)
		return
	var file := FileAccess.open("res://backend/target/profile-list.json", FileAccess.READ)
	if file == null:
		push_error("Run the Scala tests before the Godot contract check.")
		quit(1)
		return
	var data: Variant = JSON.parse_string(file.get_as_text())
	if not Wire.accepts("ProfileList", data) or Profiles.ROUTE != "listprofiles":
		push_error("ProfileList contract mismatch")
		quit(1)
		return
	var response := Profiles.Response.new(data)
	if response.profiles.size() != 39 or response.courses.size() != 138:
		quit(1)
		return
	var catalog := response.typed()
	if not await _save_states(response) or typeof(catalog.courses[0].courseId) != TYPE_INT:
		quit(1)
		return
	if catalog.skillNames.size() != 120 or typeof(catalog.skillNames.keys()[0]) != TYPE_INT:
		quit(1)
		return
	for invalid: String in ["01", "-0", "+1", "bad", "2147483648"]:
		if Wire.accepts("ProfileList", data.merged({"skillNames": {invalid: "test"}}, true)):
			quit(1)
			return
	data.profiles[0].aptitudes.turf = "unknown"
	if Wire.accepts("ProfileList", data):
		quit(1)
		return
	print("P3 Godot contracts passed (3 frames, 4 restored careers, 13 codes, 120 skills, 138 courses).")
	quit(0)
