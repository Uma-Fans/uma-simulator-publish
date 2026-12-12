extends SceneTree

# Run the same input sequence on any installed rig, optionally with Godot's
# --write-movie. Keep this fixture separate from the playable campus.
const Runner := preload("res://game/runner/runner.gd")
const RUNNER := preload("res://game/runner/runner.tscn")
const WALL_X := 35.0
const FORWARD := &"move_forward"

var runner: Runner
var camera := Camera3D.new()
var caption := Label.new()


func _initialize() -> void:
	call_deferred("_review")


func _review() -> void:
	var args := OS.get_cmdline_user_args()
	var slug := args[0] if not args.is_empty() else "special-week"
	if not ResourceLoader.exists("res://art/characters/%s.glb" % slug):
		push_error("Install the display rig for %s first" % slug)
		quit(1)
		return
	var music := root.get_node_or_null("BackgroundMusic") as AudioStreamPlayer
	if music != null:
		music.stop()
	root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#e5ecf2")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.64
	root.find_world_3d().environment = env
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52, 38, 0)
	light.light_energy = 0.64
	light.shadow_enabled = true
	root.add_child(light)
	_box(Vector3(0, -0.15, 0), Vector3(90, 0.30, 10), Color("#b8c8d4"), true)
	for metre in 38:
		_box(Vector3(metre, 0, 0), Vector3(0.025, 0.004, 3), Color("#edf2f7"))
	_box(Vector3(WALL_X + 1.5, 1.6, 0), Vector3(3, 3.2, 2), Color("#7890a5"), true)
	for mark in 8:
		_box(Vector3(WALL_X + 1.5, (mark + 1) * 0.4 - 0.01, 0), Vector3(3.004, 0.02, 2.004), Color("#adc2d1"))
	runner = RUNNER.instantiate()
	runner.character_path = "res://art/characters/%s.glb" % slug
	runner.computer_controlled = true # Leave the mouse free during setup.
	root.add_child(runner)
	runner.computer_controlled = false
	runner.facing.rotation.y = PI / 2
	runner.camera_arm.rotation.y = -PI / 2
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.40
	root.add_child(camera)
	camera.current = true
	caption.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	caption.position = Vector2(44, 36)
	caption.add_theme_font_size_override("font_size", 28)
	caption.add_theme_color_override("font_color", Color("#203752"))
	root.add_child(caption)
	process_frame.connect(_follow)
	await _show(slug.capitalize(), 35)
	Input.action_press(FORWARD)
	await _show("Jog", 72)
	Input.action_press(&"sprint")
	await _show("Run", 92)
	Input.action_press(&"accelerate_run")
	await _show("Accelerate", 120)
	await _show("Sprint", 90)
	Input.action_release(&"accelerate_run")
	await _show("Run", 68)
	Input.action_release(&"sprint")
	Input.action_release(FORWARD)
	await _show("Stop", 54)
	Input.action_press(&"crouch")
	await _show("Squat", 58)
	Input.action_press(FORWARD)
	await _show("Crouch walk", 108)
	Input.action_release(FORWARD)
	await _show("Squat", 40)
	Input.action_release(&"crouch")
	await _show("Stand", 54)
	Input.action_press(FORWARD)
	caption.text = "Approach"
	for tick in 540:
		await physics_frame
		if runner.position.x >= WALL_X - 0.52:
			break
	Input.action_release(FORWARD)
	await _show("Approach", 24)
	Input.action_press(&"climb")
	await _show("Grab", 18)
	Input.action_release(&"climb")
	Input.action_press(FORWARD)
	await _show("Climb", 98)
	Input.action_release(FORWARD)
	await _show("Hold", 36)
	Input.action_press(&"move_back")
	await _show("Descend", 43)
	Input.action_release(&"move_back")
	Input.action_press(FORWARD)
	caption.text = "Climb"
	for tick in 250:
		await physics_frame
		if runner._wall == null:
			break
		if not runner._wall is Runner.WallClimb:
			caption.text = "Pull up"
	Input.action_release(FORWARD)
	await _show("Stand", 36)
	var complete := runner.global_position.y > 3.1 and runner.on_walkable_ground()
	if not complete:
		push_error("Review did not reach the top of the wall")
	quit(0 if complete else 1)


func _follow() -> void:
	var approach := smoothstep(WALL_X - 2.65, WALL_X - 0.60, runner.position.x)
	var at := runner.global_position + Vector3(-0.18 * (1.0 - approach), 0.85, 0.0)
	camera.position = at + Vector3(lerpf(1.1, -2.0, approach), 0.45, 5.5)
	camera.look_at(at)


func _show(title: String, ticks: int) -> void:
	caption.text = title
	for tick in ticks:
		await physics_frame


func _box(at: Vector3, size: Vector3, color: Color, solid := false) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	var surface := StandardMaterial3D.new()
	surface.albedo_color = color
	mesh.material_override = surface
	mesh.position = at
	root.add_child(mesh)
	if solid:
		var body := StaticBody3D.new()
		body.position = at
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		body.add_child(collider)
		root.add_child(body)
