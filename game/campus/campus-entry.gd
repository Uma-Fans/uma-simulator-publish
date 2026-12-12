extends Node3D

# 校园主场景入口：在进树时应用菜单所选角色，保留跑道草地空位，美化校园 HUD 胶囊，并响应 F2 返回主菜单。
const Session := preload("res://game/app/game-session.gd")
const Style := preload("res://game/ui/meet-theme.gd")


func _enter_tree() -> void:
	$Campus/Grass.reserve_race_course = true
	if Session.character_selected:
		$Player.character_path = Session.character_path


func _ready() -> void:
	var ui_theme := Style.make()
	for node_path: String in ["Controls/RacePrompt", "Controls/ClimbPrompt", "Controls/DoorPrompt", "Controls/Clock"]:
		var prompt := get_node_or_null(node_path) as Label
		if prompt == null:
			continue
		var is_clock := node_path.ends_with("Clock")
		var skin := Style.bevel_box(
			Style.WHITE,
			Style.EDGE if is_clock else Style.ACCENT,
			3,
			14,
			5,
			999
		)
		prompt.theme = ui_theme
		prompt.add_theme_stylebox_override("normal", skin)
		prompt.add_theme_color_override("font_color", Style.TEXT if is_clock else Style.GREEN_LIP)
		prompt.add_theme_constant_override("outline_size", 0)
		prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.physical_keycode == KEY_F2 and not $Player.competition:
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file("res://game/ui/meet-menu.tscn")
