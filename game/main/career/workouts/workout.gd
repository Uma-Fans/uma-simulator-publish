## Keep the campus running while checkpoints are saved in order. Each request sees the
## revision returned by its predecessor. Pause drains the queue before opening the book.
extends Node3D

enum Exit { PAUSED, COMPLETE, ERROR }
signal closed(reason: Exit)

const Session := preload("res://game/main/apis/training/models/TrainingSessionView.gd")
const Profile := preload("res://game/main/apis/catalog/models/StartingProfile.gd")
const Sample := preload("res://game/main/apis/training/models/DrillSample.gd")
const Player := preload("res://game/main/player/player.gd")
const Season := preload("res://game/main/career/state/season.gd")
const Exercise := preload("res://game/main/career/workouts/exercises/exercise.gd")
const Route := preload("res://game/main/career/workouts/exercises/route.gd")
const Finishing := preload("res://game/main/career/workouts/exercises/finishing.gd")
const Library := preload("res://game/main/career/workouts/exercises/library.gd")
const Markers := preload("res://game/main/career/workouts/field/markers.gd")
const Partners := preload("res://game/main/career/workouts/field/partners.gd")
const Overlay := preload("res://game/main/career/workouts/field/field_hud.gd")

var exercise: Exercise
var partners := Partners.new()
var hud := Overlay.new()
var _season: Season
var _session: Session
var _pending: Array[Sample] = []
var _saving := false
var _pause := false
var _ending := false


func start(player: Player, season: Season) -> void:
	_season = season
	var save := season.snapshot
	var session := save.view.session
	var group: Dictionary[int, Profile] = {}
	for id in session.participants:
		if id != save.view.trainee:
			group[id] = save.profile(id)
	prepare_session(player, session, group)
	exercise.completed.connect(_enqueue)


# Fixture entry point for independent campus and replay tests.
func prepare(player: Player, session: Dictionary, group: Array) -> void:
	var invited: Dictionary[int, Profile] = {}
	for member: Dictionary in group:
		invited[int(member.record.runnerId)] = Profile.new(member.profile)
	prepare_session(player, Session.new(session), invited)


func prepare_session(player: Player, session: Session, group: Dictionary[int, Profile]) -> void:
	_session = session
	match session.activity:
		"Football": exercise = Finishing.new()
		"Study": exercise = Library.new()
		_: exercise = Route.new()
	var markers := Markers.new()
	add_child(markers)
	exercise.bind(player,markers,session)
	add_child(partners)
	partners.prepare(exercise,group)
	exercise.achieved.connect(_celebrate)
	var layer := CanvasLayer.new()
	layer.layer = 13
	add_child(layer)
	hud.exercise = exercise
	hud.session = session
	layer.add_child(hud)


func _celebrate() -> void:
	var gait := exercise.player.gait
	gait.reaction.start(false, gait.speed)
	partners.encourage()


func _physics_process(delta: float) -> void:
	if not exercise or _pause:
		return
	if not _ending:
		exercise.update(delta)
	partners.step(delta)
	hud.queue_redraw()


func pause() -> void:
	if _pause or _ending:
		return
	_pause = true
	exercise.player.process_mode = Node.PROCESS_MODE_DISABLED
	if not _saving:
		_exit(Exit.PAUSED)


func use_mark() -> bool:
	return not _pause and not _ending and exercise.use_mark()


func toggle_guide() -> void:
	if _pause or _ending or exercise.active:
		return
	exercise.approach.direct = not exercise.approach.direct
	if not exercise.can_travel():
		exercise.cue("career.workouts.bearing" if exercise.approach.direct else "career.workouts.paths")


func travel() -> void:
	if not _pause and not _ending:
		exercise.travel()


func _enqueue(sample: Dictionary) -> void:
	_pending.append(Sample.new(sample))
	if not _saving:
		_drain()


func _drain() -> void:
	_saving = true
	hud.saving = true
	while not _pending.is_empty():
		var confirmed := await _season.confirm_checkpoint(_pending[0])
		if not confirmed:
			_exit(Exit.ERROR)
			return
		_pending.pop_front()
		_session = confirmed
		hud.session = confirmed
		if not _session.solutions.is_empty():
			var key := "career.workouts.correct_answer" if _session.grades[-1] > .5 else "career.workouts.answer"
			exercise.cue(key, 2.1, "career.workouts.book." + _session.solutions[-1])
	_saving = false
	hud.saving = false
	hud.queue_redraw()
	if int(_session.progress) == _session.targets.size():
		_ending = true
		# No more sampling. Leave the player free to brake or move on
		# while the partners finish their acknowledgement.
		exercise.all_saved = true
		await get_tree().create_timer(3.12 if exercise.kind == "Sprint" else 1.55).timeout
		_exit(Exit.COMPLETE)
	elif _pause:
		_exit(Exit.PAUSED)


func _exit(reason: Exit) -> void:
	_ending = true
	release()
	closed.emit(reason)


func release() -> void:
	if exercise:
		exercise.stop()
		partners.release()
		exercise = null
	hud.hide()
	queue_free()
