## Shared by the campus and galleries. Candidates live only in this viewport.
## The optional gallery slug never changes the player's selected runner.
extends ColorRect

signal applied(slug: String, style_id: String)

const I18n := preload("res://game/main/i18n/i18n.gd")
const UI := preload("res://game/main/ui/shared/widgets.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Wardrobe := preload("res://game/main/player/wardrobe.gd")
const Preview := preload("res://game/main/ui/wardrobe/wardrobe_preview.gd")
const Studio := preload("res://game/main/ui/portraits/portrait_studio.gd")
const CATEGORIES := ["campus.wardrobe.all", "campus.wardrobe.school", "campus.wardrobe.sports",
		"campus.wardrobe.casual", "campus.wardrobe.races"]
const POINTER := -5
const HANGER := '<path d="M24 17a8 8 0 1 1 12 7l-4 3v4L7 46q-5 5 2 6h46q7-1 2-6L32 31" fill="none" stroke="#b4205a" stroke-width="8" stroke-linejoin="round" stroke-linecap="round"/><path d="M24 16a8 8 0 1 1 12 7l-4 3v4L7 45q-5 5 2 6h46q7-1 2-6L32 30" fill="none" stroke="#ff74ac" stroke-width="4" stroke-linejoin="round" stroke-linecap="round"/>'

var preview := ""
var _slug: String
var _player: CharacterBody3D
var _wardrobe: Wardrobe
var _studio := Studio.new()
var _view := Preview.new()
var _prior_pause: bool
var _prior_focus: Control
var _resumed := false
var _list: VBoxContainer
var _filter := Wardrobe.Category.ALL
var _apply: Button
var _swim: Button
var _nameplate: Label
var _shown_style := ""
var _captions: Dictionary[Control, String] = {}
var _runner: Label
var _category: OptionButton
var _note: Label
var _count: Label
var _compare: Button
var _choices := {}
var _generation := 0
var _candidate: Callable
var _loaded := ""
var _current: String
var _ready_base := false
var _hanger := Style.vector(HANGER, 24)


static func open(parent: Node, player: CharacterBody3D, slug := "") -> Control:
	if player.wardrobe_locked or (player.selected < 0 and slug.is_empty()):
		return null
	return open_gallery(parent, player.wardrobe, player.roster[player.selected] if slug.is_empty() else slug, player)


# A new career can choose an outfit before the campus player exists.
static func open_gallery(parent: Node, wardrobe: Wardrobe, slug: String, player: CharacterBody3D = null) -> Control:
	var panel := new()
	panel.name = "WardrobePanel"
	panel._player = player
	panel._slug = slug
	panel._wardrobe = wardrobe
	panel._prior_focus = parent.get_viewport().gui_get_focus_owner()
	panel._prior_pause = parent.get_tree().paused
	var layer := CanvasLayer.new()
	layer.layer = 40
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)
	layer.add_child(panel)
	return panel


func _ready() -> void:
	if _player:
		_player.orbit.hold_pointer(POINTER, true)
	get_tree().paused = true
	theme = Style.academy_theme()
	color = Color("312738a6")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_studio.wardrobe = _wardrobe
	add_child(_studio)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var sheet := UI.card(center, Style.CREAM, 18, false, 14)
	sheet.custom_minimum_size = Vector2(914, 566)
	var top := UI.heading(sheet, Style.vector(HANGER), "", 24)
	_caption(top.get_child(1), "campus.wardrobe.title")
	UI.stretch(top)
	_caption(UI.tag(top, ""), "campus.wardrobe.local")
	var sides := UI.row(sheet, 16)
	UI.expand(sides, true)
	_preview_controls(sides)
	_outfit_controls(sides)
	_current = _wardrobe.resolve(_slug)
	_studio.request_live(_slug, _current, _base_loaded)
	_refresh()
	_select(_current)
	I18n.events.language_changed.connect(_language_changed)


# Update the controls in place so a language preview keeps the current outfit,
# camera, pose, held comparison, swim toggle and in-flight model requests.
func _caption(control: Control, key: String) -> void:
	_captions[control] = key
	var value := I18n.t(key)
	if control is Button:
		control.text = value
		control.accessibility_name = value
	elif control is Label:
		control.text = value


func _language_changed() -> void:
	for item in _captions:
		_caption(item, _captions[item])
	_runner.text = Studio.Roster.display_name(_slug)
	for index in CATEGORIES.size():
		_category.set_item_text(index, I18n.t(CATEGORIES[index]))
	_toggle_swim()
	_nameplate.text = Wardrobe.title(_slug, _shown_style)
	if _choices.is_empty() or _wardrobe.catalogue(_slug).is_empty():
		_refresh()
	else:
		for style: String in _choices:
			var row: Button = _choices[style]
			row.text = Wardrobe.title(_slug, style)
			row.accessibility_name = row.text


func _preview_controls(parent: Control) -> void:
	var card := UI.card(parent, Color("fff0f7"), 10)
	card.custom_minimum_size = Vector2(388, 0)
	_runner = UI.centered(card, Studio.Roster.display_name(_slug), 22)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.mouse_default_cursor_shape = CURSOR_DRAG
	image.gui_input.connect(_drag)
	UI.expand(image, true)
	card.add_child(image)
	image.add_child(_view)
	image.texture = _view.get_texture()
	_caption(UI.centered(card, "", 14, UI.GREY), "campus.wardrobe.rotate")
	var row := UI.row(card, 6)
	var modes: Array[Button] = []
	for key: String in ["campus.wardrobe.stand", "campus.wardrobe.walk", "campus.wardrobe.run", "campus.wardrobe.swim"]:
		var i := modes.size()
		var select := func() -> void:
			_view.motion(i as Preview.Motion)
			for j in modes.size():
				UI.paint_button(modes[j], UI.Tone.ACTIVE if i == j else UI.Tone.LIGHT)
		var button := UI.button(row, "", select, UI.Tone.ACTIVE if i == 0 else UI.Tone.LIGHT, true)
		_caption(button, key)
		modes.append(button)


func _outfit_controls(parent: Control) -> void:
	var side := UI.column(parent, 9)
	UI.expand(side, true)
	var bar := UI.row(side)
	_category = UI.pick(bar, CATEGORIES.map(func(key: String) -> String: return I18n.t(key)), 0, _filter_styles)
	_count = UI.tag(bar, "")
	var scan := UI.button(bar, "", _rescan, UI.Tone.LIGHT, false, UI.Icons.mark("reset"))
	_caption(scan, "campus.wardrobe.rescan")
	_list = UI.scroll(side)
	_nameplate = UI.centered(side, "", 20)
	_note = UI.text(side, "", 15, UI.GREY, true, true)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.custom_minimum_size.y = 38
	var toggles := UI.row(side)
	_compare = UI.button(toggles, "", _hold.bind(false), UI.Tone.LIGHT, true)
	_caption(_compare, "campus.wardrobe.compare")
	_compare.button_down.connect(_hold.bind(true))
	_compare.button_up.connect(_hold.bind(false))
	_swim = UI.button(toggles, "", _toggle_swim, UI.Tone.SOFT, true, UI.Icons.SPORTS.Swimming)
	_swim.toggle_mode = true
	_swim.set_pressed_no_signal(_wardrobe.auto_swim)
	_toggle_swim()
	var actions := UI.row(side)
	var cancel := UI.button(actions, "", close, UI.Tone.LIGHT, true, UI.Icons.mark("back"))
	# Keep keyboard activation inside the fitting room while the gallery is paused.
	_caption(cancel, "campus.wardrobe.cancel")
	cancel.grab_focus()
	_apply = UI.button(actions, "", _commit, UI.Tone.ACTION, true, UI.Icons.mark("check"))
	_caption(_apply, "campus.wardrobe.apply")
	_apply.disabled = true


func _toggle_swim() -> void:
	_swim.tooltip_text = I18n.t("campus.wardrobe.auto")
	_swim.text = I18n.t("campus.wardrobe.on" if _swim.button_pressed else "campus.wardrobe.off")
	_swim.accessibility_name = _swim.text


func _rescan() -> void:
	if _player:
		_player.rescan_outfits()
	else:
		_wardrobe.rescan()
	_refresh()
	_select(_wardrobe.resolve(_slug))


func _filter_styles(category: int) -> void:
	_filter = category as Wardrobe.Category
	_refresh()


func _refresh() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_choices.clear()
	var outfits := _wardrobe.catalogue(_slug)
	var styles := [""]
	styles.append_array(outfits.keys())
	for style: String in styles:
		if _filter != Wardrobe.Category.ALL and Wardrobe.category(style) != _filter:
			continue
		var icon := UI.Icons.mark("check") if style == _current else _hanger
		var row := UI.button(_list, Wardrobe.title(_slug, style), _select.bind(style),
				UI.Tone.SOFT if preview == style else UI.Tone.LIGHT, true, icon)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.clip_text = true
		_choices[style] = row
	_count.text = "%d / %d" % [_choices.size(), styles.size()]
	if outfits.is_empty():
		UI.text(_list, I18n.t("campus.wardrobe.none"), 16, UI.GREY, false, true)
	elif _choices.is_empty():
		UI.centered(_list, I18n.t("campus.wardrobe.empty"), 16, UI.GREY)
	_swim.disabled = not outfits.has(Wardrobe.SWIMSUIT)


func _select(style: String) -> void:
	if _candidate.is_valid():
		_studio.cancel_live(_candidate)
	_generation += 1
	preview = style
	_shown_style = style
	_nameplate.text = Wardrobe.title(_slug, _shown_style)
	for key: String in _choices:
		UI.paint_button(_choices[key], UI.Tone.SOFT if preview == key else UI.Tone.LIGHT)
	if _choices.has(style):
		UI.reveal(_list.get_parent(), _choices[style])
	_apply.disabled = true
	_compare.disabled = true
	_caption(_note, "campus.wardrobe.loading")
	if style == _current:
		if _ready_base:
			_show_ready()
	elif style == _loaded and _view.has_outfit():
		_show_ready()
	else:
		_candidate = _candidate_loaded.bind(_generation)
		_studio.request_live(_slug, style, _candidate, false)


func _base_loaded(model: Node3D) -> void:
	if not model:
		_caption(_note, "campus.wardrobe.missing")
		return
	if not _current.is_empty() and not model.has_meta("wardrobe_style"):
		var old := _current
		_current = ""
		if preview == old:
			preview = ""
		_refresh()
	_view.show_model(model, _slug, true)
	_ready_base = true
	if preview == _current or not _apply.disabled:
		_show_ready()


func _candidate_loaded(model: Node3D, generation: int) -> void:
	if generation != _generation:
		if model:
			model.free()
		return
	if not model:
		_caption(_note, "campus.wardrobe.incompatible")
		return
	_view.show_model(model, _slug, false)
	_loaded = preview
	_show_ready()


func _show_ready() -> void:
	_caption(_note, "campus.wardrobe.browse")
	# The original is just a fallback if the optional pack was removed.
	# Looking at it must not erase an unavailable stored style.
	_apply.disabled = _wardrobe.catalogue(_slug).is_empty()
	if _apply.disabled:
		_caption(_note, "campus.wardrobe.only")
	_compare.disabled = not _ready_base or preview == _current
	_hold(false)


func _hold(pressed: bool) -> void:
	_view.compare(preview == _current or (pressed and not _compare.disabled))
	_shown_style = _current if pressed and not _compare.disabled else preview
	_nameplate.text = Wardrobe.title(_slug, _shown_style)


func _commit() -> void:
	if (_player and _player.wardrobe_locked) or _apply.disabled:
		return
	if _swim.button_pressed != _wardrobe.auto_swim and _wardrobe.set_auto_swim(_swim.button_pressed) != OK:
		_caption(_note, "campus.wardrobe.swim_failed")
		return
	var result: Error = _player.apply_preview(_slug, preview) if _player else _wardrobe.set_preferred(_slug, preview)
	if result != OK:
		_caption(_note, "campus.wardrobe.failed")
		return
	applied.emit(_slug, preview)
	close()


func _drag(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_view.rotate_model(event.relative.x)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or event.echo:
		return
	if _player and event.physical_keycode == KEY_ALT:
		_player.orbit.hold_pointer(event.location, event.pressed)
	elif event.physical_keycode == KEY_SPACE:
		_hold(event.pressed)
	elif not event.pressed:
		return
	elif event.physical_keycode == KEY_ESCAPE:
		close()
	elif event.physical_keycode == KEY_0:
		_select("")
	elif event.physical_keycode == KEY_J and not _choices.is_empty():
		var entries := _choices.keys()
		var pos := entries.find(preview)
		_select(entries[wrapi(pos + (-1 if event.shift_pressed else 1), 0, entries.size())])
	else:
		return
	get_viewport().set_input_as_handled()


func close() -> void:
	_resume()
	get_parent().queue_free()


func _exit_tree() -> void:
	_resume()


func _resume() -> void:
	if _resumed:
		return
	_resumed = true
	get_tree().paused = _prior_pause
	if is_instance_valid(_player) and is_instance_valid(_player.orbit):
		_player.orbit.hold_pointer(POINTER, false)
	if is_instance_valid(_prior_focus) and _prior_focus.is_inside_tree():
		_prior_focus.grab_focus()
