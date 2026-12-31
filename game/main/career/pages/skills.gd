extends HBoxContainer

const I18n := preload("res://game/main/i18n/i18n.gd")
const Offer := preload("res://game/main/apis/skills/models/SkillOffer.gd")
const Book := preload("res://game/main/career/book.gd")
const UI := preload("res://game/main/career/desk_ui.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Portrait := preload("res://game/main/ui/portraits/portrait.gd")
const Art := preload("res://game/main/ui/skills/skill_icon.gd")
const Season := preload("res://game/main/career/state/season.gd")

enum Filter { ALL, LEARNABLE, LEARNED }
var _season: Season
var _selected: Array[int] = []
var _choices: Array[Offer]
var _filter := Filter.ALL
var _order: OptionButton
var _tabs: Array[Button] = []
var _list: VBoxContainer
var _summary: Label
var _budget: Label
var _learn: Button
var _clear: Button
var _rows := {}
var _empty: Label


func setup(book: Book) -> void:
	_season = book.season
	_choices = _season.snapshot.view.offers.duplicate()
	UI.expand(self, true)
	add_theme_constant_override("separation", 18)
	_trainee(book)
	var menu := UI.column(self, 10)
	UI.expand(menu, true)
	var line := UI.row(menu, 7)
	for index in Filter.size():
		var caption: String = [I18n.t("career.pages.all"), I18n.t("career.pages.learnable"), I18n.t("career.pages.learned")][index]
		var tab := UI.button(line, caption, _show_filter.bind(index), UI.Tone.LIGHT, true)
		_tabs.append(tab)
	var options := [I18n.t("career.pages.order"), I18n.t("career.pages.cost"), I18n.t("career.pages.skill_order")]
	_order = UI.pick(line, options, 0, _sort, false)
	_order.custom_minimum_size.x = 185
	var frame := UI.card(menu, Color("fffaf2"), 10, true)
	_list = UI.scroll(frame)
	_empty = UI.centered(_list, "", 18, UI.GREY)
	for offer: Offer in _choices:
		_add_offer(offer)
	UI.fit_rows(_list.get_parent(), _list, 106, 8)
	_show_filter(Filter.ALL)


func restore(prior: Book.Skills) -> void:
	_selected = prior._selected.duplicate()
	_order.select(prior._order.selected)
	_sort(_order.selected)
	_show_filter(prior._filter)


func _trainee(book: Book) -> void:
	var panel := UI.card(self, UI.WHITE, 15, false, 8)
	panel.custom_minimum_size.x = 302
	var profile := _season.snapshot.profile(_season.snapshot.view.trainee)
	Portrait.add(panel, book.portraits, profile.slug, Portrait.Framing.BUST)
	UI.centered(panel, I18n.character(profile.slug), 22)
	var points := UI.row(panel, 6)
	UI.icon(points, UI.Icons.SKILLS, 37)
	UI.text(points, I18n.t("career.points"), 18, UI.INK, true)
	UI.stretch(points)
	UI.text(points, I18n.t("career.sp", [_season.snapshot.me.record.points]), 26, UI.AMBER, true)
	var bill := UI.row(panel)
	var count := UI.column(bill, 1)
	_summary = UI.text(count, "", 15, UI.GREY, true)
	_budget = UI.text(count, "", 18, UI.GREEN, true)
	UI.stretch(bill)
	_clear = UI.button(bill, I18n.t("career.pages.clear"), _reset)
	_clear.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var help := I18n.t("career.pages.hints")
	if _season.snapshot.view.status != "Exploring":
		help = I18n.t("career.pages.complete_hint") if _season.snapshot.view.status in ["Champion","Ended"] else I18n.t("career.pages.busy_hint")
	UI.text(panel, help, 15, UI.GREY, false, true)
	_learn = UI.cta(panel, I18n.t("career.pages.learn"), func() -> void: book.learn_skills(_selected.duplicate()))


func _add_offer(offer: Offer) -> void:
	var id := int(offer.skillId)
	var panel := PanelContainer.new()
	_list.add_child(panel)
	panel.draw.connect(_decoration.bind(panel, id))
	var line := UI.row(panel, 13)
	UI.icon(line, Art.texture(id), 64)
	var detail := UI.column(line, 2)
	detail.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.expand(detail)
	var headline := UI.row(detail, 7)
	UI.text(headline, I18n.skill_name(id), 18, Color("893eae") if offer.exclusive else UI.INK, true, true)
	UI.skill_tag(headline, id)
	if int(offer.hint) > 0 and not offer.learned:
		# The offer already quotes its final price.
		var hint := I18n.t("career.pages.hint", [offer.hint])
		UI.tag(headline, hint, Style.BERRY, Color("ffdfeb"))
	UI.text(detail, I18n.skill_description(id), 15, UI.GREY, false, true)
	var action: Button
	if offer.learned:
		var stamp := PanelContainer.new()
		stamp.size_flags_vertical = SIZE_SHRINK_CENTER
		stamp.custom_minimum_size.x = 137
		var ring := Style.box(Color("f4ffe4"), 20, 6)
		ring.set_border_width_all(2)
		ring.border_color = Color("83c245")
		stamp.add_theme_stylebox_override("panel", ring)
		line.add_child(stamp)
		var known := UI.row(stamp, 4)
		known.alignment = BoxContainer.ALIGNMENT_CENTER
		UI.icon(known, UI.Icons.mark("check"), 26)
		UI.text(known, I18n.t("career.pages.learned"), 16, UI.GREEN, true)
	else:
		var price := UI.row(line, 11)
		price.custom_minimum_size.x = 137
		price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		price.alignment = BoxContainer.ALIGNMENT_END
		UI.text(price, I18n.t("career.sp", [offer.cost]), 18, UI.AMBER, true)
		action = UI.button(price, "+", _toggle.bind(id))
		action.custom_minimum_size = Vector2(52, 50)
	_rows[id] = {"panel":panel, "action":action}


func _decoration(panel: PanelContainer, id: int) -> void:
	if panel.size.y < 40:
		return
	Art.stripe(panel, Rect2(6, 9, 8, panel.size.y - 18), id)
	for i in 4:
		var top := Vector2(49 + i * 18, 4)
		panel.draw_line(top, Vector2(top.x - 26, panel.size.y - 4), Color(Art.tint(id), .09), 7, true)


func _show_filter(next: Filter) -> void:
	_filter = next
	for i in _tabs.size():
		UI.paint_button(_tabs[i], UI.Tone.ACTIVE if i == _filter else UI.Tone.LIGHT)
	_list.get_parent().scroll_vertical = 0
	_refresh()


func _sort(index: int) -> void:
	_choices = _season.snapshot.view.offers.duplicate()
	if index == 1:
		_choices.sort_custom(func(a: Offer, b: Offer) -> bool: return a.cost < b.cost)
	elif index == 2:
		_choices.sort_custom(func(a: Offer, b: Offer) -> bool:
			return I18n.skill_name(a.skillId).naturalnocasecmp_to(I18n.skill_name(b.skillId)) < 0)
	for i in _choices.size():
		_list.move_child(_rows[int(_choices[i].skillId)].panel, i + 1)
	_list.get_parent().scroll_vertical = 0


func _toggle(id: int) -> void:
	if _selected.has(id):
		_selected.erase(id)
	else:
		_selected.append(id)
	_refresh()


func _reset() -> void:
	_selected.clear()
	_refresh()


func _refresh() -> void:
	var balance := int(_season.snapshot.me.record.points)
	var spent := 0
	for offer: Offer in _choices:
		if int(offer.skillId) in _selected:
			spent += int(offer.cost)
	_summary.text = I18n.t("career.pages.selected", [_selected.size(), spent])
	_budget.text = I18n.t("career.pages.remaining", [balance - spent])
	_clear.disabled = _selected.is_empty()
	_learn.disabled = _selected.is_empty()
	UI.paint_button(_learn, UI.Tone.ACTION)
	_learn.add_theme_font_size_override("font_size", 21)
	var showing := 0
	for offer: Offer in _choices:
		var id := int(offer.skillId)
		var panel: PanelContainer = _rows[id].panel
		var selected := id in _selected
		var available: bool = _season.snapshot.view.status == "Exploring" and not offer.exclusive and not offer.learned and offer.cost > 0
		var affordable: bool = available and int(offer.cost) <= balance - spent
		panel.visible = _filter == Filter.ALL or (_filter == Filter.LEARNED and offer.learned) or (
				_filter == Filter.LEARNABLE and (affordable or selected))
		if not panel.visible:
			continue
		showing += 1
		var base := Art.tint(id)
		var card := Style.box(UI.PALE if selected else base.lerp(UI.WHITE, .92), 14, 12)
		card.content_margin_left = 21
		card.set_border_width_all(3 if selected else 2)
		card.border_color = Style.LIME if selected else Color("edbc54") if offer.exclusive else base.lerp(UI.WHITE, .54)
		card.border_width_bottom = 4
		panel.add_theme_stylebox_override("panel", card)
		if offer.learned:
			continue
		var action: Button = _rows[id].action
		action.disabled = not (affordable or selected)
		action.text = "−" if selected else "+"
		var verb := I18n.t("career.pages.exclude" if selected else "career.pages.include")
		action.accessibility_name = I18n.t("career.pages.skill_action", [verb, I18n.skill_name(id), offer.cost])
		action.tooltip_text = I18n.t("career.pages.remove") if selected else I18n.t("career.pages.include_name", [I18n.skill_name(id)])
		if not available:
			action.tooltip_text = I18n.t("career.pages.unavailable")
		elif action.disabled:
			action.tooltip_text = I18n.t("career.pages.insufficient", [offer.cost + spent - balance])
		UI.paint_button(action, UI.Tone.PINK if selected else UI.Tone.ACTION)
		action.add_theme_font_size_override("font_size", 25)
	_empty.visible = showing == 0
	_empty.text = [I18n.t("career.pages.no_offers"), I18n.t("career.pages.no_affordable"), I18n.t("career.pages.none_learned")][_filter]
