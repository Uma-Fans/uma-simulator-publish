extends Node

const I18n := preload("res://game/main/i18n/i18n.gd")

# The selected server, identity and save are invalidated together.
signal changed
signal cleared

const Client := preload("res://game/main/apis/transport.gd")
const ErrorCode := Client.ErrorCode
const Local := preload("res://game/main/apis/local_server.gd")
const Login := preload("res://game/main/apis/account/SignInMessage.gd")
const Logout := preload("res://game/main/apis/account/SignOutMessage.gd")
const Venue := preload("res://game/main/career/workouts/venue_binding.gd")
const Archived := preload("res://game/main/apis/catalog/ListArchivedProfilesMessage.gd")
const Profiles := preload("res://game/main/apis/catalog/ListProfilesMessage.gd")
const Saves := preload("res://game/main/apis/career/ListCareersMessage.gd")
const Resume := preload("res://game/main/apis/career/ResumeCareerMessage.gd")
const Start := preload("res://game/main/apis/career/StartCareerMessage.gd")
const Rest := preload("res://game/main/apis/career/RestMessage.gd")
const Learn := preload("res://game/main/apis/skills/LearnSkillMessage.gd")
const Enter := preload("res://game/main/apis/race/StartRaceMessage.gd")
const Retry := preload("res://game/main/apis/race/RetryRaceMessage.gd")
const Concede := preload("res://game/main/apis/race/AcceptLossMessage.gd")
const History := preload("res://game/main/apis/race/RaceHistoryMessage.gd")
const Review := preload("res://game/main/apis/race/ReviewRaceMessage.gd")
const Invite := preload("res://game/main/apis/npc/PreviewInvitationMessage.gd")
const Begin := preload("res://game/main/apis/training/BeginTrainingMessage.gd")
const Checkpoint := preload("res://game/main/apis/training/CheckpointTrainingMessage.gd")
const Complete := preload("res://game/main/apis/training/CompleteTrainingMessage.gd")
const View := preload("res://game/main/apis/career/types/CareerView.gd")
const PathData := preload("res://game/main/apis/catalog/models/CoursePath.gd")
const GetCourse := preload("res://game/main/apis/catalog/GetCourseMessage.gd")
const CatalogIndex := preload("res://game/main/career/state/catalog_index.gd")
const Snapshot := preload("res://game/main/career/state/career_snapshot.gd")
const Activity := preload("res://game/main/apis/catalog/models/ActivityDefinition.gd")
const Sample := preload("res://game/main/apis/training/models/DrillSample.gd")
const Session := preload("res://game/main/apis/training/models/TrainingSessionView.gd")
const Attempt := preload("res://game/main/apis/race/models/RaceAttemptView.gd")
const RaceReview := preload("res://game/main/apis/race/models/RaceReview.gd")
const Save := preload("res://game/main/apis/career/models/CareerSummary.gd")

enum SaveListState { UNLOADED, LOADING, READY, EMPTY, FAILED }

var client := Client.new()
var local := Local.new()
var available: CatalogIndex
var snapshot: Snapshot
# The book can still review a finished save. Only an ongoing career owns the campus.
var campus_snapshot: Snapshot:
	get:
		if not snapshot or snapshot.view.status in ["Ended", "Champion"]:
			return null
		return snapshot
var catalog: CatalogIndex:
	get: return snapshot.catalog if snapshot else available
var save_state := SaveListState.UNLOADED
var slots: Array[Save] = []
var records: Array[RaceReview] = []
var destination := "":
	get:
		return I18n.t("career.pages.local") if destination == "career.pages.local" else destination
var mismatch := ""
var last_error := ""
var last_code := ""
var save_root := "user://career"
var _origin := ""
var _episode := 0


func _ready() -> void:
	add_child(client)
	add_child(local)
	client.rejected.connect(report_error)


func problem_message() -> String:
	if last_error.is_empty():
		return I18n.t("career.reconnect")
	if last_error == "career.training.mismatch":
		var label := I18n.t(mismatch) if mismatch.begins_with("career.") else I18n.landmark(mismatch)
		return I18n.t(last_error, [label])
	return I18n.problem(last_code, last_error)


func unauthorized() -> bool:
	return last_code == ErrorCode.label(ErrorCode.Value.UNAUTHORIZED)


func report_error(code: ErrorCode.Value, detail: String) -> void:
	if code == ErrorCode.Value.UNAUTHORIZED and not client.token.is_empty():
		clear_destination()
	last_error = detail
	last_code = ErrorCode.label(code)


func hosted() -> bool:
	return client.origin.begins_with("https://") and not client.token.is_empty()


func sign_out() -> bool:
	var generation := _episode
	var confirmed := true
	if hosted():
		var reply := await Logout.new().send(client)
		confirmed = (reply != null and reply.signedOut) or unauthorized()
	if generation == _episode:
		clear_destination()
		if not confirmed:
			report_error(ErrorCode.Value.UNAVAILABLE, "career.server.signout")
	return confirmed


func clear_destination() -> void:
	_episode += 1
	client.select_server("")
	_origin = ""
	destination = ""
	available = null
	snapshot = null
	save_state = SaveListState.UNLOADED
	slots = []
	records = []
	last_error = ""
	last_code = ""
	cleared.emit()


static func valid_server(url: String) -> bool:
	var valid := RegEx.new()
	valid.compile("^https://[a-zA-Z0-9.-]+(:[0-9]{1,5})?/?$")
	return valid.search(url) != null


func connect_local() -> bool:
	clear_destination()
	var login: Variant = await local.sign_in(client, save_root)
	if not login:
		last_error = local.last_error
		return false
	return await _catalog(login, "career.pages.local")


func connect_remote(url: String, account: String, secret: String, register: bool) -> bool:
	url = url.strip_edges().trim_suffix("/")
	if not valid_server(url):
		last_error = "career.server.https"
		return false
	clear_destination()
	client.select_server(url)
	if not await client.compatible(false):
		return false
	var login := await Login.new(account, secret, register).send(client)
	if not login:
		return false
	if login.local or login.protocol != Client.PROTOCOL:
		last_error = "career.server.hosted"
		client.select_server("")
		return false
	client.use_session(login)
	return await _catalog(login, login.name + "  ·  " + url.trim_prefix("https://"))


func _catalog(login: Login.Response, title: String) -> bool:
	var generation := _episode
	var info := await Profiles.new().send(client)
	if not info or generation != _episode:
		return false
	if info.version != login.catalogVersion:
		last_error = "career.server.catalog_changed"
		return false
	var index := CatalogIndex.new(info)
	if not index.valid():
		report_error(ErrorCode.Value.INCOMPATIBLE, "career.server.catalog_incomplete")
		return false
	available = index
	_origin = client.origin
	destination = title
	return await list_saves()


func list_saves() -> bool:
	if not available or save_state == SaveListState.LOADING:
		return false
	var generation := _episode
	save_state = SaveListState.LOADING
	var found := await Saves.new().send(client)
	if generation != _episode:
		return false
	if not found:
		save_state = SaveListState.FAILED
		return false
	slots = found.typed().careers
	save_state = SaveListState.EMPTY if slots.is_empty() else SaveListState.READY
	return true


func start(profile_id: int) -> bool:
	var generation := _episode
	return await _select(await Start.new(profile_id, client.request_id()).send(client), generation)


func resume(id: String) -> bool:
	var generation := _episode
	return await _select(await Resume.new(id).send(client), generation)


func _select(saved: View, generation: int) -> bool:
	if not saved or generation != _episode or client.origin != _origin or not available:
		return false
	var selected := catalog
	if selected.info.version != saved.catalogVersion:
		selected = available
		if selected.info.version != saved.catalogVersion:
			var info := await Archived.new(saved.catalogVersion).send(client)
			if not info or generation != _episode or client.origin != _origin:
				return false
			selected = CatalogIndex.new(info)
	var next := Snapshot.new(saved, selected)
	if not selected.valid() or not next.valid():
		report_error(ErrorCode.Value.INCOMPATIBLE, "career.server.catalog_mismatch")
		return false
	if not snapshot or snapshot.view.careerId != next.view.careerId:
		records = []
	snapshot = next
	changed.emit()
	return true


func rest() -> bool:
	var result := await Rest.new(snapshot.view.careerId, snapshot.view.revision, client.request_id()).send(client)
	return result != null and await resume(snapshot.view.careerId)


func learn(id: int) -> bool:
	var result := await Learn.new(snapshot.view.careerId, snapshot.view.revision, client.request_id(), id).send(client)
	return result != null and await resume(snapshot.view.careerId)


func invitation(partner: int, activity: Activity) -> Invite.Response:
	return await Invite.new(snapshot.view.careerId, partner, activity.kind, activity.facility).send(client)


func begin_activity(activity: Activity, mode: String, partners: Array) -> bool:
	var layout_version: Variant = null
	if mode == "Manual":
		layout_version = Venue.CURRENT.version
	var session := await Begin.new(snapshot.view.careerId, snapshot.view.revision, client.request_id(), activity.kind,
			activity.facility, mode, partners, layout_version).send(client)
	return session != null and await resume(snapshot.view.careerId)


func confirm_checkpoint(sample: Sample) -> Session:
	var prior := snapshot
	var saved := prior.view
	var session := saved.session
	var response := await Checkpoint.new(saved.careerId, saved.revision, client.request_id(), session.id,
			session.progress, sample.to_wire()).send(client)
	if not response or snapshot != prior:
		return null
	var confirmed := response.typed()
	if confirmed.id != session.id or confirmed.revision != saved.revision + 1 \
			or confirmed.progress != session.progress + 1 or confirmed.layoutVersion != session.layoutVersion \
			or confirmed.activity != session.activity or confirmed.participants != session.participants \
			or confirmed.targets.size() != session.targets.size() or confirmed.mode != session.mode \
			or confirmed.progress > confirmed.targets.size() or confirmed.grades.size() != confirmed.progress:
		report_error(ErrorCode.Value.INCOMPATIBLE, "career.server.checkpoint")
		return null
	var next := saved.to_wire()
	next.revision = confirmed.revision
	next.session = confirmed.to_wire()
	snapshot = Snapshot.new(View.new(next), prior.catalog)
	return snapshot.view.session


func complete() -> bool:
	var result := await Complete.new(snapshot.view.careerId, snapshot.view.revision, client.request_id(), snapshot.view.session.id, []).send(client)
	return result != null and await resume(snapshot.view.careerId)


func list_history() -> bool:
	var prior := snapshot
	var result := await History.new(prior.view.careerId).send(client)
	if not result or snapshot != prior:
		return false
	var attempts := result.typed().attempts.duplicate()
	for entry in attempts:
		if not prior.valid_result(entry.result):
			report_error(ErrorCode.Value.INCOMPATIBLE, "career.server.history")
			return false
	attempts.reverse()
	attempts.make_read_only()
	records = attempts
	return true


func review(id: String) -> Attempt:
	var prior := snapshot
	var result := await Review.new(prior.view.careerId, id).send(client)
	if not result or snapshot != prior:
		return null
	var attempt := result.typed()
	if attempt.attemptId != id or not prior.valid_attempt(attempt):
		report_error(ErrorCode.Value.INCOMPATIBLE, "career.server.replay")
		return null
	return attempt


func enter(course: int, style: String) -> bool:
	var command := Enter.new(snapshot.view.careerId, snapshot.view.revision, client.request_id(), course, style)
	var result := await command.send(client)
	return result != null and await resume(snapshot.view.careerId)


func retry(style: String) -> bool:
	var result := await Retry.new(snapshot.view.careerId, snapshot.view.revision, client.request_id(), snapshot.view.race.attemptId, style).send(client)
	return result != null and await resume(snapshot.view.careerId)


func concede() -> bool:
	var result := await Concede.new(snapshot.view.careerId, snapshot.view.revision, client.request_id(), snapshot.view.race.attemptId).send(client)
	return result != null and await resume(snapshot.view.careerId)


func course_path(id: int, required := "") -> PathData:
	var index := catalog
	if not index or id not in index.courses or (not required.is_empty() and required != index.courses[id].pathVersion):
		report_error(ErrorCode.Value.INCOMPATIBLE, "career.server.course")
		return null
	var path := index.installed(id)
	if not path:
		var response := await GetCourse.new(id, index.info.version).send(client)
		if not response or index != catalog:
			return null
		path = index.accept(id, response.typed())
	if not path:
		report_error(ErrorCode.Value.INCOMPATIBLE, "career.server.course")
		return null
	return path


func goal_today() -> bool:
	return snapshot != null and snapshot.me.goal != null and snapshot.me.goal.turn == snapshot.view.turn \
			and snapshot.view.status == "Exploring"
