extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")
# The launcher and the in-world book share the account pages. Referencing
# the in-world script here would pull the HUD and race sky into sign-in.
const UI := preload("res://game/main/career/desk_ui.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const Backdrop := preload("res://game/main/ui/shared/backdrop.gd")
const Season := preload("res://game/main/career/state/season.gd")
const Page := UI.Page
const TITLES := [
	"career.title", "career.saves", "career.select", "career.home",
	"career.training", "career.skills", "career.runners", "career.race_entry", "career.records", "career.results",
	"career.switch",
]
const NAV := [
	[Page.TODAY, "career.overview", Icons.HOME], [Page.TRAINING, "career.training", Icons.SHOE],
	[Page.SKILLS, "career.skills", Icons.SKILLS], [Page.RIVALS, "career.runners", Icons.RUNNERS],
	[Page.RACES, "career.races", Icons.CUP], [Page.HISTORY, "career.history", Icons.BOOK],
]


static func build(book: CanvasLayer, root: Control, season: Season, page: UI.Page) -> VBoxContainer:
	var screen := Backdrop.new()
	screen.title = I18n.t(TITLES[page])
	if page == Page.RESULT and season.snapshot.view.latest.race != null:
		screen.title = I18n.t("career.race_results")
	screen.navigation = page not in [Page.SIGN_IN, Page.SAVES, Page.NEW, Page.SWITCH]
	match page:
		Page.SIGN_IN, Page.SAVES, Page.TODAY: screen.wash = .12
		Page.SWITCH, Page.NEW, Page.SKILLS, Page.RIVALS: screen.wash = .46
	root.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var header := UI.row(screen, 11)
	header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header.offset_bottom = Backdrop.TOP - 3
	header.offset_right = -26
	header.alignment = BoxContainer.ALIGNMENT_END
	_header(book, header, season, page, screen.navigation)
	var body := UI.column(screen, 14)
	body.name = "PageContent"
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_top = Backdrop.TOP + 16
	body.offset_bottom = -18 - (Backdrop.DOCK if screen.navigation else 0)
	var dock: HBoxContainer
	if screen.navigation:
		dock = UI.row(screen, 11)
		dock.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		dock.offset_top = -Backdrop.DOCK
		dock.offset_bottom = -12
		_navigation(book, dock, season, page)
	var fit := func() -> void:
		var margin := maxf(30, floorf((screen.size.x - 1380) / 2))
		body.offset_left = margin
		body.offset_right = -margin
		if dock:
			dock.offset_left = margin
			dock.offset_right = -margin
	screen.resized.connect(fit)
	fit.call()
	return body


static func _header(book: CanvasLayer, header: HBoxContainer, season: Season, page: UI.Page, active: bool) -> void:
	if active:
		var view := season.snapshot.view
		var turn := UI.tag(header, I18n.t("career.turn", [view.turn]))
		turn.add_theme_font_size_override("font_size", 19)
		turn.get_parent().add_theme_stylebox_override("panel", UI.Style.gloss(
				Color("faffea"), Color("dcf7a4"), Color("82bb40")))
		UI.tag(header, I18n.t("career.retries", [view.retries]), UI.AMBER, Color("fff0c3"))
		UI.button(header, I18n.t("career.my_careers"), book.perform.bind(season.list_saves, Page.SAVES),
				UI.Tone.LIGHT, false, Icons.BOOK).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	elif page != Page.SWITCH:
		if not season.destination.is_empty():
			var status := UI.text(header, season.destination, 16, UI.GREY, true)
			status.clip_text = true
			# The new-career page can have both return buttons beside Settings.
			status.custom_minimum_size.x = 155 if page == Page.NEW and season.snapshot else 260
			status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			status.tooltip_text = season.destination
			status.mouse_filter = Control.MOUSE_FILTER_PASS
		if page == Page.NEW:
			UI.button(header, I18n.t("career.back_to_saves"), book.go.bind(Page.SAVES), UI.Tone.LIGHT,
					false, Icons.mark("back"), 18).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if season.snapshot:
			UI.button(header, I18n.t("career.current"), book.go.bind(Page.TODAY), UI.Tone.SOFT).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		elif page == Page.SIGN_IN:
			var start := UI.button(header, I18n.t("career.to_title"), book.screen.show_title, UI.Tone.LIGHT, false, Icons.mark("star"), 22)
			start.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			start.tooltip_text = I18n.t("career.to_title_hint")
	var options := UI.button(header, I18n.t("career.settings"), book.screen.open_settings, UI.Tone.LIGHT, false, Icons.mark("settings"), 26)
	options.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	options.tooltip_text = I18n.t("career.settings_hint")
	var close := UI.button(header, I18n.t("career.campus"), book.hide_book, UI.Tone.LIGHT, false, Icons.HOME, 28)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.tooltip_text = I18n.t("career.campus_hint")


static func _navigation(book: CanvasLayer, dock: HBoxContainer, season: Season, page: UI.Page) -> void:
	var status := season.snapshot.view.status
	for entry: Array in NAV:
		var action: Callable = book.go.bind(entry[0])
		var hint := ""
		match entry[0]:
			Page.HISTORY:
				action = book.races.history
			Page.TRAINING:
				if status == "Training":
					action = book.training.resume
					hint = I18n.t("career.resume")
				elif status != "Exploring" or season.goal_today():
					action = Callable()
					hint = I18n.t("career.training_locked")
			Page.RACES:
				if status in ["Training", "Champion", "Ended"]:
					action = Callable()
					hint = I18n.t("career.race_locked")
		var tone := UI.Tone.ACTIVE if entry[0] == page else UI.Tone.LIGHT
		var item := UI.button(dock, I18n.t(entry[1]), action, tone, true, entry[2], 47 if entry[0] == page else 42)
		item.size_flags_vertical = Control.SIZE_SHRINK_END
		item.custom_minimum_size.y = 68 if entry[0] == page else 55
		if entry[0] == page:
			var star := UI.icon(item, Icons.mark("glint"), 22)
			star.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE)
			star.offset_left = -27
			star.offset_right = -5
			star.offset_top = 2
			star.offset_bottom = 24
		item.tooltip_text = hint
		item.add_theme_font_size_override("font_size", 18)


static func waiting(root: Control, label: String) -> Control:
	var screen := ColorRect.new()
	screen.color = Color("62442f80")
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(screen)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(centre)
	var card := UI.card(centre, UI.WHITE, 22)
	UI.heading(card, UI.Icons.CREST, label)
	return screen


static func problem(book: CanvasLayer, root: Control, season: Season, page: UI.Page) -> void:
	var cover := Backdrop.new()
	cover.title = I18n.t(TITLES[page])
	cover.wash = .4
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(cover)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(centre)
	centre.offset_top = Backdrop.TOP
	var card := UI.card(centre, UI.WHITE, 26, false, 14)
	card.custom_minimum_size.x = 460
	var skill_update := page == Page.SKILLS and season.snapshot != null
	UI.heading(card, UI.Icons.SKILLS if skill_update else UI.Icons.BOOK,
			I18n.t("career.skill_update") if skill_update else I18n.t("career.update"), 24)
	var message := season.problem_message()
	if skill_update and book.requested_skills == 1:
		message = I18n.t("career.unconfirmed") + message
	elif skill_update and book.requested_skills > 1:
		message = I18n.t("career.confirmed", [book.confirmed_skills, book.requested_skills]) + message
	UI.text(card, message, 17, UI.GREY, false, true)
	if season.available and not season.unauthorized():
		# A new career may already exist if the reply was lost. Check before creating another.
		if not season.snapshot or page in [Page.SAVES, Page.NEW]:
			UI.cta(card, I18n.t("career.refresh_careers"), book.perform.bind(season.list_saves, Page.SAVES), UI.Tone.ACTION, UI.Icons.BOOK)
		else:
			var reload_save := season.resume.bind(season.snapshot.view.careerId)
			UI.cta(card, I18n.t("career.reload"), book.perform.bind(reload_save, Page.SKILLS if skill_update else Page.TODAY))
	UI.button(card, I18n.t("career.choose_save"), book.change_server, UI.Tone.SOFT)
	UI.button(card, I18n.t("career.return"), book.hide_book, UI.Tone.LIGHT, false, UI.Icons.HOME)
