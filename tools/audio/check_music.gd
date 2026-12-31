## Use the real MP3 decoder and headless mixer. Tests never copy or modify local music.
extends "res://tools/walk/walk_driver.gd"

const Director := preload("res://game/main/audio/music_director.gd")
const Launcher := preload("res://game/main/startup/launcher.gd")
const Catalog := Director.Catalog
const Book := Director.Book
const Settings := Director.Settings
const RacePanel := Director.RacePanel
const Snapshot := Book.Season.Snapshot
const FIXTURES := "res://backend/target/fixture/"
const COUNTDOWN := RacePanel.COUNT_SECONDS * 3.0


# Supply the grid immediately, including during preconnect. The actual panel
# decides when to expose it, release the gate and send the first command.
class GridStream extends RacePanel.StreamClient:
	var grid: RaceSnapshot

	func connect_race(_client_arg: Transport, _career: String, _id: String, _version: String,
			_watch := false, _manual := false) -> void:
		snapshot.emit(grid)


var music: Director
var book: Book
var index: Snapshot.CatalogIndex


func _run() -> void:
	create_timer(480.0).timeout.connect(func() -> void:
		printerr("Music check timed out")
		quit(1))
	_filters()
	_fanfares()
	_directories()
	await _missing()
	var catalog := Catalog.new()
	if not catalog._roots.is_empty():
		_library(catalog._roots[0])
		if failed == 0:
			await _playback()
	else:
		print("No local library. Asset/playback checks skipped, silent mode exercised.")
	print("Music: %d/%d checks passed" % [checks - failed, checks])
	quit(1 if failed else 0)


func _filters() -> void:
	for path: String in ["01-race/test.mp3", "06-stingers/long.mp3", "05-songs/Game Size.mp3",
			"02-bgm-am/SHORT edit.mp3", "03-bgm-gm/gamesize.mp3", "04-bgm-dm/game_size.mp3"]:
		_check(not Catalog.eligible(path, 70.0), "Excluded " + path)
	_check(not Catalog.eligible(Catalog.DAY[0], 29.99) and Catalog.eligible(Catalog.DAY[0], 30.0),
			"Minimum ambient duration is inclusive")


func _fanfares() -> void:
	_check(is_equal_approx(COUNTDOWN, 2.19), "Three 730 ms countdown beats")
	for pair: Array in [["Tokyo", 10, 5], ["Nakayama", 10, 5], ["Hanshin", 13, 8], ["Kyoto", 13, 8],
			["Sapporo", 9, 4], ["Hakodate", 9, 4], ["Chukyo", 11, 6], ["Kokura", 11, 6],
			["Fukushima", 12, 7], ["Niigata", 12, 7], ["Ooi", 15, 15], ["Longchamp", 18, 18],
			["Santa Anita Park", 17, 17], ["Kawasaki", 17, 17], ["Funabashi", 17, 17],
			["Morioka", 17, 17], ["Del Mar", 17, 17]]:
		_check(Catalog.fanfare(pair[0], 1600, "") == pair[1] and Catalog.fanfare(pair[0], 1600, "Cup") == pair[2],
				"Open and graded: " + pair[0])
	_check(Catalog.fanfare("Tokyo", 2400, "Classic") == 1 and Catalog.fanfare("Kyoto", 2400, "Classic") == 2
			and Catalog.fanfare("Hanshin", 2200, "Classic") == 3 and Catalog.fanfare("Ooi", 2000, "Cup") == 14,
			"Classic and special venue distances")
	_check(Catalog.fanfare("Tokyo", 2400, "Semifinal") == 24 and Catalog.fanfare("Kyoto", 1600, "Final") == 23,
			"URA overrides venue")
	_check(absf(Catalog.offset(1, COUNTDOWN, 26.13) - 19.44) < 0.001
			and Catalog.offset(1, COUNTDOWN, 1.0) == 0.0, "Tokyo cadence and short-file clamp")


func _directories() -> void:
	var sidecar := Catalog.sidecar_directory()
	if OS.has_feature("editor"):
		_check(sidecar.is_empty() and Catalog.new("res://", "user://")._roots == ["res://", "user://"],
				"Editor ignores directories next to Godot")
	else:
		var base := OS.get_executable_path().get_base_dir()
		var relative := "../../../music" if OS.get_name() == "macOS" else "music"
		_check(sidecar == base.path_join(relative).simplify_path(), "Music sits beside the exported app")
	var ordered := Catalog.new("res://", "user://", "res://game/")
	_check(ordered._roots == ["res://", "res://game/", "user://"], "Source before sidecar before user")
	_check(Catalog.new("", "user://", "user://")._roots == ["user://"], "Skip empty and duplicate roots")


func _missing() -> void:
	var silent := Director.new()
	var absent := "user://missing-music-%d" % Time.get_ticks_usec()
	silent.catalog = Catalog.new(absent, absent + "-fallback", "")
	root.add_child(silent)
	silent.workout("Football")
	silent.countdown("Tokyo", 2400, "Classic", COUNTDOWN)
	_check(not silent._arc and not silent._front.stream, "Missing fanfare and race loop")
	var hud := RacePanel.Overlay.new()
	# Let _ready attach the retained layers so freeing the HUD retires them too.
	root.add_child(hud)
	var grid := RacePanel.RaceSnapshot.new({
		"attemptId": "test", "tick": 0, "accepted": -1, "finished": false, "field": [{
			"runnerId": 1, "metres": 0, "lane": 1, "speed": 0, "hp": 100, "maxHp": 100,
			"rank": 1, "phase": "Early", "spurt": false, "blocked": false, "active": []}]})
	hud.runner = grid.field[0]
	silent._frame(grid, hud)
	_check(silent.cue == Director.Cue.RUN and not silent._front.playing, "Green without music")
	grid.finished = true
	silent._frame(grid, hud)
	_check(silent.track == Catalog.DNF and not silent._front.playing, "DNF without music")
	hud.free()
	silent.result("Champion", 1, true)
	silent.campus()
	await process_frame
	_check(not silent._ambient and not silent._arc and not silent._front.stream and not silent._back.stream,
			"No library stays silent through every transition")
	silent.free()


func _library(directory: String) -> void:
	# Test the first installed library as a sidecar, without filling holes from another root.
	var catalog := Catalog.new("", "", directory)
	var paths := Catalog.DAY + Catalog.NIGHT
	paths.append_array(Catalog.WORKOUTS.values())
	paths.append_array(Catalog.FANFARES.values())
	paths.append_array([Catalog.ENTRY, Catalog.ARC, Catalog.FINISH_FIRST, Catalog.FINISH, Catalog.DNF,
			Catalog.FIRST, Catalog.RESULT, Catalog.RETRY, Catalog.CHAMPION, Catalog.ENDED])
	for path in paths:
		var audio := catalog.open(path)
		_check(audio != null, "Local file " + path)
		if not audio:
			continue
		var playback := audio.instantiate_playback()
		playback.start(audio.get_length() * 0.3)
		var samples := playback.mix_audio(1.0, 8192)
		playback.stop()
		var peak := 0.0
		for pair in samples:
			peak = maxf(peak, pair.length_squared())
		_check(samples.size() == 8192 and peak > 0.000001, "Decoded stereo frames " + path)
		if path in Catalog.DAY or path in Catalog.NIGHT:
			_check(Catalog.eligible(path, audio.get_length()) and not audio.loop, "Full ambient track " + path)
		elif path in Catalog.FANFARES.values():
			var number: int = Catalog.FANFARES.find_key(path)
			var start := Catalog.offset(number, COUNTDOWN, audio.get_length())
			_check(start > 0 and start + COUNTDOWN <= audio.get_length()
					and is_equal_approx(start + COUNTDOWN, Catalog.CADENCE[number]), "Fanfare timing " + path)
	print("Decoded %d mapped MP3s, including %d fanfares" % [paths.size(), Catalog.FANFARES.size()])
	var fallback := Catalog.new("res://game/", directory, "res://game/main/")
	_check(fallback.open(Catalog.ARC) != null, "User root supplies a track missing in source and sidecar")
	for night: bool in [false, true]:
		var pool := Catalog.NIGHT if night else Catalog.DAY
		var heard: Array[String] = []
		for i in pool.size() + 1:
			var audio := catalog.next_ambient(1200 if night else 840)
			_check(audio != null and catalog.last_ambient in pool and catalog.last_ambient not in heard,
					"Day/night shuffle without replacement or boundary repeat")
			heard.append(catalog.last_ambient)
			if i == pool.size() - 1:
				heard = heard.slice(-4)


func _playback() -> void:
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	var launcher := scene.instantiate() as Launcher
	launcher.settings_file = "user://music-launch-%d.cfg" % OS.get_process_id()
	root.add_child(launcher)
	current_scene = launcher
	await create_timer(0.85).timeout
	_check(launcher.title.visible and launcher._music.playing, "Music starts at the real title")
	var catalog := launcher._catalog
	var audio := launcher._music.stream
	var name := catalog.last_ambient
	var position := launcher._music.get_playback_position()
	launcher.title.career_requested.emit()
	await process_frame
	_check(launcher.career != null and launcher._music.stream == audio, "Sign-in keeps the title track")
	launcher.show_title()
	launcher.title.begin_campus_entry()
	while current_scene == launcher and launcher.loading:
		await process_frame
	if current_scene == launcher:
		_check(false, "Enter the academy from the launcher")
		return
	var game := current_scene
	music = game.get_node("Music")
	book = game.get_node("Career")
	# Campus uses a new deck, but inherits the MP3, shuffle state and cursor.
	_check(book.state == Book.State.CAMPUS and music.catalog == catalog and music._front.playing
			and music._front.stream == audio and music.track == name
			and music._cursor >= position and music._front.get_playback_position() >= music._cursor - 0.035,
			"Campus resumes the title recording at the hand-off position")
	var original := music._front.get_stream_playback()
	position = music._front.get_playback_position()
	book.show_book()
	book.hide_book()
	music._clock.set_time(22 * 60)
	await create_timer(0.18).timeout
	_check(music.track == name and music._front.get_stream_playback() == original
			and music._front.get_playback_position() > position, "Book and nightfall never cut a song")
	if "--full-track" in OS.get_cmdline_user_args():
		var length := music._ambient.get_length()
		print("Playing to natural EOF: %s (%.2f s)" % [name, length])
		var previous := position
		while music.track == name and music._front.get_playback_position() < length - 0.5:
			await create_timer(0.1).timeout
			var now := music._front.get_playback_position()
			if music.track != name or now < previous or music._front.get_stream_playback() != original:
				_check(false, "Decoder was interrupted before the last half second")
				break
			previous = now
		_check(previous >= length - 0.5, "Whole song played through without seeking")
	else:
		# In the short suite, advance only the test player and wait for real EOF.
		music._front.seek(music._ambient.get_length() - 0.5)
	await create_timer(0.12).timeout
	_check(music.track == name, "Still the same track before EOF")
	await create_timer(0.75).timeout
	_check(music.track != name and music.track in Catalog.NIGHT and music._front.playing, "Natural EOF draws a night track")
	await create_timer(0.5).timeout
	_mix()
	await _workouts()
	if FileAccess.file_exists(FIXTURES + "career-Racing.json"):
		index = Snapshot.CatalogIndex.new(Snapshot.CatalogIndex.ProfileList.new(
				JSON.parse_string(FileAccess.get_file_as_string("res://backend/target/profile-list.json"))))
		await _field()
		await _race(false)
		await _race(true)
		await _race(false, true)
	else:
		_check(false, "Generate the same Scala fixtures as check_render.gd for race integration")
	game.queue_free()
	await create_timer(0.25).timeout


func _mix() -> void:
	var prefs := Settings.new()
	var path := "user://music-check-%d.cfg" % Time.get_ticks_usec()
	prefs.music_volume = 0.37
	prefs.music_muted = true
	_check(prefs.save_file(path) == OK, "Save music preferences")
	var loaded := Settings.new()
	_check(loaded.read_file(path) and loaded.music_muted and is_equal_approx(loaded.music_volume, 0.37), "Reload mix")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	loaded.apply_music(root)
	_check(is_zero_approx(music._front.volume_linear) and music._front.playing, "Mute preserves decoder")
	loaded.music_muted = false
	loaded.apply_music(root)
	_check(is_equal_approx(music._front.volume_linear, 0.37 * db_to_linear(-12)), "Live unmute restores level")


func _workouts() -> void:
	var audio := music._ambient
	var deck := music._front
	for activity in Catalog.WORKOUTS:
		book.workout_started.emit(activity)
		await create_timer(0.60).timeout
		_check(music.track == Catalog.WORKOUTS[activity] and music._front.playing and deck.stream_paused,
				"Workout pauses campus: " + activity)
		var frozen := deck.get_playback_position()
		await create_timer(0.18).timeout
		_check(frozen > 0.1 and is_equal_approx(frozen, deck.get_playback_position()), "Paused cursor stays still")
		book.page_closed.emit()
		_check(music._front == deck and deck.stream == audio and deck.playing
				and absf(deck.get_playback_position() - frozen) < 0.035, "Same decoder resumes at workout exit")
		await create_timer(0.75).timeout
		_check(deck.get_playback_position() > frozen, "Campus continues")
	music.workout("Sprint")
	await create_timer(0.15).timeout
	_check(music._front.volume_linear > 0 and music._back.volume_linear > 0, "Overlapping fade")
	music.campus()
	var playback := music._front.get_stream_playback()
	music.workout("Swimming")
	music.campus()
	await create_timer(0.8).timeout
	_check(music._front.stream == audio and music._front.get_stream_playback() == playback
			and not music._back.playing, "Rapid reversal cancels stale pause and retains the same decoder")


func _fixture(key: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(FIXTURES + key + ".json"))


func _save(key: String) -> void:
	book.season.snapshot = Snapshot.new(Snapshot.Response.new(_fixture("career-" + key)), index)


func _field() -> void:
	_save("Training")
	book.screen.open_book()
	book.start_workout()
	await create_timer(0.6).timeout
	_check(music.track == Catalog.WORKOUTS["Study"] and music._back.stream_paused, "Real study session")
	book.field.pause()
	await create_timer(0.8).timeout
	_check(music.cue == Director.Cue.CAMPUS and book.page == Book.Page.TODAY, "Pausing returns to book music")


func _race(replay: bool, resume := false) -> void:
	_save("Racing")
	var attempt := book.season.snapshot.view.race
	var course := index.courses[attempt.courseId]
	var song := music._ambient
	book.go(Book.Page.HISTORY if replay else Book.Page.RACES)
	await create_timer(0.6).timeout
	if not replay:
		_check(music.track == Catalog.ENTRY and music._back.stream_paused, "Entry page parks the daily song")
	var frozen := music._back.get_playback_position() if not replay else 0.0
	var panel := RacePanel.new()
	panel.stream.free()
	var feed := GridStream.new()
	panel.stream = feed
	book.show_race(panel)
	panel.setup(index.installed(course.courseId), course, index.profiles, attempt.field,
			attempt.controlled, attempt.weather, index.info.skillNames, replay, null, attempt.condition)
	var data := _fixture("field")
	for item: Dictionary in data.field:
		item.runnerId = attempt.field[int(item.runnerId) - 1].runnerId
	feed.grid = RacePanel.RaceSnapshot.new(data)
	panel.enter(book.season.client, "fixture", attempt.attemptId, attempt.pathVersion, attempt.tick if resume else 0)
	if not resume:
		var start := music._front.get_playback_position()
		await create_timer(0.28).timeout
		_check(music.track == Catalog.FANFARES[12] and not music._front.stream.loop and not panel.hud.frame,
				"Niigata Open during countdown")
		_check(absf(start - (15.45 - COUNTDOWN)) < 0.035 and music._front.get_playback_position() > start, "Fanfare seek")
		if replay:
			frozen = music._back.get_playback_position()
		await create_timer(1.62).timeout
		_check(music.cue == Director.Cue.COUNTDOWN and not panel.hud.frame, "No early green during 3-2-1")
		await panel.updated
		_check(music._front.stream == music._arc and music._arc.loop, "Green snapshot switches the player synchronously")
		print("Fanfare %.3f → %.3f s at green, replay=%s" % [start, music._back.get_playback_position(), replay])
	await create_timer(0.35).timeout
	_check(panel.hud.frame != null and music.track == "01-race/arc-race-bgm.mp3" and music._front.playing
			and music._front.stream == music._arc and music._arc.loop, "Loop at green, replay=%s resume=%s" % [replay, resume])
	_check(frozen > 0.0 and absf(music._cursor - frozen) < 0.035, "Campus cursor saved across race decks")
	if not resume:
		music._front.seek(music._arc.get_length() - 0.2)
		await create_timer(0.5).timeout
		_check(music._front.playing and music._front.get_playback_position() < 1.0, "Arc loops across actual EOF")
		panel.hud.runner.finishTime = 71.0
		panel.hud.runner.rank = 1 if replay else 3
		panel.updated.emit(feed.grid)
		await create_timer(0.55).timeout
		_check(music.track == (Catalog.FINISH_FIRST if replay else Catalog.FINISH) and not music._front.stream.loop,
				"Controlled finish before final field")
	book.clear_page()
	book.state = Book.State.OPEN
	if not replay and not resume:
		_save("AwaitingRetry")
		book.go(Book.Page.RACES)
		_check(music.track == Catalog.RETRY, "Missed goal retry")
		_save("Exploring")
		book.go(Book.Page.RESULT)
		_check(music.cue == Director.Cue.RESULT, "Race results")
		for key: String in ["Champion", "Ended"]:
			book.season.snapshot.view.status = key
			book.go(Book.Page.RESULT)
			await create_timer(0.6).timeout
			_check(music.track == (Catalog.CHAMPION if key == "Champion" else Catalog.ENDED)
					and music._front.playing and is_equal_approx(frozen, music._cursor), "Career close: " + key)
	book.go(Book.Page.HISTORY if replay else Book.Page.TODAY)
	print("Campus %.4f → %.4f s on return" % [frozen, music._front.get_playback_position()])
	_check(music._front.stream == song and absf(music._front.get_playback_position() - frozen) < 0.05,
			"Original MP3 resumes at saved sample time after race")
	await create_timer(0.8).timeout
	_check(music._front.playing and music._front.get_playback_position() > frozen and not music._back.playing,
			"Only the original song continues")
