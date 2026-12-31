## Offscreen diagnostic. One real GPU drop fills the centre of the view.
## The receiving shader shows its normal change in blue for measurement.
extends SceneTree

const Shelter := preload("res://game/main/rendering/weather/shelter.gd")
const Precipitation := preload("res://game/main/rendering/weather/precipitation.gd")
const RoofRunoff := preload("res://game/main/rendering/weather/roof_runoff.gd")
const SIZE := 320
const PROBE := """
shader_type spatial;
render_mode unshaded;
#include "res://game/main/rendering/shaders/includes/surfaces.gdshaderinc"
#include "res://game/main/rendering/shaders/includes/weather/rain_window.gdshaderinc"
uniform int mode = 0;

void fragment() {
	if (mode == 2) {
		vec3 outside;
		vec3 p = vec3(-53.19,1.5,-25.522);
		if (SCREEN_UV.x > .5) { p.x += 18.; }
		if (SCREEN_UV.x > .75) { p.x -= 9.; }
		vec3 n = vec3(SCREEN_UV.x > .25 ? -1. : 1.,0.,0.);
		ALBEDO = vec3(pane_exposure(p,n,outside));
	} else {
		float wet = mode == 1 ? step(.5,SCREEN_UV.x) : 1.;
		vec3 slope = surface_rain(vec3(0.,1.,0.),mat3(1.),wet,2.,rain_seconds);
		ALBEDO = vec3(0.,0.,length(slope.xz)*6.);
	}
}
"""

var view := SubViewport.new()
var receiver := ShaderMaterial.new()
var rain: Precipitation
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Rain contacts need a graphics driver.")
		quit(1)
		return
	view.size = Vector2i(SIZE, SIZE)
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.transparent_bg = true
	root.add_child(view)
	var shelter := Shelter.new()
	shelter.rooms = Shelter.Interior.new()
	shelter.height = ImageTexture.create_from_image(Image.create(2, 2, false, Image.FORMAT_RH))
	shelter.frame = Vector3(0., 0., 200.)
	var shader := Shader.new()
	shader.code = PROBE
	receiver.shader = shader
	receiver.set_shader_parameter(&"weather_air", Vector4(1., 0., 1., 0.))
	receiver.set_shader_parameter(&"lit_rooms", shelter.rooms.texture)
	receiver.set_shader_parameter(&"map_frame", shelter.frame)
	receiver.set_shader_parameter(&"roof_height", shelter.height)
	# Cell (0,0) has zero phase offset and lands 36% into its first cycle.
	var target := Vector3(.36, 0., .36) / 2.12
	var floor_plane := MeshInstance3D.new()
	floor_plane.mesh = PlaneMesh.new()
	floor_plane.material_override = receiver
	floor_plane.position = target
	view.add_child(floor_plane)
	var camera := Camera3D.new()
	camera.set_orthogonal(.36, .01, 5.)
	view.add_child(camera)
	camera.position = target + Vector3.UP*2.
	camera.look_at(target, Vector3.FORWARD)
	rain = Precipitation.new(false, shelter)
	view.add_child(rain)
	rain.follow(camera.position, Vector2.ZERO, 1., 1., 0, 0.)
	rain.amount = 1
	rain.restart(true)
	var impact := await _measure(.024, 0)
	var wave := await _measure(.18, 0)
	var edge := await _measure(.18, 1)
	var dry := await _measure(.45, 0)
	print("Contact, expanding ring, wet edge, faded ", impact, wave, edge, dry)
	_check(impact.x > 2. and absf(impact.y) < 5., "Splash centred on landing")
	_check(impact.z > 3. and absf(impact.w) < 5., "First ring centred on splash")
	_check(wave.x == 0. and wave.z > impact.z*2. and absf(wave.w) < 2., "Wave expands in place")
	_check(edge.w > 10., "No ring on dry half of the receiver")
	_check(dry.x == 0. and dry.z == 0., "Impact fades before the next cycle")
	rain.visible = false
	receiver.set_shader_parameter(&"mode", 2)
	for wind: float in [-3., 3.]:
		receiver.set_shader_parameter(&"weather_wind", Vector2(wind, 0.))
		var frame := await _frame()
		var sampled: Array[float] = []
		for col in 4:
			sampled.append(frame.get_pixel(int(SIZE*(.5+col)/4.), SIZE >> 1).r)
		print("Pane exposure at ", wind, " m/s ", sampled)
		_check(absf(sampled[0]-sampled[1]) < .01 and sampled[3] < .01, "Reverse view and indoor pane")
		_check((sampled[0]-sampled[2])*signf(wind) > .5, "Windward side changes with wind")
	_check(shelter.runoff_sites().is_empty(), "Missing roof produces no runoff")
	var drips := RoofRunoff.new(PackedVector3Array([Vector3(0.,4.6,0.)]), false)
	view.add_child(drips)
	drips.advance(1., 3., 3., Vector2.ZERO, 1., 0)
	var high := drips.flow
	drips.advance(0., 6., 3., Vector2.ZERO, 1., 0)
	_check(drips.flow < high and drips.flow > 0., "Eave keeps dripping briefly")
	drips.advance(0., 30., 24., Vector2.ZERO, 1., 0)
	_check(not drips.visible and drips.flow == 0., "Runoff finishes")
	quit(int(failed))


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func _frame() -> Image:
	for i in 4:
		await process_frame
		await RenderingServer.frame_post_draw
	return view.get_texture().get_image()


func _measure(seconds: float, mode: int) -> Vector4:
	receiver.set_shader_parameter(&"rain_seconds", seconds)
	receiver.set_shader_parameter(&"mode", mode)
	rain.follow(rain.global_position, Vector2.ZERO, 1., 1., 0, 0., seconds, 1., 1.)
	var image := await _frame()
	var spray := 0.
	var centre := 0.
	var wave := 0.
	var radius := 0.
	var offset := 0.
	for y in SIZE:
		for x in SIZE:
			var c := image.get_pixel(x, y)
			if c.r > .05:
				spray += c.r
				centre += c.r*(x-.5*SIZE)
			elif c.b > .05:
				wave += c.b
				offset += c.b*(x-.5*SIZE)
				radius += c.b*Vector2(x-.5*SIZE,y-.5*SIZE).length()
	return Vector4(spray, centre/maxf(spray,1.), radius/maxf(wave,1.), offset/maxf(wave,1.))
