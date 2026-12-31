## Local, unimported MP3s. Paths are relative to each library, outside the PCK.
extends RefCounted

const SOURCE := "res://design/music"
const USER := "user://music"
const MIN_SECONDS := 30.0
const DAY: Array[String] = [
	"04-bgm-dm/4-03. dm011 -Home Screen (Day).mp3",
	"04-bgm-dm/4-09. dm017 -Fun Behind the School.mp3",
	"04-bgm-dm/4-31. dm037 -URA Classes.mp3",
	"03-bgm-gm/2-16. gm010 -Wecome to Tracen Academy.mp3",
	"03-bgm-gm/2-12. gm006 -Whistling! So What.mp3",
	"03-bgm-gm/2-13. gm007 -Same-Old Shopping Street.mp3",
	"03-bgm-gm/2-14. gm008 -A Comfy Team.mp3",
	"03-bgm-gm/2-52. gm031 -Sweet Course.mp3",
	"03-bgm-gm/3-32. gm085 -Brand-New Friend.mp3",
	"02-bgm-am/1-11. am009 -Just Stretch Your Legs.mp3",
	"02-bgm-am/1-16. am014 -Dark Bay Does Her Best Again Today.mp3",
	"02-bgm-am/1-33. am029 -Carrot Cloud.mp3",
	"02-bgm-am/1-53. am046 -Sometimes I Just Want to Play Without a Care.mp3",
	"02-bgm-am/1-60. am220 -A Gathering of Shining Characters.mp3",
]
const NIGHT: Array[String] = [
	"04-bgm-dm/4-04. dm011b -Home Screen (Night).mp3",
	"02-bgm-am/1-12. am010 -Dark Bay Swaying in the Wind.mp3",
	"02-bgm-am/1-14. am012 -Under the Starry Sky.mp3",
	"02-bgm-am/1-17. am015 -Because You_re Here.mp3",
	"02-bgm-am/1-18. am016 -Feeling like the Autumn Sky.mp3",
	"02-bgm-am/1-19. am017 -Tomorrow Will Be Just Fine.mp3",
	"02-bgm-am/1-54. am047 -It_ll Be All Right.mp3",
	"02-bgm-am/1-55. am048 -Dreaming Until Now.mp3",
	"03-bgm-gm/2-19. gm013 -Always There.mp3",
	"03-bgm-gm/2-26. gm016 -It_s Okay to Make Mistakes.mp3",
	"03-bgm-gm/2-53. gm032 -The Story Will Begin.mp3",
]
const WORKOUTS: Dictionary[String, String] = {
	"Sprint": "02-bgm-am/1-05. am003 -Cleats, Powerfully and Lightly.mp3",
	"Swimming": "03-bgm-gm/2-29. gm019 -Training Camp by the Poolside.mp3",
	"Cycling": "02-bgm-am/1-30. am026 -Getting Stronger by the Day!.mp3",
	"Football": "02-bgm-am/1-41. am036#2 -A Perfect Match.mp3",
	"Study": "03-bgm-gm/2-47. gm027#1 -Notes from an Umamusume.mp3",
}
const ENTRY := "03-bgm-gm/2-04. gm002 -Paddock.mp3"
const ARC := "01-race/arc-race-bgm.mp3"
const FINISH_FIRST := "03-bgm-gm/2-60. gm037#2 -Race Results First.mp3"
const FINISH := "02-bgm-am/1-46. am041 -There Are Good Things Too.mp3"
const DNF := "03-bgm-gm/2-57. gm036#1 -Race Results Unplaced.mp3"
const FIRST := "03-bgm-gm/2-59. gm037#1 -Race Results First.mp3"
const RESULT := "03-bgm-gm/2-41. gm024 -Little by Little.mp3"
const RETRY := "03-bgm-gm/2-58. gm036#2 -Race Results Unplaced.mp3"
const CHAMPION := "03-bgm-gm/2-54. gm033 -A Bright Future with You.mp3"
const ENDED := "04-bgm-dm/4-14. dm021 -Three Years of Memories.mp3"

# The file number indexes both the recording and its last strong phrase.
const FANFARES: Dictionary[int, String] = {
	1: "01-race/8-01. 1001 cl#2 -Tokyo & Nakayama G1 Race.mp3",
	2: "01-race/8-02. 1002 cl#2 -Kyoto & Hanshin G1 Race.mp3",
	3: "01-race/8-03. 1003 cl#2 -Takarazuka Kinen Race.mp3",
	4: "01-race/8-04. 1004 cl#2 -Sapporo & Hakodate Graded Race.mp3",
	5: "01-race/8-05. 1005 cl#2 -Tokyo & Nakayama Graded Race.mp3",
	6: "01-race/8-06. 1006 cl#2 -Chukyo & Kokura Graded Race.mp3",
	7: "01-race/8-07. 1007 cl#2 -Fukushima & Niigata Graded Race.mp3",
	8: "01-race/8-08. 1008 cl#2 -Kyoto & Hanshin Graded Race.mp3",
	9: "01-race/8-09. 1009 cl#2 -Sapporo & Hakodate Open Race.mp3",
	10: "01-race/8-10. 1010 cl#2 -Tokyo & Nakayama Open Race.mp3",
	11: "01-race/8-11. 1011 cl#2 -Chukyo & Kokura Open Race.mp3",
	12: "01-race/8-12. 1012 cl#2 -Fukushima & Niigata Open Race.mp3",
	13: "01-race/8-13. 1013 cl#2 -Kyoto & Hanshin Open Race.mp3",
	14: "01-race/8-14. 1014 cl#2 -Oi Racecourse Tokyo Daishoten Fanfare.mp3",
	15: "01-race/8-15. 1015 cl#2 -Oi Racecourse Fanfare.mp3",
	17: "01-race/8-17. 2002 cl#2 -Daily Race Fanfare.mp3",
	18: "01-race/8-18. 2003 cl#2 -Legend Race Fanfare.mp3",
	23: "01-race/8-23. 3001 cl#2 -URA Finale Finals Fanfare.mp3",
	24: "01-race/8-24. 3002 cl#2 -URA Finale Fanfare.mp3",
}
# Last 10 ms block above -30 dBFS. The files include several seconds of reverb/silence.
const CADENCE: Dictionary[int, float] = {
	1: 21.63, 2: 20.71, 3: 25.23, 4: 18.19, 5: 14.81, 6: 16.80, 7: 17.58,
	8: 18.61, 9: 15.76, 10: 10.96, 11: 13.43, 12: 15.45, 13: 12.22, 14: 20.16,
	15: 17.89, 17: 21.16, 18: 15.48, 23: 16.09, 24: 18.72,
}

var last_ambient := ""
var _roots: Array[String] = []
var _day: Array[String] = []
var _night: Array[String] = []
var _recent: Array[String] = []
var _random := RandomNumberGenerator.new()


static func sidecar_directory() -> String:
	if OS.has_feature("editor"):
		return ""
	var root := OS.get_executable_path().get_base_dir()
	if OS.get_name() == "macOS":
		root = root.get_base_dir().get_base_dir().get_base_dir()
	return root.path_join("music")


func _init(source := SOURCE, user := USER, sidecar := sidecar_directory()) -> void:
	for directory: String in [source, sidecar, user]:
		if not directory.is_empty() and directory not in _roots and DirAccess.dir_exists_absolute(directory):
			_roots.append(directory)


func open(track: String, loop := false) -> AudioStreamMP3:
	for directory in _roots:
		var path := directory.path_join(track)
		if FileAccess.file_exists(path):
			var audio := AudioStreamMP3.load_from_file(path)
			if audio and audio.get_length() > 0:
				audio.loop = loop
				return audio
	return null


static func eligible(track: String, seconds: float) -> bool:
	var normalized := track.to_lower().replace("-", " ").replace("_", " ")
	return seconds >= MIN_SECONDS and normalized.get_slice("/", 0) not in ["01 race", "06 stingers"] \
			and "short" not in normalized and "gamesize" not in normalized and "game size" not in normalized


# Draw without replacement, preferring tracks outside the last four even across refills.
# Only open the candidate we need. Never scan or decode the full library at startup.
func next_ambient(minute: int) -> AudioStreamMP3:
	if _roots.is_empty():
		return null
	var night := minute < 6 * 60 or minute >= 18 * 60
	var audio := _draw(_night, NIGHT) if night else _draw(_day, DAY)
	if audio:
		return audio
	return _draw(_day, DAY) if night else _draw(_night, NIGHT)


func _draw(bag: Array[String], pool: Array[String]) -> AudioStreamMP3:
	var refill := not bag.is_empty()
	if not refill:
		bag.assign(pool)
	while not bag.is_empty():
		var choices := bag.filter(func(path: String) -> bool: return path not in _recent)
		if choices.is_empty():
			for recent in _recent:
				if recent in bag:
					choices.append(recent)
					break
		var track: String = choices[_random.randi_range(0, choices.size() - 1)]
		bag.erase(track)
		var audio := open(track)
		if audio and eligible(track, audio.get_length()):
			last_ambient = track
			_recent.erase(track)
			_recent.append(track)
			if _recent.size() > 4:
				_recent.pop_front()
			return audio
	# Missing or short files may be the last ones in a partially installed bag.
	return _draw(bag, pool) if refill else null


static func fanfare(venue: String, metres: int, stage: String) -> int:
	if stage == "Final":
		return 23
	if stage == "Semifinal":
		return 24
	var optional := stage.is_empty()
	match venue:
		"Tokyo", "Nakayama":
			return 1 if stage == "Classic" else (10 if optional else 5)
		"Kyoto", "Hanshin":
			if stage == "Classic":
				return 3 if venue == "Hanshin" and metres == 2200 else 2
			return 13 if optional else 8
		"Sapporo", "Hakodate": return 9 if optional else 4
		"Chukyo", "Kokura": return 11 if optional else 6
		"Fukushima", "Niigata": return 12 if optional else 7
		"Ooi", "Oi": return 14 if not optional and metres == 2000 else 15
		"Longchamp": return 18
		_: return 17


static func offset(number: int, seconds: float, length: float) -> float:
	return clampf(CADENCE[number] - seconds, 0.0, maxf(0.0, length - seconds))
