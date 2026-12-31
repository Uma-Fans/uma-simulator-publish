extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")
const RaceConstants := preload("res://game/main/apis/race/RaceConstants.gd")
const Book := preload("res://game/main/career/book.gd")
const UI := preload("res://game/main/career/desk_ui.gd")
const Season := preload("res://game/main/career/state/season.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const Portrait := preload("res://game/main/ui/portraits/portrait.gd")
const CoursePreview := preload("res://game/main/career/races/course_preview.gd")
const RaceResults := preload("res://game/main/career/races/race_results.gd")
const Status := preload("res://game/main/career/components/trainee_status.gd")


static func show(book: Book, parent: Control, season: Season) -> void:
	var races := book.races
	var v := season.snapshot.view
	var locked := v.status in ["Racing", "AwaitingRetry"]
	var goal := season.goal_today()
	var c := season.catalog.courses[races.course]
	var columns := UI.row(parent, 14)
	UI.expand(columns, true)
	var form := UI.card(columns, UI.WHITE, 18, true, 10)
	var runner := UI.row(form, 13)
	var profile := season.snapshot.profile(v.trainee)
	Portrait.add(runner, book.portraits, profile.slug, Portrait.Framing.AVATAR, 63)
	var name := UI.column(runner, 0)
	UI.text(name, I18n.character(profile.slug), 22, UI.INK, true)
	var entry := I18n.t("career.races.required" if goal or locked else "career.races.optional")
	if v.status == "Racing":
		entry = I18n.t("career.races.in_progress")
	UI.text(name, entry, 16, UI.GREEN, true)
	if locked or goal:
		var required := v.race.goal if locked else season.snapshot.me.goal
		if required:
			UI.tag(form, I18n.t("career.races.required_top", [I18n.term("stage", required.stage), required.top]))
		UI.text(form, UI.race_name(c), 19, UI.INK, true, true)
		if locked:
			var conditions := [I18n.term("season", v.race.season), I18n.term("weather", v.race.weather),
					I18n.term("condition", v.race.condition)]
			UI.text(form, "  ·  ".join(conditions), 16, UI.GREY)
	else:
		UI.heading(form, Icons.mark("flag"), I18n.t("career.races.course"), 17)
		var venues := []
		var layouts := []
		var choices := []
		for layout in season.catalog.info.courses:
			if layout.venue not in venues:
				venues.append(layout.venue)
			if layout.venue == c.venue:
				layouts.append(int(layout.courseId))
				choices.append("%d m   ·   %s   ·   %s   /   %d" % [layout.length,
						I18n.term("surface", layout.surface), I18n.term("direction", layout.direction), layout.courseId])
		UI.pick(form, venues.map(I18n.venue), venues.find(c.venue), func(i: int) -> void: races.choose_venue(venues[i]))
		UI.pick(form, choices, layouts.find(races.course), func(i: int) -> void: races.choose_course(layouts[i]))
	var apt := season.snapshot.me.record.aptitudes
	var grades := UI.row(form, 10)
	UI.text(grades, I18n.t("career.races.aptitude"), 16, UI.GREY, true)
	for kind: String in [c.surface, c.distance]:
		var grade: String = apt[kind.to_lower()]
		var label := I18n.term("surface" if kind == c.surface else "distance", kind)
		UI.text(grades, label, 16, UI.INK, true)
		var badge := Control.new()
		badge.custom_minimum_size = Vector2(32, 31)
		badge.accessibility_name = label + " " + grade
		badge.draw.connect(UI.Stats.badge.bind(badge, Vector2.ZERO, grade))
		grades.add_child(badge)
	if v.status != "Racing":
		var styles := []
		for style: String in races.STYLES:
			var label := I18n.term("style", style)
			styles.append("%s    /    %s" % [label, apt[style.to_camel_case()]])
		UI.heading(form, Icons.SHOE, I18n.t("career.races.strategy"), 17)
		UI.pick(form, styles, races.strategy, func(i: int) -> void: races.strategy = i)
	Status.current_stats(form, season.snapshot.me.record)
	if v.status == "AwaitingRetry":
		UI.text(form, I18n.t("career.races.retry_cost", [v.retries]), 15, UI.AMBER, false, true)
		UI.cta(form, I18n.t("career.races.retry"), races.start.bind(true), UI.Tone.GOLD, Icons.CUP)
		if races.confirm_loss:
			UI.button(form, I18n.t("career.races.confirm_loss"), book.perform.bind(season.concede, UI.Page.RESULT), UI.Tone.WARNING)
		else:
			UI.button(form, I18n.t("career.races.accept_loss"), races.warn_loss, UI.Tone.WARNING)
	elif v.status == "Racing":
		UI.cta(form, I18n.t("career.races.resume_current"), races.resume, UI.Tone.ACTION, Icons.CUP)
	else:
		UI.cta(form, I18n.t("career.races.enter"), races.start.bind(false), UI.Tone.GOLD, Icons.CUP)
	var details := UI.card(columns, UI.WHITE, 18, true, 9)
	if v.status == "AwaitingRetry":
		UI.heading(details, Icons.CUP, I18n.t("career.races.missed"), 22)
		UI.text(details, I18n.t("career.races.missed_hint"), 15, UI.GREY, false, true)
		RaceResults.standings(UI.scroll(details), season, v.race.result, book.portraits)
	else:
		var map := CoursePreview.new()
		map.configure(c, season.catalog)
		details.add_child(map)
		UI.heading(details, Icons.mark("local"), I18n.t("career.races.controls"))
		for pair in [
			["WASD", I18n.t("career.races.movement")],
			[I18n.t("race.control.mouse"), I18n.t("career.races.steer")],
			[I18n.t("race.control.rmb_accel"), I18n.t("career.races.push")],
			[I18n.t("career.races.wheel"), I18n.t("career.races.zoom")],
			["Esc", I18n.t("career.races.pause_save")],
		]:
			var line := UI.row(details, 14)
			var key := UI.centered(line, pair[0], 14)
			key.custom_minimum_size = Vector2(85, 26)
			key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			key.add_theme_stylebox_override("normal", UI.Style.keycap())
			UI.text(line, pair[1], 16, UI.INK)
		var limit := floori(float(RaceConstants.MAX_TICKS) / RaceConstants.TICK_RATE)
		var duration := "%d:%02d" % [floori(limit / 60.0), limit % 60]
		UI.text(details, I18n.t("career.races.limit", [duration]), 16, UI.GREY, false, true)
		var tip := I18n.t("career.races.optional_hint")
		if goal or locked:
			tip = I18n.t("career.races.retry_hint", [v.retries])
		UI.text(details, tip, 15, UI.AMBER, false, true)
