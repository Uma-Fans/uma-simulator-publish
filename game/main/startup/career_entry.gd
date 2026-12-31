## The same account, save-list and trainee pages as the in-world book.
## No HUD, controlled runner, world lighting or race assets are needed here.
extends CanvasLayer

const UI := preload("res://game/main/career/desk_ui.gd")
const Layout := preload("res://game/main/career/book_layout.gd")
const Saves := preload("res://game/main/career/pages/saves.gd")
const Roster := preload("res://game/main/career/pages/roster.gd")
const Season := preload("res://game/main/career/state/season.gd")
const Studio := preload("res://game/main/ui/portraits/portrait_studio.gd")
const WardrobePanel := preload("res://game/main/ui/wardrobe/wardrobe_panel.gd")
const I18n := preload("res://game/main/i18n/i18n.gd")
const Page := UI.Page

var screen: Control
var season: Season
var page := Page.SIGN_IN
var profile_id := 100101
var portraits: Studio
var busy := false
var _paper := Control.new()
var _body: VBoxContainer
var _problem := false
var _roster: PackedStringArray
var _selection: Roster.Selection


func setup(launcher: Control, session: Season, roster: PackedStringArray) -> void:
	screen = launcher
	season = session
	_roster = roster
	layer = 12
	_paper.theme = UI.Style.academy_theme()
	add_child(_paper)
	_paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	I18n.events.language_changed.connect(_translate)
	go(Page.SAVES if session.available else Page.SIGN_IN)


func _clear() -> void:
	for child in _paper.get_children():
		_paper.remove_child(child)
		child.queue_free()
	_body = null


func _translate() -> void:
	if not busy:
		_paper.theme = UI.Style.academy_theme()
		if not _selection:
			_draw_page(_body)


func _close_studio() -> void:
	if portraits:
		portraits.queue_free()
		portraits = null


# Keep only the player's choices while the campus loads. Dropping the
# page also releases the live portrait viewport and all thumbnail textures.
func suspend_gallery() -> void:
	if portraits:
		_selection = _body.get_child(0).selection()
		_clear()
		_close_studio()


func restore_gallery() -> void:
	if _selection:
		_draw_page()
		_body.get_child(0).restore_selection(_selection)
		_selection = null


func go(next: Page) -> void:
	if busy:
		return
	if next == Page.TODAY and season.snapshot:
		load_save(season.snapshot.view.careerId)
		return
	if next == Page.NEW and season.save_state not in [Season.SaveListState.READY, Season.SaveListState.EMPTY]:
		next = Page.SAVES
	page = next if season.available else Page.SIGN_IN
	_problem = false
	_draw_page()


func _draw_page(prior: VBoxContainer = null) -> void:
	_clear()
	if _problem or page != Page.NEW:
		_close_studio()
		_selection = null
	if _problem:
		Layout.problem(self, _paper, season, page)
		return
	_body = Layout.build(self, _paper, season, page)
	match page:
		Page.SIGN_IN:
			Saves.sign_in(self, _body, season, prior)
		Page.SAVES:
			Saves.list_saves(self, _body, season)
		Page.NEW:
			if not portraits:
				portraits = Studio.new()
				portraits.wardrobe.read_preferences()
				add_child(portraits)
			var gallery := Roster.new()
			_body.add_child(gallery)
			gallery.setup(self, page, _mount_wardrobe)
			if prior:
				gallery.restore(prior.get_child(0))


func _mount_wardrobe(parent: Control, slug: String) -> void:
	if slug not in _roster:
		return
	var label := "campus.wardrobe.only" if portraits.wardrobe.catalogue(slug).is_empty() else "career.wardrobe"
	var button := UI.button(parent, I18n.t(label), _open_wardrobe.bind(slug), UI.Tone.SOFT,
			false, UI.Style.vector(WardrobePanel.HANGER, 28), 28)
	button.name = "Wardrobe"
	button.tooltip_text = I18n.t("career.wardrobe_hint")


func _open_wardrobe(slug: String) -> void:
	if busy or get_tree().paused or not portraits:
		return
	var panel := WardrobePanel.open_gallery(self, portraits.wardrobe, slug)
	panel.applied.connect(func(key: String, _style: String) -> void: portraits.refresh(key))


func perform(command: Callable, next: Page) -> void:
	if busy:
		return
	busy = true
	season.last_code = ""
	season.last_error = ""
	_paper.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var cover := Layout.waiting(_paper, I18n.t("career.connecting" if page == Page.SIGN_IN else "career.updating"))
	var ok: bool = await command.call()
	cover.queue_free()
	_paper.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	busy = false
	if ok:
		go(next)
	else:
		problem()


func problem() -> void:
	_problem = true
	_draw_page()


func change_server() -> void:
	if season.hosted():
		perform(season.sign_out, Page.SIGN_IN)
	elif not busy:
		season.clear_destination()
		go(Page.SIGN_IN)


func choose(id: int) -> void:
	profile_id = id
	go(Page.NEW)


func load_save(id: String) -> void:
	if not busy and page == Page.SAVES and not _problem:
		screen.begin_entry(id)


func start_save() -> void:
	if not busy and page == Page.NEW and not _problem:
		screen.begin_entry("", profile_id)


func hide_book() -> void:
	if not busy:
		screen.begin_entry()
