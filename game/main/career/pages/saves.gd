extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")
const UI := preload("res://game/main/career/desk_ui.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const Portrait := preload("res://game/main/ui/portraits/portrait.gd")
const Welcome := preload("res://game/main/career/pages/welcome.gd")
const Season := preload("res://game/main/career/state/season.gd")
const Profile := preload("res://game/main/apis/catalog/models/StartingProfile.gd")
const SaveListState := Season.SaveListState
const SIGN_IN_FILE := "hosted.json"


static func sign_in(book: CanvasLayer, parent: Control, season: Season, prior: Control = null, slug := "") -> void:
	var columns := UI.row(parent, 16)
	UI.expand(columns, true)
	var welcome := Welcome.new()
	columns.add_child(welcome)
	UI.expand(welcome, true)
	welcome.setup(slug, book.portraits)
	var panel := UI.card(columns, UI.WHITE, 25, false, 9)
	panel.get_parent().size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.custom_minimum_size.x = 418
	UI.heading(panel, Icons.mark("local"), I18n.t("career.pages.local"), 24)
	UI.text(panel, I18n.t("career.pages.local_hint"), 16, UI.GREY)
	UI.cta(panel, I18n.t("career.pages.open_local"), book.perform.bind(season.connect_local, UI.Page.SAVES),
			UI.Tone.ACTION, Icons.mark("play"))
	var divider := ColorRect.new()
	divider.custom_minimum_size.y = 2
	divider.color = UI.EDGE
	panel.add_child(divider)
	UI.heading(panel, Icons.mark("cloud"), I18n.t("career.pages.hosted"), 22)
	UI.text(panel, I18n.t("career.pages.hosted_hint"), 16, UI.GREY)
	var address := UI.edit(panel, I18n.t("career.pages.server_url"))
	var account := UI.edit(panel, I18n.t("career.pages.account"))
	var password := UI.edit(panel, I18n.t("career.pages.password"), true)
	var remember := _remember_choice(panel, season.save_root.path_join(SIGN_IN_FILE), address, account)
	if prior:
		var fields := prior.find_children("*", "LineEdit", true, false)
		for field: LineEdit in [address, account, password]:
			var source: LineEdit = fields.pop_front()
			field.text = source.text
			field.caret_column = source.caret_column
		var choice: CheckBox = prior.find_children("*", "CheckBox", true, false)[0]
		remember.set_pressed_no_signal(choice.button_pressed)
	var submit := func(register: bool) -> void:
		var action := _connect.bind(season, address.text, account.text, password.text,
				register, remember.button_pressed)
		remember.disabled = true
		password.clear()
		book.perform(action, UI.Page.SAVES)
	var options := UI.row(panel)
	UI.button(options, I18n.t("career.pages.register"), submit.bind(true), UI.Tone.LIGHT, true)
	UI.button(options, I18n.t("career.pages.login"), submit.bind(false), UI.Tone.SOFT, true)
	password.text_submitted.connect(func(_value: String) -> void: submit.call(false))
	UI.text(panel, I18n.t("career.pages.account_hint"),
			14, UI.GREY, false, true)


static func _remember_choice(panel: Control, path: String, address: LineEdit, account: LineEdit) -> CheckBox:
	var choice := CheckBox.new()
	choice.text = I18n.t("career.pages.remember")
	choice.tooltip_text = I18n.t("career.pages.remember_hint")
	choice.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	choice.add_theme_font_override("font", UI.Style.font())
	choice.add_theme_font_size_override("font_size", 16)
	choice.add_theme_stylebox_override("focus", UI.Style.focus())
	choice.add_theme_constant_override("h_separation", 8)
	for state in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		choice.add_theme_color_override(state, UI.INK)
	var box := '<rect x="5" y="5" width="54" height="54" rx="12" stroke-width="6" stroke="#%s" fill="%s"/>'
	var tick := '<path d="M17 32L28 43L48 21" fill="none" stroke="white" stroke-width="8" stroke-linecap="round" stroke-linejoin="round"/>'
	var green := UI.GREEN.to_html(false)
	choice.add_theme_icon_override("unchecked", UI.Style.vector(box % [UI.GREY.to_html(false), "none"], 20, 1))
	choice.add_theme_icon_override("checked", UI.Style.vector(box % [green, "#" + green] + tick, 20, 1))
	panel.add_child(choice)
	if FileAccess.file_exists(path):
		var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if saved is Dictionary and saved.get("server") is String and saved.get("account") is String \
				and saved.server.length() <= address.max_length and Season.valid_server(saved.server) \
				and not saved.account.strip_edges().is_empty() and saved.account.length() <= account.max_length:
			address.text = saved.server
			account.text = saved.account
			choice.button_pressed = true
	choice.toggled.connect(func(enabled: bool) -> void:
		if not enabled and FileAccess.file_exists(path):
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(path)) != OK:
				choice.set_pressed_no_signal(true)
				push_warning("Could not forget the saved server and account name."))
	return choice


static func _connect(season: Season, url: String, name: String, secret: String,
		register: bool, remember: bool) -> bool:
	if not await season.connect_remote(url, name, secret, register):
		return false
	if remember:
		var folder := ProjectSettings.globalize_path(season.save_root)
		DirAccess.make_dir_recursive_absolute(folder)
		var file := FileAccess.open(folder.path_join(SIGN_IN_FILE), FileAccess.WRITE)
		if file:
			file.store_string(JSON.stringify({"server": season.client.origin, "account": name.strip_edges()}))
		else:
			push_warning("Could not remember the server and account name on this device.")
	return true


static func list_saves(book: CanvasLayer, parent: Control, season: Season) -> void:
	var top := UI.row(parent)
	if season.save_state == SaveListState.READY:
		UI.cta(top, I18n.t("career.pages.new"), book.go.bind(UI.Page.NEW), UI.Tone.ACTION, Icons.mark("plus"))
	UI.stretch(top)
	UI.button(top, I18n.t("career.pages.refresh"), book.perform.bind(season.list_saves, UI.Page.SAVES))
	UI.button(top, I18n.t("career.pages.logout") if season.hosted() else I18n.t("career.pages.switch_server"), book.change_server)
	match season.save_state:
		SaveListState.UNLOADED:
			UI.centered(parent, I18n.t("career.pages.unloaded"), 20)
			return
		SaveListState.LOADING:
			UI.centered(parent, I18n.t("career.pages.loading"), 20)
			return
		SaveListState.FAILED:
			UI.centered(parent, I18n.t("career.pages.failed"), 20, UI.AMBER)
			return
		SaveListState.READY:
			_saved_careers(book, parent, season)
			return
		SaveListState.EMPTY:
			_first_career(book, parent, season)


static func _first_career(book: CanvasLayer, parent: Control, season: Season) -> void:
	var centre := CenterContainer.new()
	UI.expand(centre, true)
	parent.add_child(centre)
	var card := UI.card(centre, UI.WHITE, 28, false, 12)
	card.custom_minimum_size.x = 460
	UI.icon(card, Icons.RUNNERS, 92)
	UI.centered(card, I18n.t("career.pages.first"), 27)
	UI.centered(card, I18n.t("career.pages.first_hint", [season.available.profiles.size()]),
		16, UI.GREY, false)
	UI.cta(card, I18n.t("career.pages.new"), book.go.bind(UI.Page.NEW), UI.Tone.ACTION, Icons.mark("plus"))


static func _saved_careers(book: CanvasLayer, parent: Control, season: Season) -> void:
	var list := UI.scroll(parent)
	list.add_theme_constant_override("separation", 12)
	for save in season.slots:
		var current: bool = season.snapshot != null and save.careerId == season.snapshot.view.careerId
		var tile := UI.card(list, UI.PALE if current else UI.WHITE, 15)
		var ticket: PanelContainer = tile.get_parent()
		var style := UI.Style.surface(UI.PALE if current else UI.WHITE, 18, 15)
		style.border_color = UI.Style.LIME if current else UI.EDGE
		style.content_margin_left = 24
		ticket.add_theme_stylebox_override("panel", style)
		ticket.draw.connect(_ticket.bind(ticket, current))
		var strip := UI.row(tile, 14)
		var profile: Profile = season.available.profiles.get(save.profileId)
		if profile and book.portraits:
			Portrait.add(strip, book.portraits, profile.slug, Portrait.Framing.AVATAR, 76)
		else:
			UI.icon(strip, Icons.BOOK, 64)
		var who := UI.column(strip, 5)
		UI.expand(who)
		UI.text(who, UI.profile_name(profile) if profile else I18n.t("career.pages.archived"), 21, UI.INK, true)
		var identity := UI.row(who, 10)
		UI.tag(identity, I18n.t("career.turn", [save.turn]), UI.WHITE, UI.GREEN)
		UI.text(identity, I18n.t("career.pages.save", [String(save.careerId).left(8)]), 15, UI.GREY)
		if current:
			var active := UI.row(strip, 3)
			UI.icon(active, Icons.mark("check"), 25)
			UI.text(active, I18n.t("career.pages.active"), 16, UI.GREEN, true)
		UI.tag(strip, I18n.term("status", save.status), UI.AMBER, Color("fff0cb"))
		var open := UI.button(strip, I18n.t("career.pages.open"), book.load_save.bind(save.careerId), UI.Tone.ACTION, false, Icons.mark("play"))
		open.custom_minimum_size = Vector2(154, 50)
		open.size_flags_vertical = Control.SIZE_SHRINK_CENTER


static func _ticket(tile: Control, current: bool) -> void:
	var tint := UI.Style.LIME if current else UI.Style.GOLD
	tile.draw_style_box(UI.Style.box(tint, 5), Rect2(8, 14, 8, tile.size.y - 28))
	for i in 6:
		var a := Vector2(106 + i * 18, 4)
		tile.draw_line(a, a + Vector2(-56, tile.size.y - 9), Color(tint, .09), 9, true)
	tile.draw_dashed_line(Vector2(tile.size.x - 177, 10), Vector2(tile.size.x - 177, tile.size.y - 10),
			tint.lerp(UI.EDGE, .53), 2, 6)
