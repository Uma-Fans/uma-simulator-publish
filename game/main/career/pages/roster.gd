extends HBoxContainer

const I18n := preload("res://game/main/i18n/i18n.gd")

## Free-roam, starting profiles and career runners share the gallery.
## Their identifiers and confirmation actions stay separate.
const Stats := preload("res://game/main/apis/catalog/models/Stats.gd")
const Profile := preload("res://game/main/apis/catalog/models/StartingProfile.gd")
const Runner := preload("res://game/main/apis/career/models/RunnerState.gd")
const UI := preload("res://game/main/career/desk_ui.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Portrait := preload("res://game/main/ui/portraits/portrait.gd")
const Meter := preload("res://game/main/ui/shared/meter.gd")
const Roster := preload("res://game/main/player/character_roster.gd")
const Season := preload("res://game/main/career/state/season.gd")
const Page := UI.Page

class Entry:
	var id: int
	var name: String
	var slug: String
	var stats: Stats

	func _init(key: int, title: String, variant: String, attributes: Stats = null) -> void:
		id = key
		name = title
		slug = variant
		stats = attributes


class Selection:
	var order: int
	var search: String
	var caret: int
	var selected: int


var _book: CanvasLayer
var _season: Season
var _mode: UI.Page
var _entries: Array[Entry] = []
var _mount_wardrobe: Callable
var _sheet: VBoxContainer
var _grid: GridContainer
var _scroll: ScrollContainer
var _count: Label
var _empty: Label
var _selected: int
var _search: LineEdit
var _order: OptionButton
var _cards: Dictionary[int, Button] = {}


func setup(book: CanvasLayer, page: UI.Page, mount_wardrobe := Callable()) -> void:
	_mount_wardrobe = mount_wardrobe
	_book = book
	_season = book.season
	_mode = page
	UI.expand(self, true)
	add_theme_constant_override("separation", 18)
	_collect()
	_sheet = UI.card(self, UI.WHITE, 16, true, 10)
	_sheet.get_parent().size_flags_stretch_ratio = .83 if page == Page.SWITCH else 1.08
	var album := UI.card(self, Color("fffcf6"), 14, true, 10)
	var top := UI.row(album, 9)
	_count = UI.tag(top, str(_entries.size()))
	var search := UI.edit(top, I18n.t("career.pages.search"))
	_search = search
	search.clear_button_enabled = true
	search.right_icon = Style.vector(UI.Icons.MARKS.search, 21, 1.0)
	search.max_length = 48
	UI.expand(search)
	search.text_changed.connect(_filter)
	var options := [I18n.t("career.pages.roster_order"), I18n.t("career.pages.name")]
	if page != Page.SWITCH:
		for key: String in UI.STATS:
			options.append(I18n.term("stat", key))
	_order = UI.pick(top, options, 0, _sort, false)
	_order.custom_minimum_size.x = 164
	_empty = UI.centered(album, I18n.t("career.pages.no_matches"), 19, UI.GREY)
	_empty.hide()
	var list := UI.scroll(album)
	_scroll = list.get_parent()
	_grid = GridContainer.new()
	_grid.columns = 6 if page == Page.SWITCH else 5
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	list.add_child(_grid)
	var group := ButtonGroup.new()
	for entry in _entries:
		_make_tile(entry, group)
	UI.fit_rows(_scroll, _grid, 101, 6)
	if not _cards.has(_selected):
		_selected = _entries[0].id
	_select(_selected)
	UI.reveal(_scroll, _cards[_selected])


func selection() -> Selection:
	var saved := Selection.new()
	saved.order = _order.selected
	saved.search = _search.text
	saved.caret = _search.caret_column
	saved.selected = _selected
	return saved


func restore(prior: HBoxContainer) -> void:
	restore_selection(prior.selection())


func restore_selection(saved: Selection) -> void:
	_order.select(saved.order)
	_sort(saved.order)
	_search.text = saved.search
	_search.caret_column = saved.caret
	_filter(saved.search)
	if _selected != saved.selected:
		_select(saved.selected)


func _collect() -> void:
	match _mode:
		Page.SWITCH:
			_selected = _book.player.selected
			for i in _book.player.roster.size():
				var slug: String = _book.player.roster[i]
				_entries.append(Entry.new(i, Roster.display_name(slug), slug))
		Page.NEW:
			_selected = _book.profile_id
			for p in _season.available.info.profiles:
				_entries.append(Entry.new(p.profileId, UI.profile_name(p), p.slug, p.stats))
			_entries.sort_custom(func(a: Entry, b: Entry) -> bool: return a.id < b.id)
		Page.RIVALS:
			_selected = _book.rival
			for id: int in _season.snapshot.runners:
				var p := _season.snapshot.profile(id)
				_entries.append(Entry.new(id, UI.profile_name(p), p.slug, _season.snapshot.runners[id].record.stats))


func _make_tile(entry: Entry, group: ButtonGroup) -> void:
	var item := Button.new()
	item.custom_minimum_size = Vector2(84, 113)
	item.tooltip_text = entry.name
	item.accessibility_name = entry.name
	item.button_group = group
	item.toggle_mode = true
	item.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "pressed", "hover_pressed"]:
		item.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	item.add_theme_stylebox_override("hover", Style.box(Style.GOLD, 15))
	item.add_theme_stylebox_override("focus", Style.focus())
	UI.expand(item)
	_grid.add_child(item)
	var first := I18n.character(entry.slug)
	var portrait := Portrait.add(item, _book.portraits, entry.slug, Portrait.Framing.TILE,
			0, first, UI.profile_variant_label(entry.slug)) as Portrait
	item.toggled.connect(func(pressed: bool) -> void: portrait.checked = pressed)
	item.pressed.connect(_select.bind(entry.id))
	_cards[entry.id] = item


func _sort(index: int) -> void:
	var compare := func(a: Entry, b: Entry) -> bool:
		if index == 1:
			return a.name.naturalnocasecmp_to(b.name) < 0
		if index >= 2:
			var stat: String = UI.STATS[index - 2]
			if a.stats[stat] != b.stats[stat]:
				return a.stats[stat] > b.stats[stat]
		return a.id < b.id
	_entries.sort_custom(compare)
	for i in _entries.size():
		_grid.move_child(_cards[_entries[i].id], i)
	_scroll.scroll_vertical = 0


func _filter(query: String) -> void:
	query = query.strip_edges()
	var count := 0
	for entry in _entries:
		var match_name: bool = query.is_empty() or entry.name.containsn(query) \
				or entry.slug.replace("-", " ").containsn(query)
		_cards[entry.id].visible = match_name
		count += int(match_name)
	_count.text = str(count)
	_empty.visible = count == 0
	_scroll.scroll_vertical = 0


func _select(id: int) -> void:
	_selected = id
	_cards[id].button_pressed = true
	for child in _sheet.get_children():
		_sheet.remove_child(child)
		child.queue_free()
	match _mode:
		Page.SWITCH:
			_free_runner(id)
		Page.NEW:
			_book.profile_id = id
			_trainee(_season.available.profiles[id])
		Page.RIVALS:
			_book.rival = id
			_runner(_season.snapshot.profile(id), _season.snapshot.runners[id])


func _free_runner(index: int) -> void:
	var slug: String = _book.player.roster[index]
	Portrait.add(_sheet, _book.portraits, slug, Portrait.Framing.FIGURE)
	UI.centered(_sheet, Roster.display_name(slug), 27)
	_selection_actions(slug, I18n.t("career.pages.choose"), _book.switch_runner.bind(index))


func _selection_actions(slug: String, title: String, confirm: Callable) -> void:
	var actions := UI.row(_sheet)
	if _mount_wardrobe.is_valid():
		_mount_wardrobe.call(actions, slug)
	UI.expand(UI.cta(actions, title, confirm, UI.Tone.ACTION, UI.Icons.mark("play")))


func _identity(profile: Profile) -> VBoxContainer:
	var banner := UI.row(_sheet, 14)
	UI.expand(banner, true)
	var hero := Portrait.add(banner, _book.portraits, profile.slug, Portrait.Framing.BUST, 201)
	banner.resized.connect(func() -> void:
		hero.custom_minimum_size.x = clampf(roundf(banner.size.y * .72), 201, 274))
	var bio := UI.column(banner, 4)
	UI.expand(bio)
	var name_line := UI.row(bio, 5)
	UI.text(name_line, I18n.character(profile.slug), 23, UI.INK, true, true)
	var variant := UI.profile_variant_label(profile.slug)
	if not variant.is_empty():
		UI.tag(name_line, variant, Color("9342ad"), Color("f5e3ff"))
	return bio


func _skill(parent: Node, id: int, unique := false) -> void:
	var line := UI.row(parent, 7)
	UI.icon(line, UI.SkillIcon.texture(id), 35 if unique or _mode == Page.NEW else 31)
	var title: String = I18n.skill_name(id)
	UI.text(line, title, 16, Color("9044b7") if unique else UI.INK, true, true)
	if _mode == Page.NEW:
		UI.skill_tag(line, id)


func _trainee(profile: Profile) -> void:
	var bio := _identity(profile)
	var list := UI.scroll(bio)
	list.add_theme_constant_override("separation", 3)
	if not profile.uniqueVersions.is_empty():
		_skill(list, int(profile.uniqueVersions.back()), true)
	var separator := ColorRect.new()
	separator.color = UI.EDGE
	separator.custom_minimum_size.y = 2
	list.add_child(separator)
	UI.text(list, I18n.t("career.pages.offers"), 16, UI.GREEN, true)
	for id: Variant in profile.offers:
		_skill(list, int(id))
	UI.stats(_sheet, profile.stats, profile.growth)
	UI.grades(_sheet, profile.aptitudes)
	UI.centered(_sheet, I18n.t("career.pages.locked"), 15, UI.GREY, false)
	_selection_actions(profile.slug, I18n.t("career.pages.start"), _book.start_save)


func _runner(profile: Profile, who: Runner) -> void:
	var bio := _identity(profile)
	var stats := who.record
	var line := UI.row(bio)
	if stats.runnerId == _season.snapshot.view.trainee:
		UI.tag(line, I18n.t("career.pages.trainee"))
	else:
		if who.plan:
			var plan := I18n.term("activity", who.plan.activity) if who.plan.activity != null else I18n.term("action", who.plan.action)
			UI.tag(line, plan)
		UI.tag(line, I18n.t("career.pages.bond", [who.friendship]), Color("c4386e"), Color("ffe3ed"))
		Meter.add(line, Meter.Kind.FRIENDSHIP, int(who.friendship))
	UI.text(bio, I18n.t("career.pages.balance", [stats.energy,stats.points]), 15, UI.GREY)
	if who.goal != null:
		UI.text(bio, I18n.t("career.pages.goal", [who.goal.turn, I18n.term("stage", who.goal.stage)]), 15, UI.GREEN, true)
	var learned := UI.scroll(bio)
	learned.add_theme_constant_override("separation", 3)
	for id: Variant in who.skills.learned:
		_skill(learned, int(id))
	if who.skills.learned.is_empty():
		UI.text(learned, I18n.t("career.pages.unlearned"), 15, UI.GREY)
	UI.stats(_sheet, stats.stats)
	UI.grades(_sheet, stats.aptitudes)
	if who.plan != null and who.plan.activity != null and _season.snapshot.view.status == "Exploring" and not _season.goal_today():
		var action: Callable = _book.training.join_partner.bind(who.plan.activity, _selected)
		var join := I18n.t("career.pages.join", [I18n.term("activity", who.plan.activity)])
		UI.cta(_sheet, join, action, UI.Tone.ACTION, UI.Icons.SPORTS[who.plan.activity])
