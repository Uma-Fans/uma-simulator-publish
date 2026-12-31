## No private wardrobe required. Reuse a local base rig as a synthetic garment.
## Everything writable lives in this run's temporary, isolated directory.
extends SceneTree

const I18n := preload("res://game/main/i18n/i18n.gd")
const STUDIO := preload("res://tools/wardrobe/studio.tscn")
const Player := preload("res://game/main/player/player.gd")
const Wardrobe := Player.Wardrobe
const Roster := Player.CharacterRoster
const Preview := preload("res://game/main/ui/wardrobe/wardrobe_preview.gd")
const PortraitStudio := preload("res://game/main/ui/portraits/portrait_studio.gd")
const Book := preload("res://game/main/career/book.gd")
const Fixture := preload("res://tools/wardrobe/gallery_fixture.gd")
const WardrobePanel := Book.WardrobePanel
const SLUG := "hishi-akebono"
const SUMMER := "0002-00"
var _checks := 0
var _failed := 0
var _player: Player
var _dir: String
var _folder: String
var _config: String
var _roots: PackedStringArray


# Count actual work, including the unbind inside bind_character. The production
# scene supplies the player, probes, materials and both signal connections.
class LightCounter extends "res://game/main/rendering/daylight.gd":
	var binds := 0
	var releases := 0

	func bind_character(model: Node3D) -> void:
		binds += 1
		super.bind_character(model)

	func unbind_character() -> void:
		releases += 1
		super.unbind_character()


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		push_error(note)


func _settled() -> void:
	for tick in 480:
		if not _player.outfit_pending and _player._dress_task == -1:
			return
		await physics_frame
	_check(false, "Timed out waiting for a safe appearance swap")


func _key(key: Key, control := false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.ctrl_pressed = control
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _run() -> void:
	var roster := Roster.discover()
	if not roster.has(SLUG):
		push_error("Install the hishi-akebono base GLB to run this check.")
		quit(1)
		return
	_dir = DirAccess.create_temp("wardrobe-check", false).get_current_dir()
	_folder = _dir.path_join("wardrobe/1028")
	_config = _dir.path_join("preferences.cfg")
	_roots = PackedStringArray([_dir])
	var clothes := Wardrobe.new(_roots)
	clothes.read_preferences(_config)
	_check(not clothes.auto_swim, "Automatic swimming outfit must default to off")
	for slug in roster:
		clothes.select(slug)
		_check(clothes.choices.size() == 1 and clothes.effective.is_empty(), slug + " missing pack")
		var model := clothes.instantiate(slug, "", false)
		_check(model != null, slug + " base fallback")
		if model:
			var rig: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
			_check(Roster.compatible(rig), slug + " skeleton")
			if slug == SLUG:
				_invalid(rig)
			model.free()
	print("Wardrobe base-only roster: ", roster.size(), " models")
	var scene := STUDIO.instantiate()
	_player = scene.get_node("Player")
	_player.wardrobe = clothes
	root.add_child(scene)
	for tick in 12:
		await physics_frame
	var hud := scene.get_node("HUD/Guide")
	_check(not hud.has_node("RunnerSlots/Wardrobe"), "Base-only HUD")
	_key(KEY_J)
	_check(hud._toast_key == "campus.wardrobe.only" and not _player.outfit_pending,
			"Cycle key explains when there are no other outfits")
	_player.orbit.capture(true)
	_key(KEY_J, true)
	await process_frame
	_check(paused and not _player.orbit.looking and is_instance_valid(hud._wardrobe_panel), "Panel owns input")
	_key(KEY_ESCAPE)
	await process_frame
	_check(not paused and _player.orbit.looking and not is_instance_valid(hud._wardrobe_panel), "Esc restores capture")
	_player.orbit.capture(false)
	var search := LineEdit.new()
	hud.add_child(search)
	search.grab_focus()
	_key(KEY_J, true)
	_check(not paused and not is_instance_valid(hud._wardrobe_panel), "Typing blocks wardrobe shortcut")
	hud.open_wardrobe()
	var panel := hud._wardrobe_panel as WardrobePanel
	for tick in 480:
		if panel._ready_base:
			break
		OS.delay_msec(1)
		await process_frame
	_check(panel._ready_base and panel._apply.disabled and panel._choices.size() == 1,
			"Original-only preview cannot overwrite a saved outfit")
	_pack()
	_click(panel._captions.find_key("campus.wardrobe.rescan"))
	_check(not panel._apply.disabled and panel._choices.size() == 3,
			"Rescan enables newly installed outfits without restarting")
	_key(KEY_ESCAPE)
	await process_frame
	_check(root.gui_get_focus_owner() == search and not _player.orbit.looking, "Restore keyboard focus and pointer")
	search.queue_free()
	await process_frame
	_check(clothes.choices.size() == 3 and hud.has_node("RunnerSlots/Wardrobe"), "Rescan and ignore LFS, unknown style, wrong wearer")
	_preferences(clothes)
	await _changes(clothes)
	await _panel(hud, clothes)
	await _pool(scene, clothes)
	await _broken_variant(clothes)
	scene.queue_free()
	await process_frame
	# Keep the original studio test usable without the optional campus.
	var map := FileAccess.open("res://art/academy.scn", FileAccess.READ)
	if FileAccess.file_exists("res://art/academy-regions.pck") or (map and map.get_buffer(4).get_string_from_ascii() in ["RSRC", "RSCC"]):
		_check(await _academy(), "Gallery and lighting integration completed")
	else:
		print("No packed campus. Skipping gallery and light integration checks.")
	_cleanup()
	print("Wardrobe local: %d/%d passed" % [_checks - _failed, _checks])
	quit(1 if _failed else 0)


func _invalid(rig: Skeleton3D) -> void:
	for bone in ["Toe_L", "Toe_R", "Hand_Attach_L"]:
		var id := rig.find_bone(bone)
		rig.set_bone_name(id, "Removed")
		_check(not Roster.compatible(rig), "Missing " + bone)
		rig.set_bone_name(id, bone)
	var ankle := rig.find_bone("Ankle_R")
	rig.set_bone_parent(ankle, rig.find_bone("Knee_L"))
	_check(not Roster.compatible(rig), "Wrong parent chain")


func _pack() -> void:
	DirAccess.make_dir_recursive_absolute(_folder)
	var path := Roster.Assets.shared_directory().path_join(SLUG + ".glb")
	if not Roster.Assets.is_glb(path):
		path = Roster.Assets.LOCAL.path_join(SLUG + ".glb")
	for file in ["1028_0002-00.glb", "1028_0004-00.glb", "1028_0007-00.glb", "1030_0003-01.glb"]:
		var result := DirAccess.copy_absolute(path, _folder.path_join(file))
		_check(result == OK, "Create synthetic " + file)
	var pointer := FileAccess.open(_folder.path_join("1028_0002-01.glb"), FileAccess.WRITE)
	pointer.store_line("version https://git-lfs.github.com/spec/v1")
	pointer.close()


func _preferences(clothes: Wardrobe) -> void:
	var invalid := ConfigFile.new()
	invalid.set_value("wardrobe", "version", 1)
	invalid.set_value("wardrobe", "auto_swim", "yes")
	invalid.set_value("styles", SLUG, "1234-99")
	invalid.set_value("styles", "special-week", 1001)
	invalid.set_value("styles", "missing-runner", SUMMER)
	invalid.save(_config)
	var clean := Wardrobe.new(_roots)
	clean.read_preferences(_config)
	_check(not clean.auto_swim and clean.preferred(SLUG).is_empty(), "Unknown style and malformed swim option")
	_check(clean.preferred("special-week").is_empty() and clean.preferred("missing-runner").is_empty(), "Bad style type and unknown slug")
	invalid.set_value("wardrobe", "version", "broken")
	invalid.set_value("styles", SLUG, SUMMER)
	invalid.save(_config)
	clean.read_preferences(_config)
	_check(clean.preferred(SLUG).is_empty(), "Malformed config version")
	_check(clothes.set_preferred(SLUG, SUMMER) == OK, "Save stable style")
	_check(clothes.set_auto_swim(true) == OK, "Save swim preference")
	var text := FileAccess.get_file_as_string(_config)
	_check(SUMMER in text and ".glb" not in text and not _dir in text, "No absolute paths stored")
	var absent := Wardrobe.new(PackedStringArray([_dir.path_join("empty")]))
	absent.read_preferences(_config)
	_check(absent.preferred(SLUG) == SUMMER and absent.resolve(SLUG).is_empty(), "Unavailable preference retained")
	_check(absent.auto_swim and absent.set_auto_swim(false) == OK, "Missing pack does not block other preferences")
	var reload := Wardrobe.new(_roots)
	reload.read_preferences(_config)
	_check(not reload.auto_swim and reload.resolve(SLUG) == SUMMER, "Preference restored after pack returns")
	_check(reload.set_preferred(SLUG, "../bad") != OK and reload.preferred(SLUG) == SUMMER, "Reject unknown style")
	_check(PortraitStudio.cache_key(SLUG, SUMMER) != PortraitStudio.cache_key(SLUG, ""), "Portrait keys")
	var neutral := clothes.instantiate(SLUG, SUMMER, false)
	var world := clothes.instantiate(SLUG, SUMMER)
	_check(neutral and world and not neutral.is_in_group(Roster.CharacterMaterials.RUNNERS)
			and world.is_in_group(Roster.CharacterMaterials.RUNNERS), "Neutral and world materials")
	_check(world and world.get_meta("fitted_eyes", "") == SLUG, "Eye fit through shared importer")
	if neutral:
		neutral.free()
	if world:
		world.free()
	clothes.set_auto_swim(false)
	clothes.set_preferred(SLUG, "")


func _changes(clothes: Wardrobe) -> void:
	var picked := _player.selected
	var before := _player.model
	_player.career_locked = true
	_player.wardrobe_locked = true
	_player.request_outfit(SUMMER)
	_check(not _player.outfit_pending and _player.model == before, "Separate permission lock")
	_check(not _player.get_node("../HUD/Guide").has_node("RunnerSlots/Wardrobe"), "Permission lock hides wardrobe")
	_player.wardrobe_locked = false
	_player.ground.jump()
	for i in 5:
		await physics_frame
	_check(_player.ground.airborne, "Jump started")
	_player.request_outfit(SUMMER)
	_player.request_outfit(Wardrobe.SWIMSUIT)
	for i in 12:
		await physics_frame
	_check(_player.ground.airborne and _player.model == before and _player.outfit_pending, "Airborne swap deferred")
	await _settled()
	_check(_player.selected == picked and clothes.effective == Wardrobe.SWIMSUIT and _player.career_locked,
			"Latest request wins without changing trainee")
	_player.request_outfit(SUMMER)
	_player.career_locked = false
	if _player.roster.size() > 1:
		_player.select_character(picked + 1)
		await _settled()
		_check(_player.selected != picked and clothes.effective.is_empty(), "Stale decode discarded")
	_player.select_character(picked)
	await _settled()
	_check(clothes.effective == Wardrobe.SWIMSUIT, "Per-slug restore")
	_player.request_outfit("")
	await _settled()
	_check(clothes.preferred(SLUG).is_empty() and not _player.gait.wardrobe_motion, "Restore original")


func _panel(hud: Node, clothes: Wardrobe) -> void:
	await process_frame
	_click(hud.get_node("RunnerSlots/Wardrobe"))
	var panel := hud._wardrobe_panel as WardrobePanel
	_check(paused and panel != null, "Click campus hanger to open the fitting room")
	if not panel:
		return
	for tick in 360:
		if panel._ready_base:
			break
		OS.delay_msec(1)
		await process_frame
	_check(panel._ready_base and paused and panel._choices.size() == 3, "Preview loaded")
	panel._filter_styles(Wardrobe.Category.SPORT)
	_check(panel._choices.size() == 1 and panel._choices.has(Wardrobe.SWIMSUIT), "Sports filter")
	for i in 30:
		panel._select(SUMMER if i % 2 == 0 else Wardrobe.SWIMSUIT)
	_check(panel._studio._live.size() == 1, "Rapid browsing coalesces requests")
	for tick in 480:
		if not panel._apply.disabled:
			break
		OS.delay_msec(1)
		await process_frame
	_check(not panel._apply.disabled and clothes.effective.is_empty(), "Preview does not equip")
	var candidate: Node3D = panel._view._outfit
	for language: String in ["ja", "en", "zh_CN"]:
		I18n.set_language(language)
		_check(panel._view._outfit == candidate and panel.preview == Wardrobe.SWIMSUIT
				and panel._filter == Wardrobe.Category.SPORT and panel._choices.size() == 1
				and panel._nameplate.text == I18n.t("campus.wardrobe.0004-00")
				and panel._apply.text == I18n.t("campus.wardrobe.apply"),
				"Live language change keeps the filtered preview " + language)
	for mode in Preview.Motion.values():
		panel._view.motion(mode)
		await process_frame
		_check(panel._view._gait.pose.rig.get_bone_global_pose(1).is_finite(), "Finite preview")
	panel._hold(true)
	_check(panel._view._original.visible and not panel._view._outfit.visible, "Compare original")
	panel._hold(false)
	_check(panel._view._outfit.visible and not panel._view._original.visible, "Restore preview")
	_click(panel._apply)
	if paused:
		panel.close()
		_check(false, "Campus Apply button dismisses fitting room")
	await process_frame
	await _settled()
	_check(not paused and not _player.orbit.looking and clothes.effective == Wardrobe.SWIMSUIT, "Apply and restore pointer")


func _pool(scene: Node, clothes: Wardrobe) -> void:
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_check(_player.apply_preview(SLUG, SUMMER) == OK and clothes.resolve(SLUG) == SUMMER,
			"Gallery sees a validated selection with physics suspended")
	_check(clothes.effective == Wardrobe.SWIMSUIT, "World swap deferred until campus resumes")
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	await _settled()
	clothes.set_auto_swim(true)
	var pool := _player.activity.pool
	var basin := MeshInstance3D.new()
	scene.add_child(basin)
	basin.position.y = -pool.DECK
	pool.basin = basin
	_player.global_position = Vector3(6.80, .01, 0.0)
	_player.activity.enter_water()
	for tick in 8:
		await physics_frame
	_check(not pool.swimming() and clothes.effective == SUMMER, "No swap during entry")
	await _settled()
	_check(pool.swimming() and clothes.effective == Wardrobe.SWIMSUIT, "Automatic swimsuit at steady swim")
	_check(clothes.preferred(SLUG) == SUMMER and clothes.resolve(SLUG) == SUMMER, "Pool override stays transient")
	_check(_player.gait.wardrobe_motion.hem._dormant, "Dry hem integration sleeps underwater")
	_player.use_target()
	for tick in 150:
		await physics_frame
	await _settled()
	_check(not pool.active and clothes.effective == SUMMER and clothes.activity_override.is_empty(),
			"Climbing out restores preferred style")
	basin.queue_free()


func _broken_variant(clothes: Wardrobe) -> void:
	# A fitted variant needs Walk and Run. A plain GLB with that name
	# passes discovery but must never replace a working appearance.
	var bad := "1028-90"
	var dst := _folder.path_join("1028_" + bad + ".glb")
	DirAccess.copy_absolute(_folder.path_join("1028_0002-00.glb"), dst)
	_player.rescan_outfits()
	var before := _player.model
	_player.request_outfit(bad)
	await _settled()
	_check(_player.model == before and clothes.preferred(SLUG) == SUMMER, "Invalid clip set preserves working model")
	var fallback := clothes.instantiate(SLUG, bad, false)
	_check(fallback != null and not fallback.has_meta("wardrobe_style"), "Invalid style falls back to base")
	if fallback:
		fallback.free()
	DirAccess.remove_absolute(_folder.path_join("1028_0002-00.glb"))
	_player.rescan_outfits()
	await _settled()
	_check(not _player.model.has_meta("wardrobe_style") and clothes.preferred(SLUG) == SUMMER,
			"Uninstall during play restores the original without clearing the preference")


func _cleanup() -> void:
	for file in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(file))
	for path in [_folder, _folder.get_base_dir(), _config, _dir]:
		DirAccess.remove_absolute(path)


func _check_lights(light: LightCounter, count: int, note: String) -> void:
	_check(light.binds == count and light.releases == count and light._bound == _player.model,
			"%s: expected %d pairs, got %d/%d" % [note, count, light.binds, light.releases])
	for mesh: MeshInstance3D in _player.model.find_children("*", "MeshInstance3D", true, false):
		if not mesh.layers & light.CHARACTER:
			_check(false, note + " missing player light layer")
			return


func _gallery_button(book: Book, entry: int) -> Button:
	var body := book.find_child("PageContent", true, false) as Control
	var gallery := body.get_child(0) as Book.Roster
	gallery._cards[entry].pressed.emit()
	for frame in 4:
		await process_frame
	var button := gallery.find_child("Wardrobe", true, false) as Button
	var area := root.get_visible_rect()
	_check(area.encloses(body.get_global_rect()), "Gallery fits viewport")
	_check(button and button.is_visible_in_tree() and area.encloses(button.get_global_rect()),
			"Wardrobe entry in " + str(book.page))
	return button


func _click(button: Button) -> void:
	var event := InputEventMouseButton.new()
	event.position = button.get_global_rect().get_center()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _fit(book: Book, button: Button, style: String, expected: String) -> void:
	_check(button.text == I18n.t("career.wardrobe"), "Installed outfits enable the wardrobe label")
	button.grab_focus()
	_click(button)
	var panel := book.find_child("WardrobePanel", true, false) as WardrobePanel
	_check(paused and panel and panel._slug == SLUG, "Open fitting room for the highlighted card")
	if not panel:
		return
	_check(panel.preview == expected, "Initial preview from local preference")
	for frame in 4:
		await process_frame
	_click(panel._choices[style])
	_check(panel.preview == style, "Click the outfit row to preview it")
	for tick in 900:
		if not panel._apply.disabled and panel._ready_base:
			break
		OS.delay_msec(1)
		await process_frame
	_check(not panel._apply.disabled, "Preview ready for confirmation")
	_click(panel._apply)
	if paused:
		panel.close()
		_check(false, "Apply must dismiss the modal")
	await process_frame
	_check(not paused and book.state == Book.State.OPEN and root.gui_get_focus_owner() == button,
			"Return focus to entry without leaving the gallery")
	_check(_player.wardrobe.preferred(SLUG) == style, "Apply to the highlighted slug")


func _academy() -> bool:
	var game := (load("res://game/main/academy.tscn") as PackedScene).instantiate()
	game.get_node("Bounce").set_script(LightCounter)
	var light := game.get_node("Bounce") as LightCounter
	var book := game.get_node("Career") as Book
	_player = game.get_node("Player")
	var clothes := Wardrobe.new(_roots)
	clothes.read_preferences(_config)
	clothes.set_preferred(SLUG, "")
	clothes.set_auto_swim(false)
	_player.wardrobe = clothes
	root.add_child(game)
	for tick in 10:
		await physics_frame
	_check_lights(light, 1, "Initial campus")
	var original := _player.selected
	var target := _player.roster.find(SLUG)
	var model := _player.model
	_check(book.mount_wardrobe.is_valid() and book.portraits.wardrobe == clothes, "Shared appearance resolver")
	_key(KEY_P)
	_check(book.page == Book.Page.SWITCH and book.can_switch_runner(), "Free-roam gallery")
	if original != target:
		var base := await _gallery_button(book, original)
		if base:
			_check(base.text == I18n.t("campus.wardrobe.only"), "Gallery identifies original-only runners")
			_click(base)
			var panel := book.find_child("WardrobePanel", true, false) as WardrobePanel
			_check(paused and panel and panel._choices.size() == 1, "Base-only runner can rescan in the gallery")
			_key(KEY_ESCAPE)
			await process_frame
			_check(not paused and book.state == Book.State.OPEN and book.page == Book.Page.SWITCH,
					"Escape only dismisses the fitting room")
	var choose := await _gallery_button(book, target)
	if not choose:
		game.queue_free()
		return false
	_player.wardrobe_locked = true
	choose.pressed.emit()
	_check(not choose.visible and not paused and not book.can_change_wardrobe() and book.can_switch_runner(),
			"Appearance permission does not disable runner selection")
	_player.wardrobe_locked = false
	await _fit(book, choose, Wardrobe.SWIMSUIT, "")
	_check(_player.selected == original and _player.model == model, "Preview other runner without switching")
	_check_lights(light, 1, "Gallery-only preference")
	var disk := Wardrobe.new(_roots)
	disk.read_preferences(_config)
	_check(disk.resolve(SLUG) == Wardrobe.SWIMSUIT, "Gallery choice persists on disk")

	book.season.available = Fixture.catalog()
	book.season.save_state = Book.Season.SaveListState.EMPTY
	book.go(Book.Page.NEW)
	var start := await _gallery_button(book, Fixture.PROFILE)
	if not start:
		game.queue_free()
		return false
	var profile := book.season.available.info.to_wire()
	await _fit(book, start, "", Wardrobe.SWIMSUIT)
	_check(book.profile_id == Fixture.PROFILE and not book.season.snapshot and book.season.slots.is_empty()
			and book.season.available.info.to_wire() == profile and _player.model == model,
			"New career appearance cannot choose a runner, mutate a profile or start a save")
	_check_lights(light, 1, "Removing an outfit in New career")
	book.hide_book()
	await _settled()

	var save := Fixture.snapshot(book.season.available)
	_check(save.valid(), "Offline career fixture")
	book.season.snapshot = save
	book.season.changed.emit()
	var wire := save.view.to_wire()
	var expected := 1 + int(original != target)
	_check_lights(light, expected, "Career identity switch")
	_key(KEY_TAB)
	_key(KEY_P)
	_check(book.state == Book.State.CAMPUS and _player.selected == target and not book.can_switch_runner()
			and book.can_change_wardrobe(), "Career locks identity only")
	book.screen.open_book()
	book.inspect_runner(save.view.trainee)
	var gallery := book.find_child("PageContent", true, false).get_child(0) as Book.Roster
	for runner in save.runners:
		gallery._cards[runner].pressed.emit()
		_check(not book.can_change_wardrobe() and not gallery.find_child("Wardrobe", true, false),
				"Rivals is read-only for runner %d" % runner)
	_key(KEY_J, true)
	_check(not paused and not _player.outfit_pending, "No wardrobe shortcut in Rivals")
	# Starting a different career is still a preview even if the current
	# trainee is selected. No world replacement until campus resumes.
	book.go(Book.Page.NEW)
	start = await _gallery_button(book, Fixture.PROFILE)
	if not start:
		game.queue_free()
		return false
	await _fit(book, start, Wardrobe.SWIMSUIT, "")
	_check(_player.outfit_pending and clothes.effective.is_empty(), "Active trainee swap waits for campus physics")
	_check_lights(light, expected, "Current profile saved while campus is suspended")
	book.hide_book()
	await _settled()
	expected += 1
	_check(clothes.effective == Wardrobe.SWIMSUIT and _player.selected == target, "Dress a locked trainee")
	_check_lights(light, expected, "Both signals for one world swap")
	book.state = Book.State.WORKOUT
	_key(KEY_0)
	_check(not book.can_change_wardrobe() and not _player.outfit_pending, "No outfit hotkeys in a workout")
	book.state = Book.State.CAMPUS
	_key(KEY_0)
	await _settled()
	expected += 1
	_check(clothes.effective.is_empty() and _player.career_locked, "Campus shortcut works in career")
	_check_lights(light, expected, "Restore original on campus")
	_player.rescan_outfits()
	_player.character_changed.emit(Roster.display_name(SLUG), target + 1, _player.roster.size())
	_check_lights(light, expected, "Rescan and repeated notification")
	# An appearance-only swap must also rebind if an integration emits just that signal.
	_player._set_model(Roster.instantiate_in_world(SLUG), target)
	_player.appearance_changed.emit(SLUG, "")
	_check_lights(light, expected + 1, "Appearance-only notification")
	_check(book.season.snapshot == save and wire == save.view.to_wire() and book.season.slots.is_empty(),
			"Local wardrobe never changes career revision, runner data or saves")
	print("Gallery, career and daylight: ", light.binds, " binds, ", light.releases, " releases")
	game.queue_free()
	await process_frame
	return true
