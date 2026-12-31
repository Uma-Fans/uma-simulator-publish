## Optional full-length playthrough. Only public user operations and real-time controls.
## Preserve normal random draws and limited retries. Each run has its own temporary save.
extends SceneTree

const Limits := preload("res://game/main/apis/race/RaceConstants.gd")
const RaceSnapshot := preload("res://game/main/apis/race/types/RaceSnapshot.gd")
const RaceExit := preload("res://game/main/apis/race_exit.gd")
const Season := preload("res://game/main/career/state/season.gd")
const Client := preload("res://game/main/apis/transport.gd")
const Goal := preload("res://game/main/apis/catalog/models/CareerGoal.gd")
const Runner := preload("res://game/main/apis/race/models/RunnerSnapshot.gd")
const Phase := preload("res://game/main/apis/race/models/RacePhase.gd")
const Activity := preload("res://game/main/apis/catalog/models/ActivityDefinition.gd")
const PUSH_TICKS := 5 * Limits.TICK_RATE
const Race := preload("res://game/main/apis/race_stream.gd")
var season := Season.new()
var race := Race.new()
var finish: RaceSnapshot
var interrupted: RaceExit
var total_goals := 0
var purchases := 0
var trainings := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(season)
	root.add_child(race)
	season.save_root = "user://check-season-" + Client.random_id()
	race.snapshot.connect(_steer)
	race.interrupted.connect(func(reason: RaceExit) -> void: interrupted = reason)
	create_timer(1000.0).timeout.connect(func() -> void: _exit(false))
	if not await season.connect_local() or not await season.start(112001):
		await _exit(false)
		return
	var id := season.snapshot.view.careerId
	var trainee := season.snapshot.view.trainee
	while season.snapshot.view.status == "Exploring" and season.snapshot.view.turn <= 30:
		var turn := season.snapshot.view.turn
		var goal := season.snapshot.me.goal
		for offer in season.snapshot.view.offers:
			if not offer.learned and offer.cost <= season.snapshot.me.record.points:
				if not await season.learn(offer.skillId):
					await _exit(false)
					return
				purchases += 1
				break
		if goal and goal.turn == turn:
			if not await _race_goal(goal):
				await _exit(false)
				return
			total_goals += 1
		elif season.snapshot.me.record.energy < 45:
			if not await season.rest():
				await _exit(false)
				return
		else:
			var plan := ["Sprint","Sprint","Football","Sprint","Swimming","Study"]
			var kind: String = plan[trainings%plan.size()]
			var activity: Activity = season.catalog.info.activities.filter(func(a: Activity) -> bool:
				return a.kind == kind)[0]
			if not await season.begin_activity(activity,"Automatic",[]) or not await season.complete():
				await _exit(false)
				return
			trainings += 1
		var roster: Dictionary[int, bool] = {}
		for action in season.snapshot.view.latest.actions:
			roster[action.runnerId] = true
		if roster.size() != 37 or season.snapshot.view.trainee != trainee or season.snapshot.view.careerId != id:
			await _exit(false)
			return
		if season.snapshot.view.status == "Exploring" and season.snapshot.view.turn != turn+1:
			await _exit(false)
			return
	var revision := season.snapshot.view.revision
	var ok := await season.resume(id)
	print("Season %s, %d goals, %d workouts, %d purchases, %d retries left, revision %d" %
		[season.snapshot.view.status,total_goals,trainings,purchases,season.snapshot.view.retries,revision])
	await _exit(ok and season.snapshot.view.status == "Champion" and season.snapshot.view.revision == revision and
			total_goals == 5 and trainings > 0 and purchases > 0)


func _race_goal(goal: Goal) -> bool:
	if not await season.enter(goal.courseId,"FrontRunner"):
		return false
	while season.snapshot.view.status == "Racing":
		var a := season.snapshot.view.race
		finish = null
		race.expect_field(a)
		race.connect_race(season.client,season.snapshot.view.careerId,a.attemptId,a.pathVersion,false,true)
		while not finish and interrupted == null:
			await process_frame
		if interrupted != null or not await season.resume(season.snapshot.view.careerId):
			return false
		var rank: int = finish.field.filter(func(r: Runner) -> bool:
			return r.runnerId == season.snapshot.view.trainee)[0].rank
		print("Turn %d, course %d, finish %d, required top %d, tick %d, accepted %d" %
			[goal.turn,goal.courseId,rank,goal.top,finish.tick,finish.accepted])
		if season.snapshot.view.status == "AwaitingRetry":
			if not await season.retry("FrontRunner"):
				return false
		else:
			var placing := 0
			for result in season.snapshot.view.latest.race.order:
				placing += 1
				if result.runnerId == season.snapshot.view.trainee:
					return result.did_finish() and placing == rank and placing <= goal.top and finish.accepted > 0
			return false
	return false


func _steer(frame: RaceSnapshot) -> void:
	if frame.finished:
		finish = frame
		return
	for runner in frame.field:
		if runner.runnerId != season.snapshot.view.trainee:
			continue
		var steer := -.8 if runner.lane > 1.05 else 0.0
		for rival in frame.field:
			var gap: float = rival.metres-runner.metres
			if gap > 0 and gap < 3.6 and absf(rival.lane-runner.lane) < .95:
				steer = 1.0 if runner.lane < 2 or rival.lane <= runner.lane else -1.0
		var closing := runner.phase in [Phase.Value.LATE, Phase.Value.FINAL]
		# Use the same unit movement vector and binary boost as the keyboard
		# and right mouse. Alternate five-second pushes until the last third.
		var direction := Vector2(1.0,steer).normalized()
		race.control(direction.x,direction.y,float(closing or frame.tick % (2 * PUSH_TICKS) < PUSH_TICKS))
		return


func _exit(success: bool) -> void:
	var pid := season.local.child_pid
	season.local.stop()
	var limit := Time.get_ticks_msec() + 8500
	while pid > 0 and OS.is_process_running(pid) and Time.get_ticks_msec() < limit:
		await create_timer(.05).timeout
	if pid > 0 and OS.is_process_running(pid):
		return quit(1)
	var directory := ProjectSettings.globalize_path(season.save_root)
	if DirAccess.dir_exists_absolute(directory):
		for file in DirAccess.get_files_at(directory):
			DirAccess.remove_absolute(directory.path_join(file))
		DirAccess.remove_absolute(directory)
	if not success:
		push_error("Season failed. " + (interrupted.message if interrupted else season.last_error))
	quit(0 if success else 1)
