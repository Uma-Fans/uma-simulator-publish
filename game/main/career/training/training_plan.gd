## A training selection and its invitations survive closing the book this turn.
## Only the server can accept an invitation or reserve a session.
extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")
const Activity := preload("res://game/main/apis/catalog/models/ActivityDefinition.gd")
const Book := preload("res://game/main/career/book.gd")
const UI := preload("res://game/main/career/desk_ui.gd")
const Player := preload("res://game/main/player/player.gd")
const Venue := preload("res://game/main/career/workouts/venue_binding.gd")
const Season := preload("res://game/main/career/state/season.gd")
const Page := UI.Page
const MAX_PARTNERS := 3

var workout := "Sprint"
var partners: Array[int] = []
var _partner := 0
var _reply_key := ""
var _reason := ""
var reply: String:
	get:
		if _reply_key.is_empty():
			return ""
		var who := I18n.character(_season.snapshot.profile(_partner).slug)
		if _reply_key == "career.training.declined":
			return I18n.t(_reply_key, [who, I18n.term("decision", _reason)])
		return I18n.t(_reply_key, [who])
var _book: Book
var _season: Season


func _init(book: Book) -> void:
	_book = book
	_season = book.season


static func activity_here(player: Player) -> String:
	var target := player.activity.target
	match target.get("kind", ""):
		"track": return "Sprint"
		"read": return "Study"
		"kick": return "Football"
		"swim": return "Swimming"
		"bike": return "Cycling"
	if player.activity.mode == Player.Mode.SWIM:
		return "Swimming"
	if player.activity.mode == Player.Mode.BIKE:
		return "Cycling"
	if player.activity.mode == Player.Mode.FURNITURE and player.activity.furniture.spot.get("kind") == "read":
		return "Study"
	return ""


func _venue_ready(kind: String, layout: Dictionary) -> bool:
	var problem := Venue.scene_problem(_book.player, kind, layout)
	if problem.is_empty():
		return true
	_season.mismatch = problem
	_season.report_error(Season.ErrorCode.Value.INCOMPATIBLE, "career.training.mismatch")
	_book.problem()
	return false


func reset_invites() -> void:
	partners = []
	_reply_key = ""


func select(kind: String) -> void:
	if kind != workout:
		reset_invites()
	workout = kind
	_book.go(Page.TRAINING)


func join_partner(kind: String, id: int) -> void:
	workout = kind
	partners = [id]
	_partner = id
	_reply_key = "career.training.already"
	_book.go(Page.TRAINING)


func invite(id: int, activity: Activity) -> void:
	if _book.state != Book.State.OPEN:
		return
	if id in partners:
		partners.erase(id)
		_reply_key = ""
	else:
		_book.lock("career.training.inviting")
		var decision := await _season.invitation(id, activity)
		if not _book.unlock(decision != null):
			return
		_partner = id
		if decision.accepted:
			partners.append(id)
			_reply_key = "career.training.accepted"
		else:
			_reason = decision.reason
			_reply_key = "career.training.declined"
	_book.go(Page.TRAINING)


func begin_activity(activity: Activity, mode: String) -> void:
	if _book.state != Book.State.OPEN:
		return
	if mode == "Manual" and not _venue_ready(activity.kind, Venue.CURRENT):
		return
	_book.lock("career.training.reserving")
	if _book.unlock(await _season.begin_activity(activity, mode, partners)):
		resume()


func resume() -> void:
	var s := _season.snapshot.view.session
	if s.mode == "Automatic" or int(s.progress) == s.targets.size():
		_book.perform(_season.complete, Page.RESULT)
	elif _venue_ready(s.activity, Venue.for_session(s)):
		_book.start_workout()
