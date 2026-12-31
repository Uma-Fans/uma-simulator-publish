## Disposable test server started by test_terminal_recovery.py. Never read a player's credentials.
extends SceneTree

const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const RaceExit := preload("res://game/main/apis/race_exit.gd")
const Client := preload("res://game/main/apis/transport.gd")
const RaceStream := preload("res://game/main/apis/race_stream.gd")
var frames: Array[RaceSnapshot] = []
var interrupted: RaceExit


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 6 or not args[0].is_valid_int() or OS.get_environment("TRACEN_TEST_SESSION").is_empty():
		return quit(1)
	var client := Client.new()
	var race := RaceStream.new()
	root.add_child(client)
	root.add_child(race)
	client.select_server("http://127.0.0.1:" + args[0])
	client.token = OS.get_environment("TRACEN_TEST_SESSION")
	race.snapshot.connect(func(snapshot: RaceSnapshot) -> void: frames.append(snapshot))
	race.interrupted.connect(func(reason: RaceExit) -> void: interrupted = reason)
	race.connect_race(client,args[1],args[2],args[3])
	var deadline := Time.get_ticks_msec() + 15000
	while not interrupted and (frames.is_empty() or not frames[-1].finished) and Time.get_ticks_msec() < deadline:
		await process_frame
	var saved_tick := int(args[4])
	var good := frames.size() == 1 and frames[0].tick == saved_tick and frames[0].accepted == 3
	if args[5] == "blocked":
		good = good and not frames[0].finished and interrupted != null and not interrupted.message.is_empty()
	else:
		good = good and frames[0].finished and interrupted == null and race.exit_reason.kind == RaceExit.Kind.COMPLETED
	print("Terminal %s, frames %d, tick %d, interrupted %s" % [
		args[5],frames.size(),frames[0].tick if frames else -1,interrupted != null])
	await create_timer(.12).timeout
	quit(0 if good else 1)
