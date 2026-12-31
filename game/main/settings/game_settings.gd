## Device preferences shared by the campus, training and races.
## The settings page edits a duplicate and previews language and audio without changing the saved mix.
extends Resource

enum Quality { HIGH, BALANCED, PERFORMANCE }
enum MemoryTier { HIGH, LOW, EXPERIMENTAL }
enum AA { TAA, FXAA }
enum Scaling { BILINEAR, FSR2 }
enum CampusWeather { AUTO, CLEAR, CLOUDY, RAIN, SNOW }

const I18n := preload("res://game/main/i18n/i18n.gd")
# Stable benchmark identifiers. The settings form supplies their localized labels.
const PRESETS := ["High", "Balanced", "Performance"]
const CAMPUS_GROUP := &"campus_graphics"
const MUSIC_GROUP := &"academy_music"
const WEATHER_GROUP := &"academy_weather"
const WEATHER_AUDIO_GROUP := &"academy_weather_audio"
const DEFAULT_MUSIC_VOLUME := 0.65
const DEFAULT_WEATHER_VOLUME := 0.70
const EXPERIMENTAL_ATLAS_SIZE := 1024
const EXPERIMENTAL_PIXELS := 960 * 540
const FRAME_LIMITS := [0, 30, 60, 90, 120, 144, 165, 240]
const MIN_SENSITIVITY := 5
const MAX_SENSITIVITY := 150
const MODES := [Window.MODE_WINDOWED, Window.MODE_MAXIMIZED, Window.MODE_EXCLUSIVE_FULLSCREEN]
const SIZES := [
	Vector2i(960, 540), Vector2i(1024, 576), Vector2i(1024, 768), Vector2i(1152, 648),
	Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1366, 768), Vector2i(1440, 900),
	Vector2i(1600, 900), Vector2i(1680, 1050), Vector2i(1920, 1080), Vector2i(1920, 1200),
	Vector2i(2560, 1440), Vector2i(2560, 1600), Vector2i(3200, 1800), Vector2i(3840, 2160),
]

# The launcher sets this before loading any world resources. A pending
# change in an existing world must not mix two sets of campus assets.
static var memory_tier: int = MemoryTier.HIGH

# Diagnostic only. Never persist the adapter name or a previous launch's source.
var memory_source := "default"
@export var requested_memory_tier := MemoryTier.HIGH
@export var language := I18n.DEFAULT
@export var sensitivity := 50
@export var invert_y := false
@export var zoom_speed := 100
@export_range(0.0, 1.0, 0.01) var music_volume := DEFAULT_MUSIC_VOLUME
@export var music_muted := false
@export var campus_weather := CampusWeather.AUTO
@export var lightning := true
@export_range(0.0, 1.0, 0.01) var weather_volume := DEFAULT_WEATHER_VOLUME
@export var window_mode := Window.MODE_WINDOWED
@export var window_size := Vector2i(1280, 720)
@export var render_percent := 100
@export var quality := Quality.HIGH
@export var shadows := Quality.HIGH
@export var lighting := Quality.HIGH
@export var mirrors := Quality.HIGH
@export var aa := AA.TAA
@export var scaling := Scaling.BILINEAR
@export var frame_limit := 0
@export var vsync := true


func radians_per_pixel() -> float:
	# 100% reproduces the original camera. Use physical mouse motion at every resolution.
	return 0.005 * sensitivity / 100.0


func look_delta(motion: Vector2) -> Vector2:
	return Vector2(motion.x, -motion.y if invert_y else motion.y) * radians_per_pixel()


func zoom_delta(button: MouseButton) -> float:
	return (-0.35 if button == MOUSE_BUTTON_WHEEL_UP else 0.35) * zoom_speed / 100.0


func set_preset(tier: Quality) -> void:
	quality = tier
	shadows = tier
	lighting = tier
	mirrors = tier
	aa = AA.FXAA if tier == Quality.PERFORMANCE else AA.TAA
	scaling = Scaling.BILINEAR


static func _choice(file: ConfigFile, key: String, options: Dictionary, fallback: int) -> int:
	var value: Variant = file.get_value("graphics", key, fallback)
	return value if value is int and options.values().has(value) else fallback


## Godot's memory counters report allocations, not the adapter's capacity.
## Only trust an explicit size in the device name. Model numbers and
## integrated/discrete classifications can describe several configurations.
static func suggested_tier(adapter: String) -> MemoryTier:
	var capacity := RegEx.create_from_string(r"(?i)(?<![\w.])(?:2\s*Gi?B|2048\s*Mi?B)\b")
	return MemoryTier.LOW if capacity.search(adapter) else MemoryTier.HIGH


func read_file(path: String) -> bool:
	language = I18n.DEFAULT
	campus_weather = CampusWeather.AUTO
	lightning = true
	weather_volume = DEFAULT_WEATHER_VOLUME
	requested_memory_tier = suggested_tier(RenderingServer.get_video_adapter_name())
	memory_source = "adapter" if requested_memory_tier == MemoryTier.LOW else "default"
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return false
	var preferred: Variant = file.get_value("general", "language", I18n.DEFAULT)
	if preferred is String and preferred in I18n.LANGUAGES:
		language = preferred
	var weather: Variant = file.get_value("general", "campus_weather", CampusWeather.AUTO)
	if weather is int and weather in CampusWeather.values():
		campus_weather = weather as CampusWeather
	var light: Variant = file.get_value("general", "lightning", true)
	if light is bool:
		lightning = light
	var saved_tier := _choice(file, "memory_tier", MemoryTier, -1)
	if saved_tier >= 0:
		requested_memory_tier = saved_tier as MemoryTier
		memory_source = "saved"
	set_preset(_choice(file, "quality", Quality, Quality.HIGH) as Quality)
	shadows = _choice(file, "shadows", Quality, shadows) as Quality
	lighting = _choice(file, "lighting", Quality, lighting) as Quality
	mirrors = _choice(file, "mirrors", Quality, mirrors) as Quality
	aa = _choice(file, "aa", AA, aa) as AA
	scaling = _choice(file, "scaling", Scaling, scaling) as Scaling
	var speed: Variant = file.get_value("camera", "sensitivity", sensitivity)
	var zoom: Variant = file.get_value("camera", "zoom_speed", zoom_speed)
	var invert: Variant = file.get_value("camera", "invert_y", invert_y)
	var volume: Variant = file.get_value("audio", "music_volume", DEFAULT_MUSIC_VOLUME)
	var muted: Variant = file.get_value("audio", "music_muted", false)
	var effects: Variant = file.get_value("audio", "weather_volume", DEFAULT_WEATHER_VOLUME)
	var mode: Variant = file.get_value("display", "window_mode", window_mode)
	var pixels: Variant = file.get_value("display", "window_size", window_size)
	var percent: Variant = file.get_value("display", "render_percent", render_percent)
	var cap: Variant = file.get_value("display", "frame_limit", frame_limit)
	var sync: Variant = file.get_value("display", "vsync", vsync)
	if speed is int:
		sensitivity = clampi(speed, MIN_SENSITIVITY, MAX_SENSITIVITY)
	if zoom is int:
		zoom_speed = clampi(zoom, 25, 200)
	if invert is bool:
		invert_y = invert
	music_volume = DEFAULT_MUSIC_VOLUME
	if (volume is float or volume is int) and is_finite(volume):
		music_volume = clampf(volume, 0.0, 1.0)
	music_muted = muted is bool and muted
	if (effects is float or effects is int) and is_finite(effects):
		weather_volume = clampf(effects, 0.0, 1.0)
	if mode is int and mode in MODES:
		window_mode = mode
	if pixels is Vector2i and pixels.x >= 640 and pixels.y >= 360:
		window_size = pixels
	if percent is int:
		render_percent = clampi(percent, 50, 100)
	if cap is int and cap in FRAME_LIMITS:
		frame_limit = cap
	if sync is bool:
		vsync = sync
	return true


func save_file(path: String) -> Error:
	var file := ConfigFile.new()
	# Merge into an existing config so unknown preferences survive an upgrade.
	if FileAccess.file_exists(path):
		var error := file.load(path)
		if error != OK:
			return error
	file.set_value("general", "language", language)
	file.set_value("general", "campus_weather", campus_weather)
	file.set_value("general", "lightning", lightning)
	file.set_value("camera", "sensitivity", sensitivity)
	file.set_value("camera", "zoom_speed", zoom_speed)
	file.set_value("camera", "invert_y", invert_y)
	file.set_value("audio", "music_volume", music_volume)
	file.set_value("audio", "music_muted", music_muted)
	file.set_value("audio", "weather_volume", weather_volume)
	file.set_value("display", "window_mode", window_mode)
	file.set_value("display", "window_size", window_size)
	file.set_value("display", "render_percent", render_percent)
	file.set_value("display", "frame_limit", frame_limit)
	file.set_value("display", "vsync", vsync)
	file.set_value("graphics", "memory_tier", requested_memory_tier)
	file.set_value("graphics", "quality", quality)
	file.set_value("graphics", "shadows", shadows)
	file.set_value("graphics", "lighting", lighting)
	file.set_value("graphics", "mirrors", mirrors)
	file.set_value("graphics", "aa", aa)
	file.set_value("graphics", "scaling", scaling)
	return file.save(path)


func apply_music(view: Viewport) -> void:
	for director in view.get_tree().get_nodes_in_group(MUSIC_GROUP):
		if director.get_viewport() == view:
			director.set_music_mix(music_volume, music_muted)


## Preview only the level. Changing a draft must not start a storm or erase ground history.
func apply_weather_volume(view: Viewport) -> void:
	for audio in view.get_tree().get_nodes_in_group(WEATHER_AUDIO_GROUP):
		if audio.get_viewport() == view:
			audio.volume = weather_volume


func sync_window(window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if window.mode == Window.MODE_WINDOWED:
		window_size = window.size
	if window.mode == Window.MODE_FULLSCREEN:
		window_mode = Window.MODE_EXCLUSIVE_FULLSCREEN
	elif window.mode in MODES:
		window_mode = window.mode


static func available_size(window: Window) -> Vector2i:
	if DisplayServer.get_name() == "headless":
		return Vector2i(1920, 1080)
	# Measure both sides of the frame on the same native surface. During
	# preview the logical viewport can be smaller than its host window.
	var client := DisplayServer.window_get_size(window.get_window_id())
	var frame := (window.get_size_with_decorations() - client).max(Vector2i.ZERO)
	var usable := DisplayServer.screen_get_usable_rect(window.current_screen).size - frame
	return usable if usable.x > 0 and usable.y > 0 else window.size


func fit_window_size(limit: Vector2i) -> void:
	if window_size.x > limit.x or window_size.y > limit.y:
		window_size = Vector2i(1280, 720).min(limit)


func apply_window(window: Window) -> void:
	if DisplayServer.get_name() == "headless":
		return
	window.mode = window_mode
	if window_mode == Window.MODE_WINDOWED and window.mode == Window.MODE_WINDOWED:
		fit_window_size(available_size(window))
		window.size = window_size
		window.move_to_center()


static func render_limit(tier: int) -> int:
	return 75 if tier == MemoryTier.EXPERIMENTAL else 100


## Apply one scale to both axes. The budget is an area so wider displays
## keep their aspect ratio, and a smaller player preference still wins.
func render_scale(pixels: Vector2i, tier: int = memory_tier) -> float:
	var scale := mini(render_percent, render_limit(tier)) / 100.0
	if tier == MemoryTier.EXPERIMENTAL and pixels.x > 0 and pixels.y > 0:
		# Godot clamps Viewport.scaling_3d_scale to at least 0.1.
		scale = clampf(sqrt(float(EXPERIMENTAL_PIXELS) / (pixels.x * pixels.y)), 0.1, scale)
	return scale


func use_fsr2(tier: int = memory_tier) -> bool:
	return tier != MemoryTier.EXPERIMENTAL and scaling == Scaling.FSR2 and render_percent < 100 \
			and RenderingServer.get_current_rendering_method() == "forward_plus"


func lod_threshold(height: int) -> float:
	return mesh_threshold(height) * [1.0, 1.2, 1.5][quality]


## Safe for the isolated race and settings viewports.
func apply_viewport(view: Viewport, tier: int = memory_tier) -> void:
	var experimental := tier == MemoryTier.EXPERIMENTAL
	if experimental and view.positional_shadow_atlas_size > EXPERIMENTAL_ATLAS_SIZE:
		view.positional_shadow_atlas_size = EXPERIMENTAL_ATLAS_SIZE
	var temporal := use_fsr2(tier)
	var fxaa := experimental or aa == AA.FXAA
	view.use_taa = not temporal and not fxaa
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if not temporal and fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if temporal else Viewport.SCALING_3D_MODE_BILINEAR
	resize_viewport(view, tier)


func resize_viewport(view: Viewport, tier: int = memory_tier) -> void:
	var scale := render_scale(view.size, tier)
	if not is_equal_approx(view.scaling_3d_scale, scale):
		view.scaling_3d_scale = scale
	view.mesh_lod_threshold = lod_threshold(view.size.y)


func shadow_size() -> int:
	if memory_tier == MemoryTier.EXPERIMENTAL:
		return EXPERIMENTAL_ATLAS_SIZE
	return 4096 if shadows == Quality.HIGH else 2048


## Directional atlas is global. Only switch on commit or when entering/leaving a world.
func apply_shadows() -> void:
	if DisplayServer.get_name() != "headless":
		RenderingServer.directional_shadow_atlas_set_size(shadow_size(), true)


func apply_campus(view: Viewport) -> void:
	apply_viewport(view)
	apply_shadows()
	for campus in view.get_tree().get_nodes_in_group(CAMPUS_GROUP):
		if campus.get_viewport() == view:
			campus.apply_quality(self)
	for weather in view.get_tree().get_nodes_in_group(WEATHER_GROUP):
		if weather.get_viewport() == view:
			weather.apply_weather(self)


func apply_graphics(window: Window) -> void:
	apply_campus(window)
	apply_frame_limits()


func apply_frame_limits() -> void:
	if DisplayServer.get_name() != "headless":
		Engine.max_fps = frame_limit
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)


static func mesh_threshold(height: int) -> float:
	# The academy's reduction distances were authored at 720p. Godot uses
	# output pixels for mesh selection even when 3D is rendered at 50%.
	# Keep the same distances on larger displays and the original pixel
	# threshold on smaller ones. Read the baseline afresh on each resize.
	var base: float = ProjectSettings.get_setting("rendering/mesh_lod/lod_change/threshold_pixels")
	return base * maxf(1.0, height / 720.0)
