extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")
const Action := preload("res://game/main/apis/career/models/ActionResult.gd")
const GoalProgress := preload("res://game/main/apis/career/models/GoalProgress.gd")
const Split := preload("res://game/main/apis/training/models/TrainingSplit.gd")
const Book := preload("res://game/main/career/book.gd")
const UI := preload("res://game/main/career/desk_ui.gd")
const Season := preload("res://game/main/career/state/season.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const Portrait := preload("res://game/main/ui/portraits/portrait.gd")
const RaceResults := preload("res://game/main/career/races/race_results.gd")
const CoursePreview := preload("res://game/main/career/races/course_preview.gd")
const Status := preload("res://game/main/career/components/trainee_status.gd")


static func show(book: Book, parent: Control, season: Season) -> void:
	var profile := season.snapshot.profile(season.snapshot.view.trainee)
	var columns := UI.row(parent, 18)
	UI.expand(columns, true)
	var runner := Control.new()
	runner.custom_minimum_size.x = 350
	columns.add_child(runner)
	var portrait := Portrait.add(runner, book.portraits, profile.slug, Portrait.Framing.CUTOUT)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.offset_bottom = 18
	var ticket := UI.card(runner, UI.WHITE, 10)
	var tag: PanelContainer = ticket.get_parent()
	tag.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	tag.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tag.add_theme_stylebox_override("panel", UI.Style.gloss(Color("fffefb"), Color("fff4d9"), Color("e68f28")))
	tag.draw.connect(_name_trim.bind(tag))
	var who := UI.row(ticket, 7)
	who.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.icon(who, Icons.CREST, 38)
	UI.centered(who, I18n.character(profile.slug), 22)
	if not UI.profile_variant_label(profile.slug).is_empty():
		UI.centered(ticket, UI.profile_variant_label(profile.slug), 14, UI.GREY)
	var overview := UI.column(columns, 14)
	UI.expand(overview, true)
	var info := UI.card(overview, UI.WHITE, 16, false, 10)
	Status.show(info, season.snapshot.me.record)
	UI.stats(info, season.snapshot.me.record.stats, profile.growth)
	var schedule := UI.row(overview, 14)
	UI.expand(schedule, true)
	_goal(book, UI.card(schedule, UI.WHITE, 18, true, 8), season)
	_calendar(book, UI.card(schedule, UI.WHITE, 18, true, 9), season)


static func _name_trim(tag: PanelContainer) -> void:
	for side in [0, 1]:
		var x := tag.size.x if side else 0.0
		var step := -1.0 if side else 1.0
		for i in 2:
			var a := Vector2(x + step * (12 + 8 * i), tag.size.y - 11)
			var b := Vector2(x + step * (24 + 8 * i), 8)
			tag.draw_line(a, b, UI.Style.PINK if i == 0 else UI.Style.GOLD, 5, true)


static func _goal(book: Book, plan: VBoxContainer, season: Season) -> void:
	var v := season.snapshot.view
	if v.status in ["Champion", "Ended"]:
		UI.icon(plan, Icons.CUP, 82)
		UI.centered(plan, I18n.t("career.pages.champion") if v.status == "Champion" else I18n.t("career.pages.done"), 27, UI.AMBER)
		UI.text(plan, I18n.t("career.pages.done_hint"), 16, UI.GREY, false, true)
		UI.stretch(plan)
		UI.cta(plan, I18n.t("career.pages.race_history"), book.races.history, UI.Tone.ACTION, Icons.BOOK)
		return
	if season.snapshot.me.goal == null:
		return
	var g := season.snapshot.me.goal
	var c := season.catalog.courses[int(g.courseId)]
	var heading := UI.heading(plan, Icons.CUP, I18n.t("career.pages.next"), 21)
	UI.stretch(heading)
	var turns := int(g.turn) - v.turn
	var remaining := I18n.t("career.pages.today")
	if turns > 0:
		remaining = I18n.t("career.pages.turn_left" if turns == 1 else "career.pages.turns_left", [turns])
	UI.tag(heading, remaining,
			UI.Style.BERRY if turns <= 1 else UI.AMBER, Color("ffe1ee") if turns <= 1 else Color("fff2bc"))
	var race := UI.card(plan, UI.CREAM, 12, false, 4)
	var title := UI.row(race)
	UI.text(title, I18n.term("stage", g.stage), 23, UI.INK, true)
	UI.stretch(title)
	UI.tag(title, I18n.t("career.turn", [g.turn]), UI.AMBER, Color("fff2bc"))
	UI.text(race, UI.race_name(c), 16, UI.GREY, false, true)
	UI.text(race, I18n.t("career.pages.win") if int(g.top) == 1 else I18n.t("career.pages.finish_top", [g.top]), 19, UI.AMBER, true)
	# On taller windows there is room for a map between the goal and its actions.
	var route := CoursePreview.new()
	route.configure(c, season.catalog, true)
	plan.add_child(route)
	match v.status:
		"Training":
			var session := v.session
			var detail := I18n.term("mode", session.mode)
			if session.mode == "Manual":
				detail = I18n.t("career.pages.saved", [session.progress, session.targets.size()])
			UI.centered(plan, I18n.term("activity", session.activity) + "   /   " + detail, 16, UI.GREEN)
			UI.cta(plan, I18n.t("career.pages.resume_workout"), book.training.resume, UI.Tone.ACTION, Icons.SPORTS[session.activity])
		"Racing":
			UI.cta(plan, I18n.t("career.pages.resume_race"), book.races.resume, UI.Tone.ACTION, Icons.mark("flag"))
		"AwaitingRetry":
			UI.cta(plan, I18n.t("career.pages.decide_retry"), book.go.bind(UI.Page.RACES), UI.Tone.GOLD, Icons.CUP)
		"Exploring":
			if season.goal_today():
				UI.cta(plan, I18n.t("career.pages.required_race"), book.go.bind(UI.Page.RACES), UI.Tone.GOLD, Icons.CUP)
			else:
				UI.cta(plan, I18n.t("career.pages.together"), book.go.bind(UI.Page.TRAINING), UI.Tone.ACTION, Icons.SHOE)
				UI.button(plan, I18n.t("career.pages.rest"), book.perform.bind(season.rest, UI.Page.RESULT),
						UI.Tone.LIGHT, false, Icons.mark("heart"))


static func _calendar(book: Book, calendar: VBoxContainer, season: Season) -> void:
	UI.heading(calendar, Icons.BOOK, I18n.t("career.pages.calendar"), 21)
	var v := season.snapshot.view
	for g in v.goals:
		var found := season.snapshot.me.record.goals.filter(func(done: GoalProgress) -> bool: return done.goal.turn == g.turn)
		var next: bool = season.snapshot.me.goal != null and g.turn == season.snapshot.me.goal.turn
		var course := season.catalog.courses[int(g.courseId)]
		var entry := PanelContainer.new()
		var band := UI.Style.box(UI.PALE if next else UI.CREAM, 12)
		band.content_margin_left = 8
		band.content_margin_right = 8
		entry.add_theme_stylebox_override("panel", band)
		entry.size_flags_vertical = Control.SIZE_EXPAND_FILL
		calendar.add_child(entry)
		var race := UI.row(entry, 9)
		UI.tag(race, "%02d" % g.turn, UI.WHITE if next else UI.GREY, UI.GREEN if next else UI.Style.BISCUIT)
		UI.text(race, I18n.term("stage", g.stage), 16, UI.GREEN if next else UI.INK, true)
		UI.stretch(race)
		UI.text(race, "%d m" % course.length, 15, UI.GREY)
		if found.is_empty():
			var target := I18n.t("career.pages.top", [g.top]) if g.top > 1 else I18n.t("career.pages.first_place")
			UI.tag(race, target, UI.GREEN, UI.WHITE if next else UI.PALE)
		else:
			var progress: GoalProgress = found[0]
			var place := progress.position
			var dnf := v.latest != null and v.latest.race != null and v.latest.race.attemptId == progress.attemptId \
					and not v.latest.race.order[season.snapshot.latest_action.position - 1].did_finish()
			var qualified := not dnf and place <= g.top
			UI.tag(race, I18n.t("career.pages.dnf") if dnf else "#%d" % place, UI.GREEN if qualified else UI.AMBER, UI.CREAM)
	if v.latest != null:
		UI.button(calendar, I18n.t("career.pages.last"), book.go.bind(UI.Page.RESULT), UI.Tone.SOFT)


static func result(book: Book, parent: Control, season: Season) -> void:
	var v := season.snapshot.view
	var last := v.latest
	var action := season.snapshot.latest_action
	if last.race != null:
		RaceResults.finish(book, parent, season, action)
		return
	var headline := UI.card(parent, UI.WHITE, 15, false, 7)
	var banner := UI.row(headline, 14)
	Portrait.add(banner, book.portraits, season.snapshot.profile(v.trainee).slug, Portrait.Framing.AVATAR, 75)
	var report := UI.column(banner, 4)
	UI.expand(report)
	var row := UI.row(report)
	var title := I18n.t("career.pages.rested")
	if action.action == "Train":
		title = I18n.t("career.pages.finished_activity" if action.success else "career.pages.fatigued", [I18n.term("activity", action.activity)])
	UI.text(row, title, 24, UI.INK, true)
	UI.stretch(row)
	var partners: Array[int] = []
	if last.workout != null:
		partners = last.workout.partners
		var score := roundi(100 * float(last.workout.score))
		UI.tag(row, "%s   %d%%" % [I18n.term("mode", last.workout.mode), score], UI.AMBER, Color("fff1c7"))
	UI.tag(row, I18n.t("career.pages.settled", [last.turn]))
	Status.rewards(report, action.gains, int(action.points), int(action.energy))
	if not action.hints.is_empty():
		var hints := UI.row(headline, 9)
		UI.tag(hints, I18n.t("career.pages.new_hints"), UI.AMBER, Color("fff1c7"))
		for skill in action.hints:
			UI.icon(hints, UI.SkillIcon.texture(int(skill)), 32)
			UI.text(hints, I18n.skill_name(skill), 15, UI.INK, true, true)
	if last.workout != null and last.workout.splits != null:
		_splits(parent,last.workout.splits)
	var list := UI.scroll(UI.card(parent, UI.CREAM, 9, true))
	var did_finish: Dictionary[int, bool] = {}
	for event in last.otherEvents:
		for runner in event.order:
			did_finish[runner.runnerId] = runner.did_finish()
	var others := last.actions
	var team := func(a: Action) -> bool: return int(a.runnerId) in partners
	var campus := func(a: Action) -> bool: return int(a.runnerId) != v.trainee and not team.call(a)
	for summary: Action in others.filter(team) + others.filter(campus):
		var id := int(summary.runnerId)
		var joined := id in partners
		var line := UI.row(UI.card(list, UI.PALE if joined else UI.WHITE, 7))
		Portrait.add(line, book.portraits, season.snapshot.profile(id).slug, Portrait.Framing.AVATAR, 38)
		UI.text(line,I18n.character(season.snapshot.profile(id).slug),16,UI.INK,true)
		if joined:
			UI.tag(line,I18n.t("career.pages.partner", [season.snapshot.runners[id].friendship]))
		UI.stretch(line)
		var activity := I18n.term("activity", summary.activity) if summary.action == "Train" else I18n.term("action", summary.action)
		if not summary.success and summary.action == "Train":
			activity = I18n.t("career.pages.fatigued", [activity])
		UI.text(line,activity + ("   ·   " + UI.gains(summary.gains) if summary.success else ""),15,UI.GREY)
		if summary.action == "Race":
			UI.tag(line, "#%d" % summary.position if did_finish.get(id, true) else I18n.t("career.pages.dnf"))
		else:
			UI.tag(line, I18n.t("career.pages.gain", [summary.points]))
	UI.fit_rows(list.get_parent(), list, 52, 8)
	var back := UI.cta(parent, I18n.t("career.pages.to_career"), book.go.bind(UI.Page.TODAY), UI.Tone.ACTION, Icons.HOME)
	back.custom_minimum_size.x = 360
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER


static func _splits(parent: Control, entries: Array[Split]) -> void:
	var row := UI.row(parent,8)
	for i in entries.size():
		var split := entries[i]
		var grade := float(split.grade)
		var card := UI.card(row,UI.WHITE,11,true,4)
		var header := UI.row(card,4)
		UI.text(header,"#%d" % (i+1),14,UI.GREY,true)
		UI.stretch(header)
		UI.text(header,"%d%%" % roundi(100*grade),15,UI.GREEN if grade >= .5 else UI.AMBER,true)
		var caption := I18n.t("career.pages.prior")
		if split.elapsedMs != null:
			var timing := "%.2f s" % (float(split.elapsedMs)/1000)
			match split.action:
				"Run": caption = I18n.t("career.pages.run") + timing
				"Hurdle": caption = I18n.t("career.pages.hurdle") + timing
				"Ride","Swim": caption = timing
				"Shoot":
					caption = I18n.t("career.pages.goal_scored" if grade > 0 else "career.pages.wide")
					if grade == 1:
						caption = I18n.t("career.pages.target")
				"Read": caption = I18n.t("career.pages.correct") if grade == 1 else I18n.t("career.pages.incorrect")
		UI.text(card,caption,14,UI.INK)
