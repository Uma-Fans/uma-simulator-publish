extends AudioStreamPlayer

# 全局背景音乐管理器（Autoload）：在主菜单与校园探索期间从 design/music 或 user://music 随机整首播放日常 BGM，
# 自动过滤 <30 秒、short/gamesize 短版及比赛/音效目录；比赛期间暂停日常轨并用独立播放器切换赛事提示音，结束后断点续播。
const SOURCE_MUSIC := "res://design/music"
const PLAYER_MUSIC := "user://music"
const FORMATS := ["ogg", "mp3", "wav"]
const RACE_FOLDER := "01-race"
const STINGERS_FOLDER := "06-stingers"
const MIN_AMBIENT_SECONDS := 30.0
const AMBIENT_VOLUME_DB := -16.0
const RACE_VOLUME_DB := -8.0

enum RaceCue { ENTRY, START, RUN, RESULTS }

const RACE_TRACKS := {
	RaceCue.ENTRY: "02-bgm-am/1-05. am003 -Cleats, Powerfully and Lightly.mp3",
	RaceCue.START: RACE_FOLDER + "/8-01. 1001 cl#2 -Tokyo & Nakayama G1 Race.mp3",
	RaceCue.RUN: RACE_FOLDER + "/arc-race-bgm.mp3",
	RaceCue.RESULTS: RACE_FOLDER + "/8-10. 1010 cl#2 -Tokyo & Nakayama Open Race.mp3",
}
# The closing phrase of the 26-second fanfare fits the existing countdown.
const START_OFFSET := 19.5

var _remaining: Array[String] = []
var _music_directory := SOURCE_MUSIC
var _skipped_tracks: Dictionary[String, bool] = {}
var _last_track := ""
var _random := RandomNumberGenerator.new()
var _race_player := AudioStreamPlayer.new()
var _using_race_cue := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	volume_db = AMBIENT_VOLUME_DB
	finished.connect(_on_finished)
	_race_player.volume_db = RACE_VOLUME_DB
	add_child(_race_player)
	if not DirAccess.dir_exists_absolute(SOURCE_MUSIC):
		_music_directory = PLAYER_MUSIC
	if DisplayServer.get_name() != "headless":
		_play_next()


func play_race_cue(cue: RaceCue) -> void:
	var path := _music_directory.path_join(RACE_TRACKS[cue])
	if not FileAccess.file_exists(path):
		resume_ambient()
		return
	var audio := AudioStreamMP3.load_from_file(path)
	if audio == null:
		resume_ambient()
		return
	_using_race_cue = true
	stream_paused = true
	audio.loop = cue == RaceCue.ENTRY or cue == RaceCue.RUN
	_race_player.stream = audio
	_race_player.play(START_OFFSET if cue == RaceCue.START else 0.0)


func resume_ambient() -> void:
	if not _using_race_cue:
		return
	_using_race_cue = false
	_race_player.stop()
	_race_player.stream = null
	stream_paused = false
	if not has_stream_playback() and DisplayServer.get_name() != "headless":
		_play_next()


func _on_finished() -> void:
	if not _using_race_cue:
		_play_next()


func _play_next() -> void:
	if _remaining.is_empty() and DirAccess.dir_exists_absolute(_music_directory):
		_collect(_music_directory)
	while not _remaining.is_empty():
		var index := _random.randi_range(0, _remaining.size() - 1)
		if _remaining.size() > 1 and _remaining[index] == _last_track:
			index = (index + 1) % _remaining.size()
		var source := _remaining.pop_at(index) as String
		if _play_file(source):
			return
		_skipped_tracks[source] = true


func _collect(directory: String) -> void:
	if directory == _music_directory.path_join(RACE_FOLDER) or directory == _music_directory.path_join(STINGERS_FOLDER):
		return
	for filename in DirAccess.get_files_at(directory):
		var source := directory.path_join(filename)
		var track := source.trim_prefix(_music_directory + "/")
		var tags := " " + filename.get_basename().get_slice(" -", 0).to_lower().replace("-", " ").replace("_", " ") + " "
		var short_edit := " gamesize " in tags or " game size " in tags or " short " in tags
		if filename.get_extension().to_lower() in FORMATS and not short_edit \
				and not _skipped_tracks.has(source) and not RACE_TRACKS.values().has(track):
			_remaining.append(source)
	for subdirectory in DirAccess.get_directories_at(directory):
		_collect(directory.path_join(subdirectory))


func _play_file(source: String) -> bool:
	var audio: AudioStream
	match source.get_extension().to_lower():
		"ogg":
			audio = AudioStreamOggVorbis.load_from_file(source)
		"mp3":
			audio = AudioStreamMP3.load_from_file(source)
		"wav":
			var wav := AudioStreamWAV.load_from_file(source)
			if wav != null:
				wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
			audio = wav
	if audio == null or audio.get_length() < MIN_AMBIENT_SECONDS:
		return false
	stream = audio
	_last_track = source
	play()
	return true
