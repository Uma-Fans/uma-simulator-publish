# Generated from Scala PublicApi. Run sbt generateApi from backend/.
extends RefCounted

const TICK_RATE := 15
const MAX_TICKS := 6000
const MAX_RUNNERS := 9
const DNF := -1.0
const LIVE := "live"
const REPLAY := "replay"
const SEASONS := [1, 2, 3, 4]
const CONTROLS := {
	"sequence": Vector2i(0, 2147483646),
	"pace": Vector2i(-1, 1),
	"steering": Vector2i(-1, 1),
	"effort": Vector2i(0, 1),
}


static func path(career: String, attempt: String, version: String, replay: bool, manual: bool) -> String:
	var mode := REPLAY if replay else LIVE
	var suffix := "?input=manual" if manual and not replay else ""
	return "/api/v3/%s/%s/%s/%s" % [mode, career.uri_encode(), attempt.uri_encode(), version.uri_encode()] + suffix
