## Finished races, saved records and retry decisions share the same server order.
extends HBoxContainer

const I18n := preload("res://game/main/i18n/i18n.gd")
const Action := preload("res://game/main/apis/career/models/ActionResult.gd")
const Result := preload("res://game/main/apis/race/models/RaceResult.gd")
const Book := preload("res://game/main/career/book.gd")
const UI := preload("res://game/main/career/desk_ui.gd")
const Portrait := preload("res://game/main/ui/portraits/portrait.gd")
const Status := preload("res://game/main/career/components/trainee_status.gd")
const Season := preload("res://game/main/career/state/season.gd")
const CoursePreview := preload("res://game/main/career/races/course_preview.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")

var _book: Book
var _season: Season
var _buttons: Array[Button] = []
var _detail: VBoxContainer
var _preview: CoursePreview
var _current := 0


func history(book: Book) -> void:
	_book = book
	_season = book.season
	UI.expand(self, true)
	add_theme_constant_override("separation", 16)
	if _season.records.is_empty():
		var centre := CenterContainer.new()
		UI.expand(centre, true)
		add_child(centre)
		var card := UI.card(centre, UI.WHITE, 28, false, 10)
		UI.icon(card, Icons.BOOK, 84)
		UI.centered(card, I18n.t("career.races.no_races"), 24)
		UI.text(card, I18n.t("career.races.no_races_hint"), 17, UI.GREY)
		if _season.snapshot.view.status == "Exploring":
			UI.cta(card, I18n.t("career.races.entry"), book.go.bind(UI.Page.RACES), UI.Tone.ACTION, Icons.CUP)
		return
	var archive := UI.card(self, UI.WHITE, 16, false, 12)
	archive.custom_minimum_size.x = 454
	var profile := _season.snapshot.profile(_season.snapshot.view.trainee)
	var title := UI.row(archive)
	Portrait.add(title, book.portraits, profile.slug, Portrait.Framing.AVATAR, 45)
	UI.text(title, I18n.character(profile.slug), 21, UI.INK, true)
	UI.stretch(title)
	UI.tag(title, I18n.t("career.races.record_count", [_season.records.size()]))
	var list := UI.scroll(archive)
	for i in _season.records.size():
		var entry := _season.records[i]
		var result := entry.result
		var course := _season.catalog.courses[int(result.courseId)]
		var label := I18n.t("career.races.race_label", [entry.turn, I18n.venue(course.venue), course.length])
		if entry.status == "Superseded":
			label += "   ·   " + I18n.t("career.races.retried")
		if result.attemptId == book.races.record_attempt:
			_current = i
		var place: Texture2D
		var tip := UI.race_name(course)
		for j in result.order.size():
			var runner := result.order[j]
			if int(runner.runnerId) != _season.snapshot.view.trainee:
				continue
			if not runner.did_finish():
				label += "   ·   " + I18n.t("career.pages.dnf")
			else:
				tip += "   ·   %.3f s" % runner.seconds
				if j < 3:
					place = Icons.medal(j + 1)
				else:
					label += "   ·   #%d" % (j + 1)
			break
		var button := UI.button(list, label, _inspect.bind(i), UI.Tone.LIGHT, false, place, 28)
		button.tooltip_text = tip
		_buttons.append(button)
	_preview = CoursePreview.new()
	archive.add_child(_preview)
	_preview.size_flags_vertical = SIZE_FILL
	_preview.custom_minimum_size.y = 170
	UI.cta(archive, I18n.t("career.races.replay"), _replay, UI.Tone.BLUE, Icons.mark("play"))
	_detail = UI.card(self, UI.WHITE, 15, true, 8)
	_inspect(_current)
	UI.reveal(list.get_parent(), _buttons[_current])


func _inspect(index: int) -> void:
	UI.paint_button(_buttons[_current], UI.Tone.LIGHT)
	_current = index
	UI.paint_button(_buttons[index], UI.Tone.ACTIVE)
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	var entry := _season.records[index]
	_book.races.record_attempt = entry.result.attemptId
	_preview.configure(_season.catalog.courses[int(entry.result.courseId)], _season.catalog)
	_table(_detail, _season, entry.result, _book.portraits, int(entry.turn))


func _replay() -> void:
	_book.races.replay(_season.records[_current].result.attemptId)


static func finish(book: Book, parent: Control, season: Season, action: Action) -> void:
	var v := season.snapshot.view
	var result := v.latest.race
	var columns := UI.row(parent, 16)
	UI.expand(columns, true)
	var panel := UI.card(columns, UI.WHITE, 16, false, 8)
	panel.custom_minimum_size.x = 375
	var rank := int(action.position)
	var dnf := not result.order[rank - 1].did_finish()
	var title := I18n.t("career.races.not_finished") if dnf else I18n.t("career.races.finished", [rank])
	if not dnf and v.status == "Champion":
		title = I18n.t("career.races.won")
	elif not dnf and v.status == "Ended":
		title = I18n.t("career.pages.done")
	var emblem := Icons.mark("flag") if dnf else Icons.medal(rank) if rank <= 3 else Icons.CUP
	var heading := UI.heading(panel, emblem, title, 26)
	heading.alignment = BoxContainer.ALIGNMENT_CENTER
	var profile := season.snapshot.profile(v.trainee)
	Portrait.add(panel, book.portraits, profile.slug, Portrait.Framing.BUST)
	UI.centered(panel, I18n.character(profile.slug), 22)
	if not dnf:
		var clock := UI.row(panel, 7)
		clock.alignment = BoxContainer.ALIGNMENT_CENTER
		UI.icon(clock, Icons.mark("clock"), 26)
		UI.text(clock, "%.3f s" % result.order[rank - 1].seconds, 19, UI.AMBER, true)
	Status.rewards(panel, action.gains, int(action.points), int(action.energy))
	UI.cta(panel, I18n.t("career.pages.to_career"), book.go.bind(UI.Page.TODAY), UI.Tone.ACTION, Icons.HOME)
	_table(UI.card(columns, UI.WHITE, 15, true), season, result, book.portraits, int(v.latest.turn))


static func _table(parent: Node, season: Season, result: Result, portraits: Portrait.Studio, turn: int) -> void:
	var line := UI.heading(parent, Icons.mark("flag"), UI.race_name(season.catalog.courses[int(result.courseId)]), 18)
	UI.stretch(line)
	UI.tag(line, I18n.t("career.turn", [turn]))
	var columns := UI.row(parent, 9)
	UI.centered(columns, I18n.t("career.races.rank"), 14, UI.GREY).custom_minimum_size.x = 44
	UI.text(columns, I18n.t("career.races.runner"), 14, UI.GREY, true)
	UI.stretch(columns)
	UI.text(columns, I18n.t("career.races.used"), 14, UI.GREY, true)
	UI.centered(columns, I18n.t("career.races.time"), 14, UI.GREY).custom_minimum_size.x = 105
	standings(UI.scroll(parent), season, result, portraits)


static func standings(list: VBoxContainer, season: Season, result: Result, portraits: Portrait.Studio) -> void:
	list.add_theme_constant_override("separation", 5)
	for i: int in result.order.size():
		var r := result.order[i]
		var mine := int(r.runnerId) == season.snapshot.view.trainee
		var winner := i == 0 and r.did_finish()
		var fill := Color("ddf8b9") if mine else Color("fff9e1") if winner else UI.CREAM if i % 2 else UI.WHITE
		var tile := UI.card(list, fill, 5)
		tile.alignment = BoxContainer.ALIGNMENT_CENTER
		var style := UI.Style.box(fill, 12, 5)
		style.content_margin_left = 7
		style.content_margin_right = 9
		style.set_border_width_all(2 if mine else 1)
		style.border_color = UI.Style.TURF if mine else Color("efcc71") if winner else UI.EDGE
		tile.get_parent().add_theme_stylebox_override("panel", style)
		var line := UI.row(tile, 9)
		if i < 3 and r.did_finish():
			UI.icon(line, Icons.medal(i + 1), 32)
		else:
			UI.centered(line, "%02d" % (i + 1) if r.did_finish() else "–", 16, UI.GREY).custom_minimum_size.x = 32
		var profile := season.snapshot.profile(int(r.runnerId))
		Portrait.add(line, portraits, profile.slug, Portrait.Framing.AVATAR, 32)
		UI.text(line, I18n.character(profile.slug), 16, UI.GREEN if mine else UI.INK, true)
		if mine:
			UI.tag(line, I18n.t("career.races.you"), UI.WHITE, UI.GREEN)
		UI.stretch(line)
		_used(line, r.used)
		var time := UI.text(line, I18n.t("career.pages.dnf") if not r.did_finish() else "%.3f s" % r.seconds, 16, UI.INK, true)
		time.custom_minimum_size.x = 88
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.fit_rows(list.get_parent(), list, 42, 5)


static func _used(line: HBoxContainer, ids: Array[int]) -> void:
	if ids.is_empty():
		return
	var effects := UI.row(line, 3)
	effects.mouse_filter = Control.MOUSE_FILTER_STOP
	for i in mini(4, ids.size()):
		UI.icon(effects, UI.SkillIcon.texture(int(ids[i])), 30)
	if ids.size() > 4:
		UI.text(effects, "+%d" % (ids.size() - 4), 14, UI.GREY, true)
	var titles: PackedStringArray
	for id in ids:
		titles.append(I18n.skill_name(id))
	effects.tooltip_text = I18n.t("career.races.used") + "\n" + "\n".join(titles)
	effects.accessibility_name = effects.tooltip_text
