extends "res://game/main/ui/shared/overlay.gd"

signal settings_requested
signal shortcut_requested(key: Key)

const I18n := preload("res://game/main/i18n/i18n.gd")
const Prompts := preload("res://game/main/ui/campus/campus_prompts.gd")
const Radar := preload("res://game/main/ui/navigation/campus_radar.gd")
const Slots := preload("res://game/main/ui/campus/runner_slots.gd")
const Controls := preload("res://game/main/ui/campus/campus_controls.gd")
const Player := preload("res://game/main/player/player.gd")
const WardrobePanel := preload("res://game/main/ui/wardrobe/wardrobe_panel.gd")
const Studio := preload("res://game/main/ui/portraits/portrait_studio.gd")

const Journey := preload("res://game/main/ui/navigation/campus_journey.gd")
const PLACES := Journey.Paths.PLACES

enum Action { RUN = 1, JUMP = 2, CLIMB = 4 }

@onready var player: Player = $"../../Player"
@onready var _weather := get_node_or_null("../../Weather")
var prompts := Prompts.new()
var minute := 0
var fast_time := false
var career_turn := 0:
	set(value):
		career_turn = value
		_refresh_slots()
var destination := -1:
	set(value):
		destination = value if value >= 0 and value < PLACES.size() else -1
		journey.clear()
		_radar.ground.hide()
		_radar.tracking = destination >= 0
		if destination >= 0:
			_last_goal = destination
			_radar.goal = PLACES.values()[destination]
		_radar.queue_redraw()
		if _guide_button:
			_guide_button.add_theme_stylebox_override("normal", Style.disc(destination >= 0))
		queue_redraw()
var character := ""
var number := ""
var speed := ""
var hint := ""
var help_open := false
var _hidden_before_help := false
var _last_goal := 0
var _speed_value := 0.0
var _fill := 0.0
var _show_motion := 0.0
var _actions := 0
var _studio: Studio
var _radar := Radar.new()
var journey := Journey.new()
var _slots := Slots.new()
var _sheet: Controls
var _shortcuts: Dictionary[Button, String] = {}
var _guide_button: Button
var _roster_button: Button
var _toast_box := Style.surface(Style.CREAM, 20)
var _toast_key := ""
var _toast_time := 0.0
var _wardrobe_panel: Control


func _ready() -> void:
	super()
	prompts.player = player
	add_child(prompts)
	journey.bind(player)
	_radar.player = player
	_radar.journey = journey
	add_child(_radar)
	_shortcut(0, "Career", "B", Icons.BOOK, shortcut_requested.emit.bind(KEY_B))
	_roster_button = _shortcut(1, "Roster", "P", Icons.RUNNERS, shortcut_requested.emit.bind(KEY_P))
	_guide_button = _shortcut(2, "Guide", "G", Icons.mark("guide"), shortcut_requested.emit.bind(KEY_G))
	_shortcut(3, "Settings", "O", Icons.mark("settings"), settings_requested.emit)
	_shortcut(4, "Controls", "F1", Icons.mark("controls"), shortcut_requested.emit.bind(KEY_F1))
	add_child(_slots)
	I18n.events.language_changed.connect(_language_changed)
	player.appearance_changed.connect(_appearance_changed)
	player.wardrobe_availability_changed.connect(_refresh_slots)
	player.outfit_feedback.connect(_outfit_toast)
	player.wardrobe_requested.connect(open_wardrobe)
	_slots.wardrobe_requested.connect(open_wardrobe)
	_slots.selected.connect(func(slot: int) -> void: shortcut_requested.emit((KEY_1 + slot) as Key))


func _shortcut(index: int, title: String, key: String, art: Texture2D, action: Callable) -> Button:
	# Direct children preserve the campus HUD's public control paths.
	var item := Button.new()
	item.name = title
	_translate_shortcut(item, key)
	_shortcuts[item] = key
	item.focus_mode = FOCUS_NONE
	item.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	item.icon = art
	item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.add_theme_constant_override("icon_max_width", 33)
	item.add_theme_stylebox_override("normal", Style.disc())
	item.add_theme_stylebox_override("hover", Style.disc(true))
	item.add_theme_stylebox_override("pressed", Style.disc(true, true))
	item.add_theme_stylebox_override("disabled", Style.disc())
	item.pressed.connect(action)
	add_child(item)
	item.set_anchors_preset(PRESET_TOP_RIGHT)
	item.offset_left = -76 - (4 - index) * 63
	item.offset_right = item.offset_left + 56
	item.offset_top = 16
	item.offset_bottom = 72
	var cap := Label.new()
	cap.mouse_filter = MOUSE_FILTER_IGNORE
	cap.text = key
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_theme_stylebox_override("normal", Style.keycap())
	cap.add_theme_font_override("font", Style.font(1000))
	cap.add_theme_font_size_override("font_size", 13)
	cap.add_theme_color_override("font_color", INK)
	cap.size = Vector2(32 if key == "F1" else 26, 22)
	cap.position = Vector2(28 - cap.size.x * .5, 46)
	item.add_child(cap)
	return item


func _translate_shortcut(item: Button, key: String) -> void:
	item.accessibility_name = I18n.t("campus." + item.name.to_lower())
	item.tooltip_text = "%s  (%s)" % [item.accessibility_name, key]


func _language_changed() -> void:
	for item in _shortcuts:
		_translate_shortcut(item, _shortcuts[item])
	character = player.display_name()
	_refresh_slots()
	show_movement(_speed_value)
	queue_redraw()


func open_wardrobe() -> void:
	if get_parent().visible and not help_open and not is_instance_valid(_wardrobe_panel):
		_wardrobe_panel = WardrobePanel.open(self, player)


func _appearance_changed(slug: String, _style_id: String) -> void:
	if _studio:
		_studio.refresh(slug)
	_refresh_slots()


func _outfit_toast(message_key: String) -> void:
	_toast_key = message_key
	_toast_time = 2.4
	queue_redraw()


func use_portraits(studio: Studio) -> void:
	_studio = studio
	_studio.wardrobe = player.wardrobe
	_refresh_slots()


func _refresh_slots() -> void:
	if not _studio or not is_node_ready():
		return
	_slots.refresh(player, _studio, career_turn, character)
	_roster_button.disabled = player.career_locked or player.roster.is_empty()
	_roster_button.modulate.a = .52 if _roster_button.disabled else 1.0
	_translate_shortcut(_roster_button, "P")
	if _roster_button.disabled:
		_roster_button.tooltip_text = I18n.t("campus.locked" if player.career_locked else "campus.empty")


func slot_index(slot: int) -> int:
	return _slots.index_at(slot)


func show_character(display_name: String, index: int, count: int) -> void:
	character = display_name
	number = "%02d / %02d" % [index, count] if count else ""
	_refresh_slots()
	queue_redraw()


func show_movement(metres_per_second: float) -> void:
	var instruction := player.activity.hint("E" if prompts.nearby else "F / E")
	if player.practice.trial != Player.Practice.Trial.OFF:
		instruction = player.practice.clock(player.global_position)
	_speed_value = metres_per_second
	var text := "%.1f m/s" % metres_per_second
	if speed != text or hint != instruction:
		speed = text
		hint = instruction
		queue_redraw()


func show_time(value: int, fast: bool) -> void:
	minute = value
	fast_time = fast
	queue_redraw()


func show_contact(walker: Node3D, display_name: String) -> void:
	prompts.contact(walker, display_name)
	# The motion hint switches between E and F / E as a classmate approaches.
	show_movement(_speed_value)
	queue_redraw()


func show_classmates(positions: PackedVector3Array) -> void:
	_radar.classmates = positions
	_radar.queue_redraw()


func step_destination(direction: int) -> void:
	destination = wrapi(destination + direction, -1, PLACES.size())


func toggle_destination() -> void:
	destination = _last_goal if destination < 0 else -1


func toggle_help() -> void:
	help_open = not help_open
	if not _sheet:
		_sheet = Controls.new()
		add_child(_sheet)
		_sheet.dismissed.connect(shortcut_requested.emit.bind(KEY_F1))
	if help_open:
		_hidden_before_help = not visible
		show()
	else:
		visible = not _hidden_before_help
	_sheet.visible = help_open
	for child: Control in get_children():
		if child != _sheet:
			child.visible = not help_open
	queue_redraw()


func _exit_tree() -> void:
	journey.clear()


func _physics_process(_delta: float) -> void:
	if destination >= 0 and is_visible_in_tree() and not help_open:
		var goal := Vector2(_radar.goal.x, _radar.goal.z)
		# While travelling, even an explicit new route gets a time slice.
		# A stationary selection can populate both overlays immediately.
		var sliced := journey.goal == goal or player.velocity.length_squared() > .01
		journey.follow(player.global_position, goal, sliced)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or help_open:
		return
	if _toast_time > 0:
		_toast_time = maxf(.0, _toast_time - delta)
		queue_redraw()
	var actions := 0
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_key_pressed(KEY_SHIFT):
		actions |= Action.RUN
	if Input.is_physical_key_pressed(KEY_SPACE) or player.ground.airborne:
		actions |= Action.JUMP
	if Input.is_physical_key_pressed(KEY_C) or player.activity.mode in [Player.Mode.WALL, Player.Mode.LADDER]:
		actions |= Action.CLIMB
	var moving := _speed_value > Player.StrideSpeed.WALK_SPEED + .2 or (actions & Action.RUN) != 0 or not hint.is_empty()
	var alpha := move_toward(_show_motion, 1.0 if moving else 0.0, delta * 6.0)
	var target := clampf(_speed_value / Player.StrideSpeed.MAX_RUN_SPEED, 0, 1)
	var fill := lerpf(_fill, target, 1.0 - exp(-15 * delta)) if absf(_fill - target) > .001 else target
	if destination >= 0 or actions != _actions or alpha != _show_motion or fill != _fill:
		queue_redraw()
	_actions = actions
	_show_motion = alpha
	_fill = fill


func _draw() -> void:
	if help_open:
		return
	_clock()
	if destination >= 0:
		_tracker()
	_motion()
	_action_group()
	if _toast_time > 0:
		var alpha := smoothstep(.0, .48, _toast_time)
		var toast := I18n.t(_toast_key) if _toast_key else player.wardrobe.label()
		var width := _span(toast, 16, true) + 74
		var x := (size.x - width) * .5
		var y := 33.0 - 9.0 * (1.0 - alpha)
		_toast_box.bg_color.a = alpha
		_toast_box.border_color.a = alpha
		_toast_box.shadow_color.a = alpha * .16
		draw_style_box(_toast_box, Rect2(x, y, width, 42))
		draw_texture_rect(Icons.mark("check"), Rect2(x+12, y+8, 26, 26), false, Color(1, 1, 1, alpha))
		_text(x + 47, y + 27, toast, 16, Color(GREEN, alpha), true, width - 53)


func _clock() -> void:
	var left := _radar.extent + 4
	_capsule(left, 32, 115, 45)
	_time_of_day(left, 30, minute, _weather)
	_capsule(left + 8, 82, 97, 33)
	_key(left + 15, 99, "T", fast_time)
	_text(left + 47, 104, "60×" if fast_time else I18n.t("campus.hold"), 15, GREEN if fast_time else MUTED, true)


func _tracker() -> void:
	var label := I18n.landmark(PLACES.keys()[destination])
	var metres := journey.remaining
	var arrived := metres < Journey.NEARBY
	if not is_finite(metres):
		metres = _radar.goal.distance_to(player.global_position)
	var distance := I18n.t("campus.nearby") if arrived else "%.0f m" % metres
	var y := _radar.extent + 8
	_capsule(18, y, 269, 40)
	_icon(Icons.mark("check" if arrived else "guide"), 26, y + 7, 26)
	_text(57, y + 26, label, 16, INK, true, 121)
	_text(179, y + 26, distance, 15, GREEN, true, 60, HORIZONTAL_ALIGNMENT_RIGHT)
	_key(249, y + 20, "G")


func _motion() -> void:
	if _show_motion <= 0:
		return
	var middle := size.x * .5
	var y := size.y - 57 + (1.0 - _show_motion) * 58
	if hint:
		var span := minf(550, _span(hint, 16, true) + 36)
		_capsule(middle - span * .5, y - 40, span, 34)
		_text(middle - span * .5 + 10, y - 17, hint, 16, INK, true, span - 20, HORIZONTAL_ALIGNMENT_CENTER)
	_capsule(middle - 150, y, 300, 40)
	_icon(Icons.SHOE, middle - 140, y + 5, 29)
	_text(middle - 105, y + 26, speed, 17, INK, true, 81)
	var from := Vector2(middle - 19, y + 20)
	draw_line(from, from + Vector2.RIGHT * 149, Color("eaded2"), 10, true)
	var length := 149 * _fill
	for i in ceili(length / 3.0):
		var f := i * 3.0 / 149
		var tint := Style.LIME.lerp(Style.GOLD, f * 2) if f < .5 else Style.GOLD.lerp(Style.PINK, f * 2 - 1)
		draw_rect(Rect2(from.x + i * 3, from.y - 5, minf(3, length - i * 3), 10), tint)
	if length > 0:
		draw_circle(from + Vector2.RIGHT * length, 6, WHITE, true, -1, true)
		draw_circle(from + Vector2.RIGHT * length, 4, Style.GOLD, true, -1, true)


func _action_group() -> void:
	var icons := [Icons.SHOE, Icons.mark("jump"), Icons.mark("climb")]
	var labels := [I18n.t("campus.accelerate"), I18n.t("campus.jump"), "C"]
	for i in 3:
		var active := (_actions & (1 << i)) != 0
		var x := size.x - 224 + i * 83
		if i == 0:
			# Keep a gap between the localized mouse and jump keycaps.
			var separation := (_span(labels[0], 14, true) + _span(labels[1], 14, true)) * .5 + 24
			x -= maxf(0.0, separation - 83)
		var y := size.y - 90
		draw_style_box(Style.disc(active), Rect2(x - 28, y - 28, 56, 56))
		_icon(icons[i], x - 16, y - 18, 32)
		_key(x - (_span(labels[i], 14, true) + 16) * .5, y + 32, labels[i], active)
	Style.outlined(self, Vector2(size.x - 286, size.y - 17), I18n.t("campus.shortcuts"), 14, WHITE, INK, 266, 4)
