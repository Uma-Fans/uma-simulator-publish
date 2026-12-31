extends SceneTree

const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const RaceExit := preload("res://game/main/apis/race_exit.gd")
const ErrorCode := RaceExit.ErrorCode
const Season := preload("res://game/main/career/state/season.gd")
const Race := preload("res://game/main/apis/race_stream.gd")
const Client := preload("res://game/main/apis/transport.gd")
const SignIn := preload("res://game/main/apis/account/SignInMessage.gd")
const SignOut := preload("res://game/main/apis/account/SignOutMessage.gd")
const Profiles := preload("res://game/main/apis/catalog/ListProfilesMessage.gd")
const Resume := preload("res://game/main/apis/career/ResumeCareerMessage.gd")

# Inject a connect failure before sending anything, then use the real loopback server.
class ConnectProbe extends Client:
	var faults := 0
	var result := HTTPRequest.RESULT_CANT_CONNECT

	func _request(url: String, headers: PackedStringArray, payload: String, method := HTTPClient.METHOD_POST) -> Array:
		if faults > 0:
			faults -= 1
			return [result,0,PackedStringArray(),PackedByteArray()]
		return await super._request(url,headers,payload,method)


var first := Season.new()
var second := Season.new()
var other := Season.new()
var streams: Array[Race] = [Race.new(),Race.new()]
var frames: Array[RaceSnapshot] = [null, null]
var errors: Array[RaceExit] = [null, null]
var checks := 0
var failed := false
var send_controls := true
var directory := "user://hosted-check-" + Client.random_id()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	create_timer(92.0).timeout.connect(func() -> void: _fail("Hosted checks timed out"))
	var args := OS.get_cmdline_user_args()
	var url := args[0]
	var ca := X509Certificate.new()
	_check(ca.load(args[1]) == OK,"Test CA")
	for client in [first,second,other]:
		root.add_child(client)
		client.client.trusted_ca = ca
	for i in 2:
		root.add_child(streams[i])
		streams[i].snapshot.connect(_record.bind(i))
		streams[i].interrupted.connect(_lost.bind(i))
	var password := Client.random_id()
	_check(not Season.valid_server("http://localhost"),"HTTPS required")
	first.save_root = directory
	if not await first.connect_local():
		return _fail(first.last_error)
	_check(await first.start(100101),"Start local")
	var local_id := first.snapshot.view.careerId
	if not await first.connect_remote(url,"tracen-test",password,true):
		return _fail(first.last_error)
	_check(first.slots.is_empty() and first.snapshot == null,"Remote list has no local save")
	_check(not await first.resume(local_id) and first.last_code == ErrorCode.label(ErrorCode.Value.NOT_FOUND),
			"No access to local career")
	if not await first.start(112001):
		return _fail(first.last_error)
	var id := first.snapshot.view.careerId
	_check(await first.list_saves() and first.slots.size() == 1 and first.slots[0].careerId == id,
			"Lost response produces one career")
	_check(not await second.connect_remote(url,"tracen-test",password+"wrong",false),"Wrong password")
	if not await second.connect_remote(url,"tracen-test",password,false):
		return _fail(second.last_error)
	_check(second.client.token != first.client.token and await second.resume(id),"Independent authenticated client")
	_check(await other.connect_remote(url,"other-test",password,true),"New account")
	_check(not await other.resume(id) and other.last_code == ErrorCode.label(ErrorCode.Value.NOT_FOUND),"Other owner blocked")
	var forged: Variant = await first.client.send_message("resumecareer","CareerRequest","CareerView",
			{"careerId":id,"userId":"not-trusted"},true, false)
	_check(forged == null and first.last_code == ErrorCode.label(ErrorCode.Value.BAD_REQUEST),"Untrusted identity rejected")
	if not await first.enter(10301,"FrontRunner"):
		return _fail(first.last_error)
	var a := first.snapshot.view.race
	for stream in streams:
		stream.expect_field(a)
	_check(await first.course_path(10301,"other-client-version") == null
			and first.last_code == ErrorCode.label(ErrorCode.Value.INCOMPATIBLE),
			"Course mismatch keeps the attempt")
	_check(await first.resume(id) and first.snapshot.view.race.attemptId == a.attemptId and first.snapshot.view.race.tick == 0,
			"Resume before the first tick")
	_check(not await second.rest() and second.last_code == ErrorCode.label(ErrorCode.Value.STALE_REVISION),"Stale action")
	_check(await second.resume(id) and second.snapshot.view.race.attemptId == a.attemptId,"Same saved attempt")
	streams[0].connect_race(first.client,id,a.attemptId,a.pathVersion)
	await _reach_tick(0,8)
	if errors[0] != null:
		return _fail("First socket " + errors[0].message)
	streams[1].connect_race(second.client,id,a.attemptId,a.pathVersion)
	var end := Time.get_ticks_msec()+4000
	while errors[1] == null and Time.get_ticks_msec() < end:
		await process_frame
	_check(errors[1] != null and errors[1].kind == RaceExit.Kind.FAILED and errors[1].code == ErrorCode.Value.BUSY
			and errors[1].message.begins_with("Stream capacity reached") and frames[1] == null,
			"Duplicate controller blocked by account limit")
	_check(frames[0].accepted >= 0,"Controls over WSS")
	streams[0].disconnect_race()
	await create_timer(.8).timeout
	_check(await second.resume(id) and second.snapshot.view.race.tick >= 8,"Graceful checkpoint")
	var tick := second.snapshot.view.race.tick
	errors[1] = null
	streams[1].connect_race(second.client,id,a.attemptId,a.pathVersion)
	await _reach_tick(1,tick + 5)
	_check(errors[1] == null and frames[1] != null and frames[1].tick > tick,"Second client resumes")
	send_controls = false
	# A half-open socket receiving frames but sending no controls must release the field.
	end = Time.get_ticks_msec()+13000
	while errors[1] == null and Time.get_ticks_msec() < end:
		await process_frame
	_check(errors[1] != null,"Silent controller released")
	_check(await first.resume(id) and first.snapshot.view.status == "Racing","No result settled by timeout")
	var paused := first.snapshot.view.race.tick
	await create_timer(.8).timeout
	_check(await first.resume(id) and first.snapshot.view.race.tick == paused,"Inactive field paused")
	# Sign out over a second connection holding the same credential while the first socket is running.
	var revoker := ConnectProbe.new()
	root.add_child(revoker)
	revoker.trusted_ca = ca
	revoker.select_server(url)
	revoker.faults = 1
	_check(await revoker.compatible(false),"Public health reconnects before login")
	revoker.faults = 1
	_check(await Profiles.new().send(revoker) != null,"Public catalog reconnects without identity")
	revoker.faults = 2
	_check(await SignIn.new("probe",password,false).send(revoker) == null and revoker.faults == 1,"No login retry")
	revoker.token = first.client.token
	revoker.faults = 3
	_check(await Resume.new(id).send(revoker) == null and revoker.faults == 1,"At most one reconnect")
	revoker.faults = 2
	revoker.call_deferred("select_server",url)
	_check(await Resume.new(id).send(revoker) == null and revoker.faults == 1,"No reconnect across destinations")
	revoker.token = first.client.token
	revoker.faults = 1
	_check(await Resume.new(id).send(revoker) != null,"Read reconnects with the original login")
	revoker.result = HTTPRequest.RESULT_NO_RESPONSE
	revoker.faults = 2
	_check(await SignOut.new().send(revoker) == null and revoker.faults == 1,"No blind retry after lost sign-out response")
	revoker.result = HTTPRequest.RESULT_CANT_CONNECT
	send_controls = true
	errors[0] = null
	frames[0] = null
	streams[0].connect_race(first.client,id,a.attemptId,a.pathVersion)
	await _reach_tick(0,paused+3)
	var logout := await SignOut.new().send(revoker)
	_check(logout != null and logout.signedOut,"Exact service session revoked")
	end = Time.get_ticks_msec()+4000
	while errors[0] == null and Time.get_ticks_msec() < end:
		await process_frame
	_check(errors[0] != null and errors[0].code == ErrorCode.Value.UNAUTHORIZED
			and first.client.token.is_empty() and first.snapshot == null,
			"Live session revocation reaches the client and clears its identity")
	_check(await Resume.new(id).send(revoker) == null,"Signed-out token rejected")
	_check(await second.resume(id) and second.snapshot.view.status == "Racing","Second login still owns the pending field")
	errors[1] = null
	frames[1] = null
	streams[1].connect_race(second.client,id,a.attemptId,a.pathVersion)
	await _reach_tick(1,second.snapshot.view.race.tick+3)
	_check(await second.sign_out(),"Sign out from an active device")
	await process_frame
	await process_frame
	_check(second.client.token.is_empty() and second.destination.is_empty() and second.snapshot == null and
			second.slots.is_empty() and second.records.is_empty() and errors[1] != null,"Device clears its stream and saves")
	_check(await first.connect_local() and first.slots.size() == 1 and await first.resume(local_id),"Local save unaffected")
	var rejected := await Resume.new(id).send(first.client)
	_check(rejected == null and first.last_code == ErrorCode.label(ErrorCode.Value.NOT_FOUND),"Hosted career absent locally")
	var pid := first.local.child_pid
	first.local.stop()
	end = Time.get_ticks_msec()+9000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < end:
		await create_timer(.1).timeout
	_check(not OS.is_process_running(pid),"Local shutdown")
	var folder := ProjectSettings.globalize_path(directory)
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
	if failed:
		return
	print("Hosted career passed  ·  ",checks," checks  ·  paused at tick ",paused)
	quit(0)


func _record(data: RaceSnapshot, i: int) -> void:
	frames[i] = data
	if send_controls:
		streams[i].control(.25,0,0)


func _lost(reason: RaceExit, i: int) -> void:
	errors[i] = reason


func _reach_tick(i: int, tick: int) -> void:
	var end := Time.get_ticks_msec()+10000
	while (not frames[i] or frames[i].tick < tick) and errors[i] == null and Time.get_ticks_msec() < end:
		await process_frame
	_check(frames[i] != null and frames[i].tick >= tick, "Stream %d %s" % [i, errors[i].message if errors[i] else ""])


func _check(ok: bool, detail: String) -> void:
	if not ok:
		_fail(detail)
	checks += 1


func _fail(detail: String) -> void:
	failed = true
	push_error("Hosted career  ·  " + detail)
	first.local.stop()
	quit(1)
