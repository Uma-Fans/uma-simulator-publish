## Exercise the real settings UI with a private preferences file and no career service.
extends "res://tools/walk/walk_driver.gd"

const Book := preload("res://game/main/career/book.gd")
const I18n := preload("res://game/main/i18n/i18n.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const SettingsPage := preload("res://game/main/settings/settings_page.gd")
const Stage := preload("res://game/main/ui/portraits/portrait_stage.gd")

# Observe the same mix as the director, even in a checkout without local music.
class MusicProbe extends Node:
	var volume := -1.0
	var muted := false

	func set_music_mix(level: float, mute: bool) -> void:
		volume = level
		muted = mute


var music := MusicProbe.new()
var weather: Node
var book: Book
var path := "user://settings-check-%d-%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
var visual := DisplayServer.get_name() != "headless"


func _run() -> void:
	# Godot's headless display starts at 100×100. Check the actual layout
	# height so a new control cannot silently push the footer off screen.
	if not visual:
		root.size = Settings.new().window_size
	await _launcher_preferences()
	var academy := _start_game()
	academy.add_child(music)
	music.add_to_group(Settings.MUSIC_GROUP)
	weather = academy.get_node("Weather")
	book = academy.get_node("Career")
	book.settings_file = path
	book.season.save_root = path + "-unused"
	await _ticks(6)
	var orbit := book.player.orbit
	var base: float = ProjectSettings.get_setting("rendering/mesh_lod/lod_change/threshold_pixels")
	_check(Settings.mesh_threshold(540) == base and Settings.mesh_threshold(720) == base,
			"Keep the authored pixel threshold through 720p")
	_check(is_equal_approx(Settings.mesh_threshold(2006), base * 2006 / 720)
			and is_equal_approx(root.mesh_lod_threshold, Settings.mesh_threshold(root.size.y)),
			"Large windows keep the same mesh reduction distances")
	_check(I18n.language() == "zh_CN" and orbit.settings.language == "zh_CN", "Default language is Simplified Chinese")
	var start := orbit.rotation
	var point := player.position
	_check(is_equal_approx(orbit.settings.radians_per_pixel(), 0.0025), "Default turn speed is halved")
	_tap(KEY_O)
	await _settle()
	_check(book.state == Book.State.SETTINGS and not orbit.looking and root.disable_3d, "O releases the camera")
	_check(book.screen.settings._form.get_global_rect().end.y <= root.get_visible_rect().end.y - 80, "Settings fit the page")
	_pick(I18n.t("settings.memory"), Settings.MemoryTier.EXPERIMENTAL)
	var limited := book.screen.settings._form
	_check(limited._render_slider.max_value == 75 and limited._render_slider.value == 75
			and limited._aa.disabled and limited._aa.selected == Settings.AA.FXAA
			and limited._scaling.disabled and limited._scaling.selected == Settings.Scaling.BILINEAR
			and is_equal_approx(limited._preview.viewport.scaling_3d_scale, .75),
			"Experimental preview shows capped scale, bilinear scaling and FXAA")
	_pick(I18n.t("settings.memory"), Settings.MemoryTier.LOW)
	_check(limited._render_slider.max_value == 100 and limited._render_slider.value == 100
			and not limited._aa.disabled and limited._aa.selected == Settings.AA.TAA
			and not limited._scaling.disabled, "Leaving Experimental restores the draft's original choices")
	_pick(I18n.t("settings.memory"), Settings.MemoryTier.EXPERIMENTAL)
	_pick(I18n.t("settings.quality"), Settings.Quality.PERFORMANCE)
	_check(_control(I18n.t("settings.memory")).selected == Settings.MemoryTier.EXPERIMENTAL
			and book.screen.settings._status.text == I18n.t("settings.memory_limits_restart")
			and Settings.memory_tier == Settings.MemoryTier.HIGH, "Memory choice is independent of drawing quality and waits for restart")
	_check_weather_row()
	var picker: OptionButton = _control(I18n.t("settings.campus_weather"))
	_check(picker.item_count == 5 and picker.selected == Settings.CampusWeather.AUTO
			and _control(I18n.t("settings.weather_volume")).value == 70, "Campus starts on Auto with weather at 70%")
	_pick(I18n.t("settings.campus_weather"), Settings.CampusWeather.RAIN)
	_click(_control(I18n.t("settings.lightning")))
	_check(weather.lightning and not _control("闪电光效").button_pressed, "Lightning changes only on Apply")
	_control(I18n.t("settings.weather_volume")).value = 0
	_check(weather.state.mode == Settings.CampusWeather.AUTO and is_zero_approx(weather._audio.volume)
			and is_equal_approx(orbit.settings.weather_volume, 0.70), "Preview only weather volume")
	var volume: HSlider = _control(I18n.t("settings.volume"))
	_check(volume.value == 65 and not _control(I18n.t("settings.mute")).button_pressed
			and volume.min_value == 0 and volume.max_value == 100, "Music starts at 65% and spans 0–100%")
	volume.value = 0
	_check(is_zero_approx(music.volume) and not music.muted, "Zero volume previews immediately")
	volume.value = 44
	_click(_control(I18n.t("settings.mute")))
	_check(is_equal_approx(music.volume, 0.44) and music.muted
			and is_equal_approx(orbit.settings.music_volume, 0.65) and not orbit.settings.music_muted,
			"Mute previews without committing the mix")
	_key(KEY_W, true)
	_tap(KEY_R)
	_tap(KEY_H)
	_tap(KEY_G)
	_tap(KEY_P)
	_tap(KEY_B)
	await _ticks(4)
	_key(KEY_W, false)
	_check(player.position == point and book.guide.visible and book.guide.destination == -1, "No campus actions behind settings")
	var speed: HSlider = _control(I18n.t("settings.sensitivity"))
	speed.grab_focus()
	_tap(KEY_RIGHT)
	_check(speed.value == 51, "Keyboard fine adjustment")
	_click(_control(I18n.t("settings.minus", [I18n.t("settings.sensitivity").to_lower()])))
	_check(speed.value == 50, "Step down")
	speed.value = 25
	_control(I18n.t("settings.zoom")).value = 150
	_click(_control(I18n.t("settings.invert")))
	var preview := book.screen.settings._form._preview
	var centre := preview.get_global_rect().get_center()
	_mouse(centre, MOUSE_BUTTON_LEFT, true)
	var drag := InputEventMouseMotion.new()
	drag.position = centre + Vector2(100, 40)
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	drag.screen_relative = Vector2(100, 40)
	drag.relative = drag.screen_relative
	root.push_input(drag, true)
	_mouse(drag.position, MOUSE_BUTTON_LEFT, false)
	_mouse(centre, MOUSE_BUTTON_WHEEL_UP, true)
	_check(is_equal_approx(preview._arm.rotation.y, start.y - .125)
			and is_equal_approx(preview._arm.rotation.x, start.x + .05), "Preview uses draft speed and inversion")
	_check(is_equal_approx(preview._arm.spring_length, orbit.spring_length - .525), "Preview uses draft zoom")
	_check(orbit.rotation == start and orbit.settings.sensitivity == 50, "Preview leaves actual camera alone")
	_pick(I18n.t("settings.language"), I18n.LANGUAGES.find("ja"))
	await _settle()
	_check(book.screen.settings.title == "設定" and _control("マウス感度").value == 25
			and orbit.settings.language == "zh_CN", "Language preview leaves saved preferences and other edits intact")
	_check_weather_row()
	_check(_control("学園の天気").text == "雨" and _control("天気の効果音量").value == 0, "Weather draft survives a language change")
	_check(not _control("稲光").button_pressed, "Lightning draft survives a language change")
	_tap(KEY_ESCAPE)
	await _settle()
	_check(I18n.language() == "zh_CN", "Cancel restores the original UI language")
	_check(book.state == Book.State.CAMPUS and orbit.looking and not root.disable_3d
			and not FileAccess.file_exists(path), "Cancel restores play without writing")
	_check(is_equal_approx(music.volume, 0.65) and not music.muted, "Esc restores the saved mix")
	_check(is_equal_approx(weather._audio.volume, 0.70) and weather.state.mode == Settings.CampusWeather.AUTO,
			"Esc restores weather volume without applying draft weather")
	_tap(KEY_ESCAPE)
	_click(book.guide.get_node("Settings"))
	await _settle()
	_check(book.state == Book.State.SETTINGS, "Click opens settings with cursor released")
	_pick(I18n.t("settings.memory"), Settings.MemoryTier.LOW)
	_control(I18n.t("settings.sensitivity")).value = 30
	_control(I18n.t("settings.zoom")).value = 75
	_control(I18n.t("settings.volume")).value = 27
	_control(I18n.t("settings.weather_volume")).value = 42
	_pick(I18n.t("settings.campus_weather"), Settings.CampusWeather.SNOW)
	_check(_control("闪电光效").button_pressed, "Cancel retains lightning preference")
	_click(_control("闪电光效"))
	_click(_control(I18n.t("settings.mute")))
	_click(_control(I18n.t("settings.invert")))
	_control(I18n.t("settings.resolution")).value = 80
	_pick(I18n.t("settings.limit"), Settings.FRAME_LIMITS.find(60))
	_click(_control(I18n.t("settings.sync")))
	_pick(I18n.t("settings.language"), I18n.LANGUAGES.find("en"))
	await _settle()
	_check(book.screen.settings.title == "Settings", "Switch the live settings screen to English")
	_check_weather_row()
	_check(_control("Campus weather").text == "Snow" and _control("Weather volume").value == 42,
			"English weather controls retain the selection")
	_check(not _control("Lightning").button_pressed, "English lightning choice")
	_click(_control(I18n.t("settings.apply")))
	await _settle()
	_check(not orbit.looking and book.state == Book.State.CAMPUS, "Previously released cursor stays released")
	var saved := Settings.new()
	_check(saved.read_file(path) and saved.sensitivity == 30 and saved.invert_y and saved.zoom_speed == 75,
			"Reload camera preferences")
	_check(saved.language == "en" and orbit.settings.language == "en", "Save language with the rest of the draft")
	_check(not saved.lightning and not weather.lightning, "Save and apply lightning independently")
	_check(saved.requested_memory_tier == Settings.MemoryTier.LOW and Settings.memory_tier == Settings.MemoryTier.HIGH
			and orbit.settings.requested_memory_tier == Settings.MemoryTier.LOW, "Saving in the world leaves active assets unchanged")
	_check(is_equal_approx(saved.music_volume, 0.27) and saved.music_muted
			and is_equal_approx(music.volume, 0.27) and music.muted, "Reload saved music volume while muted")
	_check(saved.campus_weather == Settings.CampusWeather.SNOW and weather.state.mode == saved.campus_weather
			and is_equal_approx(saved.weather_volume, 0.42) and is_equal_approx(weather._audio.volume, saved.weather_volume),
			"Apply and reload weather while music is muted")
	_check(saved.frame_limit == 60 and not saved.vsync and saved.render_percent == 80
			and is_equal_approx(root.scaling_3d_scale, .8), "Reload display preferences")
	_check(is_equal_approx(root.mesh_lod_threshold, Settings.mesh_threshold(root.size.y)),
			"Internal resolution does not rescale geometry a second time")
	if visual:
		_check(Engine.max_fps == 60, "Apply frame limit")
	_tap(KEY_ESCAPE)
	# Real mouse input can occur between closing and reopening the page.
	# Measure only the injected motion and check that reset retains preferences.
	orbit.reset()
	var before_drag := orbit.rotation
	orbit.handle_input(drag)
	_check(is_equal_approx(orbit.rotation.y - before_drag.y, -.15) and is_equal_approx(orbit.rotation.x - before_drag.x, .06),
			"Campus uses confirmed sensitivity and inversion")
	await _window_changes()
	await _from_book()
	await _from_title()
	_legacy_preferences()
	_invalid_preferences()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("Settings: %d/%d checks passed" % [checks - failed, checks])
	quit(int(failed > 0))


func _launcher_preferences() -> void:
	for label: String in ["Graphics (2 GB)", "Adapter 2GiB", "Board 2048 MB", "GPU 2048MiB"]:
		_check(Settings.suggested_tier(label) == Settings.MemoryTier.LOW, "Explicit capacity " + label)
	for label: String in ["", "Integrated", "Series 2048", "GPU 12 GB", "GPU 4.2 GB", "Board 2", "Unknown 1 GB"]:
		_check(Settings.suggested_tier(label) == Settings.MemoryTier.HIGH, "No capacity guess for " + label)
	var current := Settings.new()
	_check(not current.read_file(path) and current.memory_source == (
			"adapter" if current.requested_memory_tier == Settings.MemoryTier.LOW else "default"),
			"First launch reports the automatic source without a saved choice")
	var page := SettingsPage.new()
	page.theme = SettingsPage.Style.academy_theme()
	root.add_child(page)
	page.setup(null, path, current)
	await _settle()
	_check(page._form._preview == null and page.find_children("*", "SubViewport", true, false).is_empty(),
			"Opening launcher settings never creates a 3D preview")
	_check(page._form.get_global_rect().end.y <= root.get_visible_rect().end.y - 80, "Launcher settings fit above footer")
	for item: OptionButton in page.find_children("*", "OptionButton", true, false):
		if item.accessibility_name == I18n.t("settings.memory"):
			item.select(Settings.MemoryTier.EXPERIMENTAL)
			item.item_selected.emit(item.selected)
			_check(page._status.text == I18n.t("settings.memory_limits") and page._draft.render_percent == 100
					and page._draft.aa == Settings.AA.TAA, "Launcher explains effective limits without changing preferences")
			if not visual:
				page._form._size_changed(page._form._sizes.find(Vector2i(1920, 1080)))
				_check(page._form._resolution.text == I18n.t("settings.pixels", [960, 540]) + " (50.0%)"
						and page._form._render_slider.value == 75 and page._draft.render_percent == 100,
						"Display the effective 1080p reduction without overwriting the preferred maximum")
				page._form._size_changed(page._form._sizes.find(Vector2i(1280, 720)))
			item.select(Settings.MemoryTier.LOW)
			item.item_selected.emit(item.selected)
			break
	page._apply()
	await _settle()
	var reload := Settings.new()
	_check(reload.read_file(path) and reload.memory_source == "saved" and reload.requested_memory_tier == Settings.MemoryTier.LOW
			and current.requested_memory_tier == reload.requested_memory_tier
			and Settings.memory_tier == reload.requested_memory_tier, "Apply launcher choice in place before loading the world")
	page.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for tier: int in Settings.MemoryTier.values():
		Settings.memory_tier = tier
		var stage := Stage.new()
		stage.thumbnail = true
		root.add_child(stage)
		_check(stage.size == [Vector2i(512, 768), Vector2i(256, 384), Vector2i(128, 192)][tier],
				"Thumbnail cache dimensions for memory tier %d" % tier)
		stage.positional_shadow_atlas_size = 4096
		current.apply_viewport(stage)
		var atlas := 1024 if tier == Settings.MemoryTier.EXPERIMENTAL else 4096
		_check(current.shadow_size() == atlas and stage.positional_shadow_atlas_size == atlas
				and current.shadows == Settings.Quality.HIGH, "Effective atlas limits for memory tier %d" % tier)
		var limited := tier == Settings.MemoryTier.EXPERIMENTAL
		var ultrawide := Vector2i(3440, 1440)
		var pixels := Vector2(ultrawide) * current.render_scale(ultrawide)
		_check(is_equal_approx(pixels.x * pixels.y, 518400.0 if limited else 3440.0 * 1440.0)
				and is_equal_approx(pixels.aspect(), 3440.0 / 1440.0),
				"Ultrawide pixel budget and aspect ratio for memory tier %d" % tier)
		_check(is_equal_approx(stage.scaling_3d_scale, .75 if limited else 1.)
				and stage.use_taa == (not limited)
				and (stage.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA) == limited,
				"Effective scale and AA for memory tier %d" % tier)
		stage.positional_shadow_atlas_size = 256
		current.apply_viewport(stage)
		_check(stage.positional_shadow_atlas_size == 256, "Never enlarge a small shadow atlas")
		if limited:
			current.scaling = Settings.Scaling.FSR2
			current.render_percent = 60
			current.apply_viewport(stage)
			_check(not current.use_fsr2() and stage.scaling_3d_mode == Viewport.SCALING_3D_MODE_BILINEAR
					and is_equal_approx(stage.scaling_3d_scale, .60) and not stage.use_taa
					and stage.screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA,
					"Experimental keeps a lower scale and avoids temporal history")
		stage.free()
	Settings.memory_tier = Settings.MemoryTier.HIGH


func _window_changes() -> void:
	var before := root.size
	var original := FileAccess.get_file_as_string(path)
	_tap(KEY_O)
	await _settle()
	var size: OptionButton = _control(I18n.t("settings.size"))
	var other := 1 if size.selected == 0 else 0
	_pick(I18n.t("settings.size"), other)
	_click(_control(I18n.t("settings.apply")))
	await _settle()
	_check(book.screen.settings._confirm != null and (not visual or root.size != before), "Test new size before saving")
	book.screen.settings._deadline = Time.get_ticks_msec()
	await _settle()
	_check(root.size == before and FileAccess.get_file_as_string(path) == original, "Timeout restores size and saved file")
	_pick(I18n.t("settings.size"), other)
	_click(_control(I18n.t("settings.apply")))
	await _settle()
	_tap(KEY_ESCAPE)
	await _settle()
	_check(root.size == before and book.state == Book.State.SETTINGS, "Esc reverts the window")
	_pick(I18n.t("settings.size"), other)
	_click(_control(I18n.t("settings.apply")))
	await _settle()
	_click(_control(I18n.t("settings.keep")))
	await _settle()
	var saved := Settings.new()
	_check(saved.read_file(path) and book.state == Book.State.CAMPUS and saved.sensitivity == 30
			and saved.window_size != before and (not visual or saved.window_size == root.size), "Confirm new size")


func _from_book() -> void:
	_tap(KEY_B)
	await _settle()
	var edit: LineEdit = book.find_children("*", "LineEdit", true, false)[0]
	edit.text = "unfinished"
	edit.grab_focus()
	_tap(KEY_O)
	_check(book.state == Book.State.OPEN, "Typing O does not interrupt a form")
	_click(_control(I18n.t("career.settings")))
	await _settle()
	_click(_control(I18n.t("settings.defaults")))
	await _settle()
	_check(_control(I18n.t("settings.sensitivity")).value == 50 and _control(I18n.t("settings.resolution")).value == 100, "Defaults preview")
	_check(is_equal_approx(music.volume, 0.65) and not music.muted, "Defaults preview the original mix")
	_check(_control(I18n.t("settings.campus_weather")).selected == Settings.CampusWeather.AUTO
			and weather.state.mode == Settings.CampusWeather.SNOW and is_equal_approx(weather._audio.volume, 0.70),
			"Restore defaults leaves the current storm alone")
	_check(I18n.language() == "zh_CN" and book.screen.settings.title == "设置", "Defaults preview Simplified Chinese")
	_click(_control(I18n.t("settings.cancel")))
	await _settle()
	# The translated book rebuilds its controls, preserving the sign-in draft.
	edit = book.find_children("*", "LineEdit", true, false)[0]
	_check(edit.is_visible_in_tree() and edit.text == "unfinished"
			and book.player.orbit.settings.sensitivity == 30, "Cancel preserves the book and committed settings")
	_check(is_equal_approx(music.volume, 0.27) and music.muted, "Cancel restores the muted mix")
	_check(is_equal_approx(weather._audio.volume, 0.42) and weather.state.mode == Settings.CampusWeather.SNOW,
			"Cancel restores custom weather volume")
	_check(I18n.language() == "en", "Cancel restores the saved language")
	_tap(KEY_ESCAPE)


func _from_title() -> void:
	book.screen.show_title()
	await _settle()
	var title := book.screen.title
	var saved := Settings.new()
	_check(root.get_visible_rect().encloses(title._language.get_global_rect()), "Title picker fits on screen")
	_pick(I18n.t("settings.language"), I18n.LANGUAGES.find("ja"))
	await _settle()
	_check(title._begin.text == "クリックで開始" and saved.read_file(path) and saved.language == "ja"
			and saved.sensitivity == 30, "Title saves Japanese without changing camera preferences")
	_tap(KEY_O)
	await _settle()
	_pick(I18n.t("settings.language"), I18n.LANGUAGES.find("zh_CN"))
	await _settle()
	_check(title._begin.text == "点击开始", "Preview refreshes the covered title")
	_tap(KEY_ESCAPE)
	await _settle()
	_check(title.visible and title._begin.text == "クリックで開始" and title._language.text == "日本語",
			"Cancel restores the title language and native selector")


func _legacy_preferences() -> void:
	var file := ConfigFile.new()
	file.set_value("camera", "sensitivity", 47)
	file.set_value("display", "render_percent", 70)
	file.set_value("audio", "other", "keep")
	file.set_value("custom", "option", 15)
	file.save(path)
	var loaded := Settings.new()
	loaded.language = "ja"
	loaded.requested_memory_tier = Settings.MemoryTier.EXPERIMENTAL
	loaded.campus_weather = Settings.CampusWeather.RAIN
	loaded.weather_volume = 0.0
	_check(loaded.read_file(path) and loaded.language == "zh_CN", "Old files without language use Simplified Chinese")
	_check(loaded.memory_source != "saved" and loaded.requested_memory_tier == Settings.suggested_tier(RenderingServer.get_video_adapter_name()),
			"Legacy preferences use device suggestion until a choice is saved")
	_check(loaded.sensitivity == 47 and loaded.render_percent == 70
			and is_equal_approx(loaded.music_volume, 0.65) and not loaded.music_muted, "Old settings use music defaults")
	_check(loaded.campus_weather == Settings.CampusWeather.AUTO and is_equal_approx(loaded.weather_volume, 0.70),
			"Old settings use Auto and the default weather volume")
	loaded.music_muted = true
	var merged := ConfigFile.new()
	_check(loaded.save_file(path) == OK and merged.load(path) == OK and merged.get_value("audio", "music_muted")
			and merged.get_value("audio", "other", "") == "keep" and merged.get_value("custom", "option", 0) == 15,
			"Saving music preserves unrelated preferences")


func _invalid_preferences() -> void:
	var file := ConfigFile.new()
	file.set_value("general", "language", "invalid")
	file.set_value("general", "campus_weather", 99)
	file.set_value("graphics", "memory_tier", 99)
	file.set_value("camera", "sensitivity", -5)
	file.set_value("camera", "invert_y", "wrong type")
	file.set_value("display", "window_size", Vector2i(-1, 0))
	file.set_value("display", "frame_limit", 1)
	file.set_value("display", "render_percent", 999)
	file.set_value("audio", "music_volume", 1.5)
	file.set_value("audio", "music_muted", "false")
	file.set_value("audio", "weather_volume", -0.5)
	file.save(path)
	var loaded := Settings.new()
	_check(loaded.read_file(path) and loaded.sensitivity == Settings.MIN_SENSITIVITY and not loaded.invert_y
			and loaded.window_size == Vector2i(1280, 720) and loaded.render_percent == 100
			and loaded.frame_limit == 0, "Invalid preferences produce safe values")
	_check(loaded.language == "zh_CN", "Unsupported language selects Simplified Chinese")
	_check(loaded.memory_source != "saved" and loaded.requested_memory_tier == Settings.suggested_tier(RenderingServer.get_video_adapter_name()),
			"Invalid memory tier cannot select an out-of-range asset path")
	_check(loaded.music_volume == 1.0 and not loaded.music_muted, "Clamp volume and reject malformed mute values")
	_check(loaded.campus_weather == Settings.CampusWeather.AUTO and loaded.weather_volume == 0.0,
			"Reject invalid weather choice and clamp weather volume")
	file.set_value("general", "campus_weather", "Snow")
	file.set_value("audio", "weather_volume", NAN)
	file.save(path)
	_check(loaded.read_file(path) and loaded.campus_weather == Settings.CampusWeather.AUTO
			and is_equal_approx(loaded.weather_volume, 0.70), "Ignore mistyped mode and non-finite volume")


func _check_weather_row() -> void:
	var mode := _control(I18n.t("settings.campus_weather")).get_global_rect()
	var level := _control(I18n.t("settings.weather_volume")).get_global_rect()
	var bounds := book.screen.settings._form.get_global_rect()
	_check(bounds.encloses(mode) and bounds.encloses(level) and not mode.intersects(level)
			and bounds.end.y <= root.get_visible_rect().end.y - 80 and bounds.end.x <= root.get_visible_rect().end.x,
			"Weather controls fit above the footer in " + I18n.language())


func _settle() -> void:
	for i in 5:
		await process_frame


func _control(label: String) -> Control:
	for control: Control in book.find_children("*", "Control", true, false):
		if control.is_visible_in_tree() and (control.accessibility_name == label
				or (control is Button and control.text == label)):
			return control
	_check(false, "Missing control " + label)
	return null


func _pick(label: String, index: int) -> void:
	var dropdown: OptionButton = _control(label)
	dropdown.select(index)
	dropdown.item_selected.emit(index)


func _click(item: Control) -> void:
	var point := item.get_global_rect().get_center()
	_mouse(point, MOUSE_BUTTON_LEFT, true)
	_mouse(point, MOUSE_BUTTON_LEFT, false)


func _mouse(point: Vector2, index: MouseButton, down: bool) -> void:
	var button := InputEventMouseButton.new()
	button.position = point
	button.button_index = index
	button.pressed = down
	root.push_input(button, true)
