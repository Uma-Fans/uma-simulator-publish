## The preview shares the campus world but has its own collision arm and camera.
## Moving it never changes the player's heading, activity framing or zoom.
extends Panel

const I18n := preload("res://game/main/i18n/i18n.gd")
const UI := preload("res://game/main/ui/shared/widgets.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")

var _source: SpringArm3D
var _draft: Settings
var _arm := SpringArm3D.new()
var viewport := SubViewport.new()


func setup(orbit: SpringArm3D, draft: Settings) -> void:
	_source = orbit
	_draft = draft
	name = "CameraPreview"
	custom_minimum_size.y = 170
	mouse_default_cursor_shape = CURSOR_DRAG
	add_theme_stylebox_override("panel", UI.Style.box(UI.WHITE, 12))
	clip_children = CLIP_CHILDREN_ONLY
	viewport.use_occlusion_culling = get_viewport().use_occlusion_culling
	viewport.gui_disable_input = true
	add_child(viewport)
	_arm.shape = orbit.shape
	_arm.margin = orbit.margin
	_arm.collision_mask = orbit.collision_mask
	viewport.add_child(_arm)
	_reset()
	var camera := Camera3D.new()
	var original: Camera3D = orbit.get_node("Camera")
	camera.near = original.near
	camera.far = original.far
	camera.fov = original.fov
	_arm.add_child(camera)
	var view := TextureRect.new()
	view.texture = viewport.get_texture()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.mouse_filter = MOUSE_FILTER_IGNORE
	view.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(view)
	resized.connect(_resize)
	_resize()
	draft.apply_viewport(viewport, draft.requested_memory_tier)
	var caption := UI.tag(self, I18n.t("settings.preview_tip"), UI.INK, Color("fffdf7ed"))
	caption.get_parent().mouse_filter = MOUSE_FILTER_IGNORE
	caption.get_parent().set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, 10)
	var reset := UI.button(self, "", _reset, UI.Tone.LIGHT, false, UI.Icons.mark("reset"), 19)
	reset.tooltip_text = I18n.t("settings.recenter")
	reset.accessibility_name = reset.tooltip_text
	reset.custom_minimum_size.y = 36
	reset.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 9)


func _resize() -> void:
	viewport.size = Vector2i(size).max(Vector2i(2, 2))
	_draft.resize_viewport(viewport, _draft.requested_memory_tier)


func _reset() -> void:
	_arm.global_transform = _source.global_transform
	_arm.spring_length = _source.spring_length


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var turn := _draft.look_delta(event.screen_relative)
		_arm.rotation.y -= turn.x
		_arm.rotation.x = clampf(_arm.rotation.x - turn.y, -1.15, 0.36)
	elif event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_arm.spring_length = clampf(_arm.spring_length + _draft.zoom_delta(event.button_index), 1.8, 7.5)
		accept_event()
