extends SceneTree

const Limits := preload("res://game/main/apis/race/RaceConstants.gd")
const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const RaceExit := preload("res://game/main/apis/race_exit.gd")
const Season := preload("res://game/main/career/state/season.gd")
const CareerView := preload("res://game/main/apis/career/models/CareerView.gd")
const Race := preload("res://game/main/apis/race_stream.gd")
const Client := preload("res://game/main/apis/transport.gd")

# Log only the public route and numerical outcomes, including recovered connection failures.
class MeasuredClient extends Client:
	func _request(url: String, headers: PackedStringArray, payload: String, method := HTTPClient.METHOD_POST) -> Array:
		var reply := await super._request(url,headers,payload,method)
		if reply.is_empty():
			print("HTTP request did not start: ",url.get_file())
		elif reply[0] != HTTPRequest.RESULT_SUCCESS or reply[1] != 200:
			print("HTTP attempt %s result %d status %d" % [url.get_file(),reply[0],reply[1]])
		return reply


var clients: Array[Season] = []
var links: Array[Race] = []
var prior_ticks: Array[int] = []
var stamps: Array[int] = []
var seq: Array[int] = []
var gaps: Array[int] = []
var latency: Array[int] = []
var live := 0
var full := false
var soak := false
var finished: Dictionary[int, bool] = {}
var started: Dictionary[int, int] = {}
var mix_count := 0
var previous: Dictionary[int, CareerView] = {}
var replay_count := 0
var watching := 0
var missing := 0
var failed := false
var cadence_warnings := 0
var interval: Array[int] = []
var counts: Array[int] = []


func _initialize() -> void:
	_run.call_deferred()


func _player(ca: X509Certificate) -> Season:
	var player := Season.new()
	player.client.free()
	player.client = MeasuredClient.new()
	player.client.trusted_ca = ca
	root.add_child(player)
	return player


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var ca := X509Certificate.new()
	if ca.load(args[1]) != OK:
		return _failed("Test CA")
	full = args.has("--full")
	soak = args.has("--soak")
	var until := Time.get_ticks_msec() + (1800000 if soak else 0)
	create_timer(2200.0 if soak else 280.0 if full else 110.0).timeout.connect(func() -> void: _failed("Load test timeout"))
	if soak:
		_mix.call_deferred(args[0], ca, until)
	var batches := [12] if soak else [24] if full else [1,4,12,24]
	while not batches.is_empty():
		var n: int = batches.pop_front()
		while clients.size() < n:
			var i := clients.size()
			var person := _player(ca)
			if not person.valid_server(args[0]) or not args[0].begins_with("https://127.0.0.1:"):
				return _failed("Load fixture only runs against its temporary loopback server")
			if not await person.connect_remote(args[0],"load-%02d" % i,Client.random_id(),true):
				return _failed(person.last_error)
			if not await person.start(100101) or not await person.enter(10606,"PaceChaser"):
				return _failed(person.last_error)
			if person.snapshot.view.race.field.size() != Limits.MAX_RUNNERS:
				return _failed("Field size")
			clients.append(person)
			var socket := Race.new()
			links.append(socket)
			root.add_child(socket)
			socket.snapshot.connect(_on_frame.bind(i))
			socket.interrupted.connect(_interrupted)
		await _run_batch(n)
		# A quit from a nested coroutine only takes effect at the end of this frame.
		# Do not overwrite its nonzero status with the normal exit below.
		if failed:
			return
		if soak and Time.get_ticks_msec() < until:
			for person in clients:
				if not await person.start(100101) or not await person.enter(10606,"PaceChaser"):
					return _failed(person.last_error)
			batches.append(n)
	if soak:
		print("Completed mixed sign-ins, queries, workouts and sign-outs: ",mix_count)
		print("Concurrent replays completed: ", replay_count)
		if replay_count < 2 or watching > 0:
			return _failed("Missing concurrent replay")
		if mix_count < 120:
			return _failed("Too little background activity")
	if failed:
		return
	if cadence_warnings:
		print("Sustained workload completed with %d cadence warnings." % cadence_warnings)
	else:
		print("Hosted load checks passed.")
	quit(0)


func _mix(url: String, ca: X509Certificate, until: int) -> void:
	var other := _player(ca)
	var secret := Client.random_id()
	while Time.get_ticks_msec() < until:
		if not await other.connect_remote(url, "soak-test-%d" % (mix_count % 3), secret, mix_count < 3):
			return _failed(other.last_error)
		if not await other.start(100101) or not await other.list_saves():
			return _failed(other.last_error)
		if not await other.begin_activity(other.catalog.info.activities[0],"Automatic",[]) or not await other.complete():
			return _failed(other.last_error)
		if not await other.sign_out() or not other.client.token.is_empty() or other.snapshot != null:
			return _failed("Mixed user did not complete hosted sign-out")
		mix_count += 1
		await create_timer(5.0).timeout


func _run_batch(n: int) -> void:
	print("Starting %d hosted races" % n)
	live = n
	for values: Array in [prior_ticks,stamps,seq,gaps,counts]:
		values.resize(live)
		values.fill(-1)
	latency.clear()
	interval.clear()
	missing = 0
	finished.clear()
	started.clear()
	# Use the preceding batch's saved attempts while the same accounts control new ones.
	for index in previous:
		var saved := previous[index]
		var replay := Race.new()
		root.add_child(replay)
		watching += 1
		replay.interrupted.connect(_interrupted)
		replay.snapshot.connect(func(frame: RaceSnapshot) -> void:
			if frame.finished:
				watching -= 1
				replay_count += 1
				replay.queue_free())
		replay.expect_field(saved.race)
		replay.connect_race(clients[index].client, saved.careerId, saved.race.attemptId, saved.race.pathVersion, true)
	previous.clear()
	for i in live:
		var s := clients[i]
		var view := s.snapshot.view
		var a := view.race
		links[i].expect_field(a)
		links[i].connect_race(s.client,view.careerId,a.attemptId,a.pathVersion)
		if soak and i < 2:
			previous[i] = view
	var prior_frame := Time.get_ticks_usec()
	while watching > 0 or (finished.size() < n if full else counts.min() < 92):
		await process_frame
		var now := Time.get_ticks_usec()
		if now - prior_frame > roundi(1e6 / Limits.TICK_RATE):
			print("Client frame gap at %d ms, interval %.2f ms" % [Time.get_ticks_msec(),(now-prior_frame)/1000.0])
		prior_frame = now
	for i in live:
		links[i].disconnect_race()
	if full:
		for i in live:
			var player := clients[i]
			if not await player.resume(player.snapshot.view.careerId) or player.snapshot.view.turn != 2 \
					or player.snapshot.view.latest.actions.size() != 37:
				return _failed("Race did not settle exactly once")
			print("Field %d: ticks %d..%d, accepted %d, turn %d" % [i,started[i],prior_ticks[i],seq[i],player.snapshot.view.turn])
	latency.sort()
	interval.sort()
	var ack := _distribution(latency)
	var cadence := _distribution(interval)
	print("%d careers  ·  %d acknowledged  ·  %d skipped  ·  acceptance ms %s  ·  snapshot interval ms %s" %
			[live,latency.size(),missing,ack,cadence])
	if latency.size() < live * 75:
		return _failed("Not enough acknowledged inputs")
	if full and (missing > 0 or latency[int(latency.size()*.99)] >= 133000):
		if not soak:
			return _failed("Full-race latency or cadence target missed")
		cadence_warnings += 1
		print("Latency or cadence target missed in this run")
	await create_timer(1.0).timeout


func _on_frame(frame: RaceSnapshot, index: int) -> void:
	var now := Time.get_ticks_usec()
	var current := frame.tick
	var accepted := frame.accepted
	if counts[index] >= 3:
		var skipped := maxi(0,current - prior_ticks[index]-1)
		if skipped:
			print("Display gap at %d ms, field %d, tick %d to %d, interval %.2f ms" %
				[Time.get_ticks_msec(),index,prior_ticks[index],current,(now-gaps[index])/1000.0])
		missing += skipped
		interval.append(now-gaps[index])
		if accepted == seq[index]:
			latency.append(now-stamps[index])
	if not started.has(index):
		started[index] = current
	if frame.finished:
		finished[index] = true
		seq[index] = accepted
	elif stamps[index] < 0 or accepted >= seq[index]:
		seq[index] = accepted+1
		stamps[index] = now
		links[index].control(.35,.6 if current % 40 < 20 else -.6,.1)
	counts[index] += 1
	prior_ticks[index] = current
	gaps[index] = now


func _distribution(samples: Array[int]) -> String:
	if samples.is_empty():
		return "no samples"
	return "%.2f/%.2f/%.2f/%.2f" % [samples[int(samples.size()*.5)]/1000.0,
			samples[int(samples.size()*.95)]/1000.0,samples[int(samples.size()*.99)]/1000.0,samples[-1]/1000.0]


func _interrupted(reason: RaceExit) -> void:
	_failed(reason.code_label() + " " + reason.message)


func _failed(detail: String) -> void:
	failed = true
	push_error(detail)
	quit(1)
