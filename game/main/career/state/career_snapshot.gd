## Publish the save, trainee and versioned roster together. Checkpoint replies
## replace the snapshot, so a page never observes a half-applied revision.
extends RefCounted

const CatalogIndex := preload("res://game/main/career/state/catalog_index.gd")
const Response := preload("res://game/main/apis/career/types/CareerView.gd")
const CareerView := preload("res://game/main/apis/career/models/CareerView.gd")
const RunnerState := preload("res://game/main/apis/career/models/RunnerState.gd")
const Attempt := preload("res://game/main/apis/race/models/RaceAttemptView.gd")
const Result := preload("res://game/main/apis/race/models/RaceResult.gd")
const Action := preload("res://game/main/apis/career/models/ActionResult.gd")
const Profile := preload("res://game/main/apis/catalog/models/StartingProfile.gd")

var catalog: CatalogIndex
var view: CareerView
var runners: Dictionary[int, RunnerState] = {}
var me: RunnerState
var latest_action: Action


func _init(response: Response, selected: CatalogIndex) -> void:
	catalog = selected
	view = response.typed()
	for state in view.runners:
		runners[state.record.runnerId] = state
	runners.make_read_only()
	me = runners.get(view.trainee)
	if view.latest:
		for action in view.latest.actions:
			if action.runnerId == view.trainee:
				latest_action = action
				break


func valid() -> bool:
	if not me or runners.size() != view.runners.size() or catalog.info.version != view.catalogVersion:
		return false
	for runner in view.runners:
		if runner.record.profileId not in catalog.profiles:
			return false
		if runner.goal and runner.goal.courseId not in catalog.courses:
			return false
		if view.status == "Exploring" and runner != me and not runner.plan:
			return false
	for goal in view.goals:
		if goal.courseId not in catalog.courses:
			return false
	if view.race and not valid_attempt(view.race):
		return false
	if view.session:
		var session := view.session
		if session.revision != view.revision or session.progress != session.grades.size() \
				or session.progress > session.targets.size() or view.trainee not in session.participants:
			return false
		for id in session.participants:
			if id not in runners:
				return false
	if view.latest:
		if not latest_action or (latest_action.action == "Race") != (view.latest.race != null):
			return false
		for action in view.latest.actions:
			if action.runnerId not in runners:
				return false
		if view.latest.race and (not valid_result(view.latest.race) \
				or latest_action.position != _place(view.latest.race)):
			return false
	return true


func valid_attempt(attempt: Attempt) -> bool:
	if attempt.courseId not in catalog.courses or attempt.controlled != view.trainee \
			or catalog.courses[attempt.courseId].pathVersion != attempt.pathVersion:
		return false
	for entry in attempt.field:
		if entry.runnerId not in runners or entry.profileId != runners[entry.runnerId].record.profileId:
			return false
	return not attempt.result or (attempt.result.attemptId == attempt.attemptId \
			and attempt.result.courseId == attempt.courseId and valid_result(attempt.result))


func valid_result(result: Result) -> bool:
	if result.courseId not in catalog.courses:
		return false
	var seen: Dictionary[int, bool] = {}
	for finish in result.order:
		if finish.runnerId not in runners or seen.has(finish.runnerId):
			return false
		seen[finish.runnerId] = true
	return seen.has(view.trainee)


func _place(result: Result) -> int:
	for i in result.order.size():
		if result.order[i].runnerId == view.trainee:
			return i + 1
	return 0


func profile(id: int) -> Profile:
	return catalog.profiles[runners[id].record.profileId]
