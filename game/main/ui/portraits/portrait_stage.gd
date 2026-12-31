## Same lighting, head-relative framing and base pose in the album and the live preview.
extends SubViewport

const Gait := preload("res://game/main/animation/gait.gd")
const Settings := preload("res://game/main/settings/game_settings.gd")
const SIZE := Vector2i(512, 768)

var thumbnail := false
var _camera := Camera3D.new()
var _gait: Gait
var _angle := 0.0
var _greeting := false
var _stance := 0
var _time := 0.0


func _ready() -> void:
	set_process(false)
	# Render once at cache resolution. Live fitting and detail views retain
	# their full framing and resolution regardless of thumbnail size.
	var reduction := Settings.memory_tier if thumbnail else 0
	size = Vector2i(SIZE.x >> reduction, SIZE.y >> reduction)
	own_world_3d = true
	transparent_bg = true
	# Keep full-size live portraits and the fitting room. Only reduce the
	# number of offscreen samples on the experimental memory tier.
	msaa_3d = Viewport.MSAA_2X if Settings.memory_tier == Settings.MemoryTier.EXPERIMENTAL else Viewport.MSAA_4X
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.environment = Environment.new()
	_camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_camera.environment.ambient_light_color = Color.WHITE
	_camera.environment.ambient_light_energy = .71
	add_child(_camera)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-22, -28, 0)
	light.light_energy = .32
	add_child(light)


func present(model: Node3D, slug: String, live: bool) -> void:
	add_child(model)
	render_target_update_mode = UPDATE_WHEN_VISIBLE if live else UPDATE_ONCE
	_gait = Gait.new()
	_gait.bind(model, slug)
	var pose := _gait.pose
	if not pose.rig:
		_camera.size = 1.25
		_camera.position = Vector3(0, 1.08, 3)
		return
	_camera.size = 1.16 * pose.size
	_camera.position = Vector3(0, pose.rest.Head.y - .20 * pose.size, 3)
	_greeting = slug == "special-week" or slug.hash() % 4 == 0
	_stance = slug.hash() % 3
	_angle = .28 if _greeting else [-.31, .16, -.10][_stance]
	model.rotation.y = _angle
	_time = 0
	_sample()
	set_process(live)
	if not live:
		_gait = null


# Keep the same head scale as the thumbnails, with room for long hair and
# wide sleeves. Only the free-standing portraits need extra space below.
func frame_live(extend_down: bool) -> void:
	size = Vector2i(768, 1152 if extend_down else SIZE.y)
	if not extend_down:
		return
	var extra := _camera.size * (float(size.y) / SIZE.y - 1.0)
	_camera.size += extra
	_camera.position.y -= extra * .5


func _process(delta: float) -> void:
	_time += minf(delta, .05)
	_sample()


func _sample() -> void:
	# Leave the lower body grounded. Shoulder movement is included in the arm IK.
	var pose := _gait.pose
	var breath := sin(_time * 2.1)
	var sway := sin(_time * 1.26)
	var nod := sin(_time * 5.6) * exp(-2.4 * _time)
	pose.turns.Waist = Quaternion.from_euler(Vector3(0, .06 + .018 * sway, .03 + .008 * sway))
	pose.turns.Chest = Quaternion.from_euler(Vector3(.014 * breath, .025, -.04 - .011 * sway))
	pose.turns.Head = Quaternion.from_euler(Vector3(.026 - .013 * breath + .09 * nod,
			-.92 * _angle + .037 * sin(_time * 1.65), _angle * .16 + .026 * sway))
	for side in ["L", "R"]:
		pose.turns["Ear_01_" + side] = Quaternion(Vector3.RIGHT, .045 * sin(_time * 3.0 + (1 if side == "L" else -1)))
	if _greeting or _stance == 1:
		pose.grasp("L", 1, Vector3(.152, .949, .045) * pose.size, .25)
		pose.turns.Wrist_L *= Quaternion(Vector3.FORWARD, .95)
		pose.fingers("L", 1, .46)
	if _greeting:
		var wave := sin(10.4 * _time) * (1 - smoothstep(.68, 1.65, _time))
		pose.grasp("R", -1, Vector3(-.279 + .022 * wave, 1.29 + .007 * breath, .189) * pose.size, -.08)
		pose.turns.Wrist_R *= Quaternion(Vector3.FORWARD, 1.05 + .20 * wave)
		pose.fingers("R", -1, .05)
	elif _stance == 2:
		pose.grasp("R", -1, Vector3(-.145, 1.124 + .004 * breath, .193) * pose.size, .1)
		pose.turns.Wrist_R *= Quaternion(Vector3.FORWARD, 1.73)
		pose.fingers("R", -1, 1.18)
	pose.apply()
