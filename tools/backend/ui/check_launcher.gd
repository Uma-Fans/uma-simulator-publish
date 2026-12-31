## Exercise the real cold launcher, one temporary local server and one save.
## -- --new covers a confirmed creation. The default loses the server reply.
## -- --missing uses an isolated install without campus data.
## Add --experimental to exercise the compact campus and save handoff.
extends SceneTree

const Client := preload("res://game/main/apis/transport.gd")
const Season := preload("res://game/main/career/state/season.gd")
const I18n := preload("res://game/main/i18n/i18n.gd")
const Regions := preload("res://game/main/campus/region_index.gd")
const Page := preload("res://game/main/career/desk_ui.gd").Page


class InterruptedClient extends Client:
	var withhold := true
	var incompatible := false
	var starts := {}

	func _request(url: String, headers: PackedStringArray, payload: String, method := HTTPClient.METHOD_POST) -> Array:
		var reply := await super._request(url, headers, payload, method)
		if not reply.is_empty() and reply[1] == 200:
			match url.get_file():
				Season.Start.ROUTE:
					# A receipted command may retry the very same request ID.
					starts[JSON.parse_string(payload).requestId] = true
					if withhold:
						return [HTTPRequest.RESULT_NO_RESPONSE, 0, PackedStringArray(), PackedByteArray()]
				Season.Resume.ROUTE:
					if incompatible:
						reply[3] = "{}".to_utf8_buffer()
		return reply


var _launcher: Control
var _season: Season
var _client := InterruptedClient.new()
var _directory := "user://launcher-check-" + Client.random_id()
var _failed := 0
var _checks := 0
var _cancelled := 0
var _errors := 0
var _ready := 0
var _models := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		push_error(label)


func _press(key: String) -> void:
	for button: Button in _launcher.career.find_children("*", "Button", true, false):
		if button.text == I18n.t(key) and button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			return
	_check(false, "Missing button " + key)


func _idle() -> void:
	var end := Time.get_ticks_msec() + 60000
	while current_scene == _launcher and (_launcher.loading or _launcher.career.busy) and Time.get_ticks_msec() < end:
		await process_frame
	# Let previously queued pages, resources and the launcher leave the tree.
	await process_frame
	await process_frame
	_check(Time.get_ticks_msec() < end, "Timed out waiting for launcher")


func _light() -> void:
	_check(_launcher.career.visible and not _launcher.career.portraits, "No gallery on account screens")
	_check_assets()


func _check_assets() -> void:
	for path in [Regions.TINY_BASE, Regions.TINY_ENV, Regions.ROOT + "window_tiny.res",
			Regions.BASE, Regions.SOURCE, Regions.ROOT + "window_faces.res", Regions.ROOT + "window_low.res",
			"res://game/main/academy.tscn", "res://art/academy-summer/daylight.hdr"]:
		_check(not ResourceLoader.has_cached(path), "Unexpected retained asset " + path)
	for key in Regions.SURFACES:
		_check(not ResourceLoader.has_cached(Regions.surface_path(key)), "Surface still loaded " + key)


func _run() -> void:
	_client.withhold = "--new" not in OS.get_cmdline_user_args()
	node_added.connect(func(node: Node) -> void:
		if node.name == "Player" and node.has_signal("character_changed"):
			node.character_changed.connect(func(_label: String, _index: int, _count: int) -> void: _models += 1))
	_launcher = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	_launcher.settings_file = _directory.path_join("settings.cfg")
	_season = _launcher.season
	_season.client.free()
	_season.client = _client
	_season.save_root = _directory
	_launcher.entry_cancelled.connect(func() -> void: _cancelled += 1)
	_launcher.entry_failed.connect(func(_error: Error) -> void: _errors += 1)
	_launcher.world_ready.connect(func(world: Node) -> void:
		_ready += 1
		_check(world == current_scene and world.is_node_ready(), "Signal before completed scene handoff")
		_check(_models == 1, "Only one player model at handoff"))
	root.add_child(_launcher)
	current_scene = _launcher
	await process_frame
	if "--experimental" in OS.get_cmdline_user_args():
		_launcher.settings.requested_memory_tier = Regions.Settings.MemoryTier.EXPERIMENTAL
		_launcher.settings.memory_source = "test"
	_launcher.open_career()
	var desk: CanvasLayer = _launcher.career
	_check(desk.page == Page.SIGN_IN, "Sign in before entry")
	# This URL fails local validation before making any network request.
	await desk.perform(_season.connect_remote.bind("invalid", "", "", false), Page.SAVES)
	_check(not _season.available and _season.last_error == "career.server.https", "Invalid remote server rejected")
	_light()
	_press("career.choose_save")
	_press("career.pages.open_local")
	await _idle()
	var pid := _season.local.child_pid
	_check(desk.page == Page.SAVES and _season.save_state == Season.SaveListState.EMPTY and pid > 0,
			"Open isolated local careers. " + _season.last_error)
	_light()
	if _season.available:
		if "--missing" in OS.get_cmdline_user_args():
			await _missing_map(desk)
		else:
			await _enter(desk, pid)
	await _finish(pid)


func _missing_map(desk: CanvasLayer) -> void:
	desk.choose(106701)
	_press("career.pages.start")
	await _idle()
	_check(_errors == 1 and _client.starts.is_empty(), "A missing map must block creation")
	if _errors != 1:
		return
	_check_assets()
	_launcher.open_settings()
	_launcher.settings_page.cancel()
	await process_frame
	_check(desk.visible and desk.profile_id == 106701, "Return from failure through settings")
	_press("career.pages.start")
	await _idle()
	_launcher.cancel_entry()
	await process_frame
	_check(_errors == 2 and _client.starts.is_empty() and desk.visible, "A retry does not create a save")
	_check(await _season.list_saves() and _season.slots.is_empty(), "No remote save after failed map checks")


func _enter(desk: CanvasLayer, pid: int) -> void:
	var preferences: Resource = _launcher.settings
	var token := _client.token
	desk.choose(106701)
	var gallery: Control = desk.find_child("PageContent", true, false).get_child(0)
	gallery._search.text = "test"
	_press("career.pages.start")
	_check(_launcher.loading and not desk.portraits, "Release portraits before map preparation")
	await process_frame
	_launcher.cancel_entry()
	await _idle()
	_check_assets()
	gallery = desk.find_child("PageContent", true, false).get_child(0)
	_check(_cancelled == 1 and _client.starts.is_empty() and desk.profile_id == 106701 and gallery._search.text == "test",
			"Cancel preserves the draft without creating a career")
	_press("career.pages.start")
	desk.start_save()
	await _idle()
	_check(_client.starts.size() == 1, "A double click must submit only one creation")
	if _client.withhold and current_scene == _launcher and _client.starts.size() == 1:
		_check(_errors == 1 and not _season.snapshot and _season.save_state == Season.SaveListState.FAILED,
				"Lost reply requires refresh")
		_light()
		_press("career.refresh_careers")
		await _idle()
		_check(_season.slots.size() == 1 and desk.page == Page.SAVES, "Only one career in refreshed list")
		_light()
		_client.incompatible = true
		_press("career.pages.open")
		await _idle()
		_check(_errors == 2 and not _season.snapshot, "Incompatible response stops entry")
		_light()
		_client.incompatible = false
		_press("career.refresh_careers")
		await _idle()
		_press("career.pages.open")
		await _idle()
	_check(_ready == 1 and current_scene != _launcher, "Reach the campus once")
	if _ready != 1:
		return
	var book := current_scene.get_node("Career")
	_check(book.season == _season and _client.token == token and _season.local.child_pid == pid and OS.is_process_running(pid),
			"Keep session and owned local process alive across scene switch")
	_check(book.page == Page.TODAY and book.player.career_locked and _season.snapshot.view.turn == 1,
			"Open Today with the correct career active")
	_check(book.player.orbit.settings == preferences and book.settings_file == _directory.path_join("settings.cfg"),
			"Keep preferences and isolated settings path")
	_check(await _season.list_saves() and _season.slots.size() == 1
			and _season.slots[0].careerId == _season.snapshot.view.careerId, "Only one save after handoff")
	var player: CharacterBody3D = book.player
	var trainee := _season.snapshot.profile(_season.snapshot.view.trainee).slug
	_check(player.model != null and player.selected == player.roster.find(trainee), "Saved trainee or practice rig")
	book.hide_book()
	_check(player.can_process() and player.orbit.looking and not root.disable_3d, "Restore camera and campus input")
	book.show_book()
	await book.change_server()
	book.hide_book()
	await process_frame
	_check(not player.career_locked and player.model != null and player.selected == (-1 if player.roster.is_empty() else 0),
			"Restore free-roam selection after leaving a career")
	_check(player.can_process() and player.orbit.looking and not root.disable_3d and book.guide.career_turn == 0,
			"Restore free-roam controls and HUD")


func _finish(pid: int) -> void:
	current_scene.queue_free()
	await process_frame
	await process_frame
	var end := Time.get_ticks_msec() + 6000
	while pid > 0 and OS.is_process_running(pid) and Time.get_ticks_msec() < end:
		await create_timer(.1).timeout
	var stopped := pid <= 0 or not OS.is_process_running(pid)
	_check(stopped and not is_instance_valid(_season), "Closing the scene releases the session and stops Java")
	var path := ProjectSettings.globalize_path(_directory)
	if stopped and DirAccess.dir_exists_absolute(path):
		for file in DirAccess.get_files_at(path):
			DirAccess.remove_absolute(path.path_join(file))
		DirAccess.remove_absolute(path)
	print("Launcher careers: %d/%d passed" % [_checks - _failed, _checks])
	quit(int(_failed > 0))
