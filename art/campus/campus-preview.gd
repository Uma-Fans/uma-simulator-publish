@tool
extends Node3D

# 校园场景预览与运行时适配脚本：加载可选的本地房间家具替换网格（local-rooms/rooms.glb）、
# 应用透明玻璃材质与灯具衰减参数，并在运行时循环播放喷泉水流动画。
const LOCAL_ROOMS := "res://art/campus/local-rooms/rooms.glb"
const WINDOW_SHADER := preload("res://art/campus/shaders/clear-window.gdshader")
const WINDOW_MATERIALS := [&"Glass", &"Glass · graduated glazing"]
const PREVIEW_LAMP_SCALE := 1.0 / 4500.0
const PHYSICAL_LIGHTS := "rendering/lights_and_shadows/use_physical_light_units"

func _ready() -> void:
	_fit_rooms()
	var glazing := ShaderMaterial.new()
	glazing.shader = WINDOW_SHADER

	for child in $Campus.find_children("*", "MeshInstance3D", true, false):
		var pane := child as MeshInstance3D
		if pane.mesh == null:
			continue
		for surface in pane.mesh.get_surface_count():
			var original := pane.mesh.surface_get_material(surface)
			if original != null and original.resource_name in WINDOW_MATERIALS:
				pane.set_surface_override_material(surface, glazing)

	var physical_lights: bool = ProjectSettings.get_setting_with_override(PHYSICAL_LIGHTS)
	for child in $Campus.find_children("Fixture · *", "SpotLight3D", true, false):
		var lamp := child as SpotLight3D
		var task := str(lamp.name).begins_with("Fixture · task")
		var high_bay := str(lamp.name).begins_with("Fixture · high bay")
		if not physical_lights:
			lamp.light_energy *= PREVIEW_LAMP_SCALE
		lamp.spot_range = 2.1 if task else 9.8 if high_bay else 4.6
		lamp.spot_attenuation = 1.42
		lamp.shadow_enabled = not task
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 28.0
		lamp.distance_fade_shadow = 14.0
		lamp.distance_fade_length = 12.0

	if not Engine.is_editor_hint():
		var motion := $Campus.get_node_or_null("AnimationPlayer") as AnimationPlayer
		if motion != null and motion.has_animation(&"FountainFlow"):
			motion.get_animation(&"FountainFlow").loop_mode = Animation.LOOP_LINEAR
			motion.play(&"FountainFlow")


# Match the Blender object names after Godot's glTF import. Keep the map's
# transforms so moving a desk in a section also moves its replacement.
func _fit_rooms() -> void:
	if not ResourceLoader.exists(LOCAL_ROOMS):
		return
	var source := load(LOCAL_ROOMS) as PackedScene
	if source == null:
		return
	var rooms := source.instantiate()
	var replacements: Dictionary[MeshInstance3D, Mesh] = {}
	for piece: Node in rooms.get_children():
		var anchor := $Campus.get_node_or_null(NodePath(piece.name)) as MeshInstance3D
		if anchor == null or not piece is MeshInstance3D or piece.mesh == null:
			push_warning("Room kit does not match the campus at %s. Keeping original furniture." % piece.name)
			rooms.free()
			return
		var finish := piece.mesh.surface_get_material(0) as StandardMaterial3D
		if finish == null or finish.resource_name != &"Academy furnishings":
			push_warning("Unexpected room material at %s. Keeping original furniture." % piece.name)
			rooms.free()
			return
		finish.vertex_color_use_as_albedo = true
		replacements[anchor] = piece.mesh
	rooms.free()
	for anchor in replacements:
		anchor.mesh = replacements[anchor]
