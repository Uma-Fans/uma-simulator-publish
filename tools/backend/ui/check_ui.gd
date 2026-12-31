## Exercise the menu using an isolated local save. With a display, also capture
## the live controls and installed models under the ignored backend/target/ui/.
extends "res://tools/walk/walk_driver.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")

const Book := preload("res://game/main/career/book.gd")
const Offer := preload("res://game/main/apis/skills/models/SkillOffer.gd")
const Profile := preload("res://game/main/apis/catalog/models/StartingProfile.gd")
const Art := preload("res://game/main/ui/skills/skill_icon.gd")
const Page := Book.Page
const OUTPUT := "res://backend/target/ui/"
var book: Book
var _visual := DisplayServer.get_name() != "headless"


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--locale="):
			I18n.set_language(arg.trim_prefix("--locale="))
	var game := _start_game()
	book = game.get_node("Career")
	var season := book.season
	season.save_root = "user://ui-check-" + season.client.random_id()
	if _visual:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	await _ticks(5)
	await _capture("campus")
	_tap(KEY_P)
	if player.roster.is_empty():
		_check(book.state == Book.State.CAMPUS, "No empty free-roam picker")
	else:
		await _page(Page.SWITCH, "switch")
		var target: int = player.roster.size() - 1
		var gallery: Book.Roster = _body().get_child(0)
		_check(gallery._cards.size() == player.roster.size(), "Only installed models in free roam")
		gallery._cards[target].pressed.emit()
		_press(I18n.t("career.pages.choose"))
		await process_frame
		_check(book.state == Book.State.CAMPUS and player.selected == target and not root.disable_3d,
				"Free-roam selection restores the campus")
		_tap(KEY_TAB)
		_check(player.selected == 0, "Tab cycles independently")
	_tap(KEY_B)
	await _page(Page.SIGN_IN, "login")
	_press(I18n.t("career.pages.open_local"))
	await _page(Page.SAVES, "empty")
	if not season.available:
		await _finish()
		return
	_icons(season.available.info.skillNames)
	_press(I18n.t("career.pages.new"))
	await _page(Page.NEW, "selection")
	_trainees()
	_press(I18n.t("career.pages.start"))
	await _page(Page.TODAY, "today")
	if not season.snapshot:
		await _finish()
		return
	_tap(KEY_B)
	_tap(KEY_P)
	_check(book.state == Book.State.CAMPUS and player.career_locked, "Locked trainee cannot switch")
	_tap(KEY_B)
	_press(I18n.t("career.skills"))
	await _page(Page.SKILLS, "skills")
	await _skills()
	if not _body():
		await _finish()
		return
	var pages := {"runners": Page.RIVALS, "training": Page.TRAINING, "races": Page.RACES, "history": Page.HISTORY}
	for key: String in pages:
		_press(I18n.t("career." + key))
		await _page(pages[key], "records" if key == "history" else key)
	_press(I18n.t("career.training"))
	_press(I18n.t("career.training.auto"))
	await _page(Page.RESULT, "result")
	_press(I18n.t("career.my_careers"))
	await _page(Page.SAVES, "saves")
	await _finish()


func _icons(names: Dictionary[int, String]) -> void:
	var designs := {}
	for id in names:
		_check(Art.DESIGNS.has(id), "Icon for " + names[id])
		var texture := Art.texture(id)
		_check(texture != null and texture == Art.texture(id), "Cached texture for " + names[id])
		var pattern: Variant = texture.get_image().get_data() if _visual else Art.DESIGNS.get(id, Art.DEFAULT)
		designs[pattern] = true
	_check(designs.size() == names.size(), "All skill designs are distinct")
	_check(Art.texture(-1) != null and Art.category(-1) == I18n.t("skill.kind.other"), "Unknown skill fallback")


func _trainees() -> void:
	var gallery: Book.Roster = _body().get_child(0)
	var profiles := book.season.available.profiles
	_check(gallery._cards.size() == profiles.size(), "Every starting profile, including outfits")
	var search: LineEdit = gallery.find_children("*", "LineEdit", true, false)[0]
	search.grab_focus()
	_tap(KEY_B)
	_check(book.state == Book.State.OPEN, "B in text input does not close the gallery")
	search.text_changed.emit("no such runner")
	_check(gallery._empty.visible, "Empty search")
	search.text_changed.emit(I18n.character("satono-diamond"))
	_check(gallery._count.text == "1" and gallery._cards[106701].visible, "Localized search")
	search.text_changed.emit("dIAMond")
	_check(gallery._count.text == "1" and gallery._cards[106701].visible, "Case-insensitive search")
	search.clear()
	search.text_changed.emit("")
	var sort: OptionButton = gallery.find_children("*", "OptionButton", true, false)[0]
	sort.item_selected.emit(2)
	var fastest: int = profiles[gallery._entries[0].id].stats.speed
	_check(profiles.values().all(func(p: Profile) -> bool: return p.stats.speed <= fastest), "Speed sort")
	gallery._cards[106701].pressed.emit()
	_check(book.profile_id == 106701, "Sorted selection keeps the profile ID")


func _skills() -> void:
	var s := book.season
	var page: Book.Skills = _body().get_child(0)
	var before := int(s.snapshot.me.record.points)
	var revision := s.snapshot.view.revision
	var turn := s.snapshot.view.turn
	var sort: OptionButton = page.find_children("*", "OptionButton", true, false)[0]
	sort.select(1)
	sort.item_selected.emit(1)
	_press(I18n.t("career.pages.learnable"))
	var offers := page._choices.filter(func(o: Offer) -> bool: return page._rows[int(o.skillId)].panel.visible)
	_check(offers.size() == 2 and offers[0].cost < offers[1].cost, "Learnable filter and cost order")
	var id := int(offers[0].skillId)
	var first: Button = page._rows[id].action
	first.pressed.emit()
	_press(I18n.t("career.pages.all"))
	_check(page._rows[int(offers[1].skillId)].action.disabled, "Cannot overspend pending points")
	_check(int(s.snapshot.me.record.points) == before and page._selected == [id], "Selection is a preview")
	first.pressed.emit()
	_check(page._learn.disabled, "Removing the last skill disables confirmation")
	first.pressed.emit()
	_press(I18n.t("career.pages.clear"))
	_check(page._selected.is_empty() and page._learn.disabled, "Clear returns the budget")
	first.pressed.emit()
	await _page(Page.SKILLS, "selected")
	var original := I18n.language()
	for code: String in I18n.LANGUAGES:
		I18n.set_language(code)
		page = _body().get_child(0)
		_check(page._selected == [id] and page._order.selected == 1 and page._learn.text == I18n.t("career.pages.learn")
				and s.snapshot.view.revision == revision, "Switching to " + code + " retains the skill draft")
	I18n.set_language(original)
	page = _body().get_child(0)
	_press(I18n.t("career.settings"))
	_check(book.state == Book.State.SETTINGS and not page.is_visible_in_tree(), "Settings covers the draft")
	_tap(KEY_ESCAPE)
	await process_frame
	_check(page.is_visible_in_tree() and page._selected == [id] and s.snapshot.view.revision == revision,
			"Opening settings preserves the pending skill and spends no points")
	_press(I18n.t("career.pages.learn"))
	await _page(Page.SKILLS, "learned")
	if not _body():
		return
	_check(s.snapshot.view.revision == revision + 1 and s.snapshot.view.turn == turn, "One purchase without a turn")
	_check(int(s.snapshot.me.record.points) == before - int(offers[0].cost), "Server balance matches preview")
	_press(I18n.t("career.pages.learned"))
	var learned: Book.Skills = _body().get_child(0)
	_check(learned._rows[id].panel.visible and learned._rows[id].action == null, "No repeat purchases")
	# A stale page cannot spend again. Recover the authoritative balance without
	# resubmitting the command or leaving the skill list.
	s.snapshot.view.revision = revision
	await book.learn_skills([id])
	_check(not _body() and _unconfirmed(), "Stale skill purchase feedback")
	await _capture("recovery")
	_press(I18n.t("career.reload"))
	await _page(Page.SKILLS, "reloaded")
	_check(s.snapshot.view.revision == revision + 1 and s.snapshot.view.turn == turn and
			int(s.snapshot.me.record.points) == before - int(offers[0].cost), "Reload keeps exactly one purchase")


func _unconfirmed() -> bool:
	var prefix := I18n.t("career.unconfirmed")
	return book.find_children("*", "Label", true, false).any(func(label: Label) -> bool:
		return label.is_visible_in_tree() and label.text.begins_with(prefix))


func _body() -> VBoxContainer:
	return book.find_child("PageContent", true, false)


func _page(expected: int, label: String) -> void:
	var end := Time.get_ticks_msec() + 30000
	while book.state == Book.State.WAITING and Time.get_ticks_msec() < end:
		await process_frame
	for i in 4:
		await process_frame
	_check(book.state == Book.State.OPEN and book.page == expected and book.season.last_error.is_empty(),
			"Open " + label + " " + book.season.last_error)
	var body := _body()
	if body:
		var area := body.get_global_rect()
		var bottom := root.get_visible_rect().end.y - (80 if body.get_parent().navigation else 0)
		_check(area.end.y <= bottom and area.end.x <= root.get_visible_rect().end.x, label + " fits the page")
	await _capture(label)


func _capture(label: String) -> void:
	if not _visual:
		return
	while book.portraits.is_processing():
		await process_frame
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(OUTPUT + label + ".png") == OK, "Save " + label)


func _press(label: String) -> void:
	for button: Button in book.find_children("*", "Button", true, false):
		if button.text == label and not button.disabled and button.is_visible_in_tree():
			button.pressed.emit()
			return
	_check(false, "Missing button " + label)


func _finish() -> void:
	var pid := book.season.local.child_pid
	book.season.local.stop()
	var end := Time.get_ticks_msec() + 6000
	while pid > 0 and OS.is_process_running(pid) and Time.get_ticks_msec() < end:
		await create_timer(.1).timeout
	if pid <= 0 or not OS.is_process_running(pid):
		var path := ProjectSettings.globalize_path(book.season.save_root)
		for file in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path.path_join(file))
		DirAccess.remove_absolute(path)
	print("Academy UI: %d/%d passed" % [checks - failed, checks])
	quit(int(failed > 0))
