extends Node3D

# A simple lit running lane for checking character imports without the campus pack.
class EmptyDoors extends "res://game/main/campus/doors/doors.gd":
	func _ready() -> void:
		pass


func _enter_tree() -> void:
	$Doors.set_script(EmptyDoors)
	$Campus/Lane.set_meta("material_names", PackedStringArray())


func _ready() -> void:
	var portraits := preload("res://game/main/ui/portraits/portrait_studio.gd").new()
	add_child(portraits)
	$HUD/Guide.use_portraits(portraits)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("d9ebf4")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fffcfa")
	env.ambient_light_energy = 0.43
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.94
	$Sun.light_energy = 0.68
	$Sun.light_specular = 0.0
	env.fog_enabled = true
	env.fog_light_color = Color("d9ebf4")
	env.fog_density = 0.013
	$WorldEnvironment.environment = env
	_box(Vector3(0, -0.105, 0), Vector3(1200, 0.2, 1200), Color("a8c8c6"))
	_box(Vector3(0, -0.05, 0), Vector3(7.2, 0.1, 1180), Color("6386a0"))
	for x in [-3.5, -1.2, 1.2, 3.5]:
		_box(Vector3(x, 0.001, 0), Vector3(0.045, 0.001, 1180), Color("e4f3f5"))
	for z in range(-180, 181, 5):
		for side in [-1, 1]:
			_box(Vector3(1.38 * side, 0.002, z), Vector3(0.4, 0.002, 0.075), Color("f8d278"))
			if z % 15 == 0:
				_box(Vector3(4.4 * side, 0.28, z), Vector3(0.18, 0.56, 0.18), Color("284668"))
				_box(Vector3(4.4 * side, 0.58, z), Vector3(0.18, 0.06, 0.18), Color("82eee2"))
	for side in [-1, 1]:
		for i in range(4):
			_box(Vector3((8.5 + i * 1.5) * side, 0.21 * i, 0), Vector3(1.5, 0.42 * (i + 1), 360),
					Color("8badbd") if i % 2 else Color("cee1e4"))
	if $Player.roster.has("hishi-akebono") and $Player.roster[$Player.selected] != "hishi-akebono":
		$Player.select_character($Player.roster.find("hishi-akebono"))


func _box(at: Vector3, extent: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	var geometry := BoxMesh.new()
	geometry.size = extent
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	geometry.material = surface
	part.mesh = geometry
	part.position = at
	add_child(part)
