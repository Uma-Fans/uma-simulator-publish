## The academy owns two music players. Only its own book and race panel drive them.
extends Node

const Book := preload("res://game/main/career/book.gd")
const Clock := preload("res://game/main/campus/academy_clock.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const Catalog := preload("res://game/main/audio/music_catalog.gd")
const Deck := preload("res://game/main/audio/music_deck.gd")
const RacePanel := preload("res://game/main/racing/race_panel.gd")
const Page := Book.Page

enum Cue { CAMPUS, WORKOUT, ENTRY, COUNTDOWN, RUN, FINISH, RESULT }

var catalog := Catalog.new()
var cue := Cue.CAMPUS
var track := ""
var _book: Book
var _clock: Clock
var _front := Deck.new()
var _back := Deck.new()
var _title_deck: Deck
var _ambient: AudioStreamMP3
var _cursor := 0.0
var _arc: AudioStreamMP3


# The lightweight title has no race or workout dependencies. Continue its
# current recording and shuffle list when the first game world takes over.
func inherit_ambient(source: Catalog, deck: Deck) -> void:
	catalog = source
	_title_deck = deck


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for deck: Deck in [_front, _back]:
		add_child(deck)
		deck.finished.connect(_finished.bind(deck))
	_book = get_node_or_null("../Career")
	_clock = get_node_or_null("../Clock")
	if _book:
		# Like AcademyScreen, leave secondary campuses (preview viewports,
		# captures, isolated tools) silent. Only the playable scene owns music.
		if get_parent() != get_tree().current_scene:
			return
		_book.page_opened.connect(_page)
		_book.page_closed.connect(campus)
		_book.workout_started.connect(workout)
		_book.race_opened.connect(_watch_race)
		var settings := _book.player.orbit.settings
		set_music_mix(settings.music_volume, settings.music_muted)
	add_to_group(Settings.MUSIC_GROUP)
	# Let the title keep playing while the campus and trainee initialize.
	if _title_deck and _title_deck.stream:
		_ambient = _title_deck.stream as AudioStreamMP3
		_cursor = _title_deck.get_playback_position()
		track = catalog.last_ambient
		_title_deck.stop()
	_title_deck = null
	if _ambient:
		_transition(_ambient, -12.0, .10)
	else:
		campus()


func set_music_mix(volume: float, muted: bool) -> void:
	_front.mix = 0.0 if muted else clampf(volume, 0.0, 1.0)
	_back.mix = _front.mix


func campus() -> void:
	if cue == Cue.CAMPUS and _ambient:
		return
	cue = Cue.CAMPUS
	_arc = null
	if not _ambient:
		_ambient = catalog.next_ambient(floori(_clock.minutes) if _clock else 840)
		_cursor = 0.0
	track = catalog.last_ambient if _ambient else ""
	_transition(_ambient, -12.0, 0.65)


func workout(activity: String) -> void:
	_special(Cue.WORKOUT, Catalog.WORKOUTS[activity], -9.0, true)


func _page(page: Book.Page) -> void:
	var save := _book.season.snapshot
	if page == Page.RACES:
		if save.view.status == "AwaitingRetry":
			_result(Catalog.RETRY)
		else:
			_special(Cue.ENTRY, Catalog.ENTRY, -11.0, true)
	elif page == Page.RESULT and save.view.latest.race:
		var place := int(save.latest_action.position)
		result(save.view.status, place, save.view.latest.race.order[place - 1].did_finish())
	else:
		campus()


func _watch_race(panel: RacePanel) -> void:
	panel.starting.connect(_starting)
	panel.updated.connect(_frame.bind(panel.hud))
	panel.tree_exiting.connect(_leaving_race, CONNECT_ONE_SHOT)


func _starting(course: RacePanel.CourseSummary, attempt: String, seconds: float) -> void:
	var stage := ""
	var season := _book.season
	var view := season.snapshot.view
	if view.race and view.race.attemptId == attempt:
		if view.race.goal:
			stage = view.race.goal.stage
	else:
		# Replays can belong to a previous turn, including a superseded attempt.
		for record in season.records:
			if record.result.attemptId == attempt:
				for goal in view.goals:
					if goal.turn == record.turn and goal.courseId == course.courseId:
						stage = goal.stage
				break
	countdown(course.venue, course.length, stage, seconds)


func countdown(venue: String, metres: int, stage: String, seconds: float) -> void:
	# Prepare the MP3 before the timers start. No file I/O on the green frame.
	_arc = catalog.open(Catalog.ARC, true)
	if seconds <= 0.0:
		_special(Cue.ENTRY, Catalog.ENTRY, -11.0, true)
		return
	var number := Catalog.fanfare(venue, metres, stage)
	cue = Cue.COUNTDOWN
	track = Catalog.FANFARES[number]
	var fanfare := catalog.open(track)
	var start := Catalog.offset(number, seconds, fanfare.get_length()) if fanfare else 0.0
	_transition(fanfare, -8.0, 0.16, start)


func _frame(frame: RacePanel.RaceSnapshot, hud: RacePanel.Overlay) -> void:
	if cue == Cue.FINISH:
		return
	var runner := hud.runner
	if runner.finishTime != null or frame.finished:
		var finish := Catalog.FINISH_FIRST if runner.rank == 1 else Catalog.FINISH
		_special(Cue.FINISH, finish if runner.finishTime != null else Catalog.DNF, -8.0, false)
	elif cue != Cue.RUN:
		# updated is emitted after the grid hold, in the same frame as the green lights.
		cue = Cue.RUN
		track = Catalog.ARC
		_transition(_arc, -4.0, 0.23)


func _leaving_race() -> void:
	_arc = null
	# Keep the finish cue across the authoritative save refresh.
	if is_inside_tree() and cue != Cue.FINISH:
		campus()


func result(status: String, place: int, finished: bool) -> void:
	match status:
		"Champion": _result(Catalog.CHAMPION)
		"Ended": _result(Catalog.ENDED)
		_:
			if not finished:
				_result(Catalog.RETRY)
			else:
				_result(Catalog.FIRST if place == 1 else Catalog.RESULT)


func _result(path: String) -> void:
	_special(Cue.RESULT, path, -10.0, true)


func _special(next: Cue, path: String, db: float, loop: bool) -> void:
	if cue == next and track == path:
		return
	cue = next
	track = path
	_transition(catalog.open(path, loop), db, 0.45)


func _transition(audio: AudioStreamMP3, db: float, seconds: float, offset := 0.0) -> void:
	if not audio and not _front.stream and not _back.stream:
		return
	# If a third request arrives mid-fade, retire the old tail quickly before
	# reusing that player. Reversing into the same campus stream needs no seek.
	if audio and _front.stream == audio:
		_back.fade(0.0, seconds, _retire.bind(_back))
		_front.fade(db_to_linear(db), seconds)
	elif _back.playing and _back.stream != audio:
		_back.fade(0.0, 0.045, _switch.bind(audio, db, seconds, offset))
	else:
		_switch(audio, db, seconds, offset)


func _switch(audio: AudioStreamMP3, db: float, seconds: float, offset: float) -> void:
	var incoming := _back
	_back = _front
	_front = incoming
	_back.fade(0.0, seconds, _retire.bind(_back))
	if audio and incoming.stream == audio:
		incoming.stream_paused = false
	else:
		_retire(incoming)
		if incoming.stream:
			# Only a paused campus song survives retirement. Both players are
			# needed for the next crossfade, so keep its decoder time and MP3.
			_cursor = incoming.get_playback_position()
			incoming.stop()
		incoming.start(audio, _cursor if audio == _ambient else offset)
	incoming.fade(db_to_linear(db) if audio else 0.0, seconds)


func _retire(deck: Deck) -> void:
	if deck.stream and deck.stream == _ambient:
		deck.stream_paused = true
	else:
		deck.stop()
		deck.stream = null


func _finished(deck: Deck) -> void:
	if deck.stream != _ambient or not _ambient:
		return
	_ambient = null
	deck.stream = null
	if cue == Cue.CAMPUS:
		campus()
