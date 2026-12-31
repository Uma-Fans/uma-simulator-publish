extends Node3D

const Parts := preload("res://game/main/racing/course/stadium_parts.gd")
const PITCH := 1.12
const GREEN := Color("125944")
const JADE := Color("258262")
const STEEL := Color("475965")
const CHROME := Color("b3c6c9")
const TYRE := Color("22303c")
const BRASS := Color("e4ac50")
const PLATE := Color("ffdc50")
const ENAMEL := Color("f3f5eb")
const BASE := Transform3D.IDENTITY

var released := false
var _leaves: Array[Node3D] = []
var _lamps: Array[StandardMaterial3D] = []


func build(count: int, outside: float, player_index: int, venue: String) -> void:
	name = "StartingGate"
	var frame := Parts.new(self, 0)
	var span := count * PITCH
	_gantry(frame, span, venue)
	for i in count+1:
		var x := outside*(i*PITCH-span*0.5)
		_partition(frame, x)
		if i == count:
			break
		var centre := x + outside*PITCH*0.5
		_number(frame, centre, i+1, i == player_index)
		for side: float in [-1, 1]:
			_leaf(centre, side)
	for side: float in [-1, 1]:
		_bogie(frame, side*(span*0.5+0.26))
	frame.build()
	# Fill the shadow under the deep truss from the track side of the gate.
	var fill := SpotLight3D.new()
	fill.position = Vector3(-1.2,4.2,-6.8)
	fill.spot_range = 15.0
	fill.spot_angle = 58.0
	fill.spot_angle_attenuation = 0.37
	fill.spot_attenuation = 0.8
	fill.light_energy = 3.8
	fill.light_color = Color("fff6de")
	add_child(fill)
	fill.look_at(to_global(Vector3(0,1.45,0)))
	signal_lights(0)


func _gantry(frame: Parts, span: float, venue: String) -> void:
	for z: float in [-0.86, 0.86]:
		for y: float in [2.25, 2.76]:
			frame.block(BASE, Vector3(0,y,z), Vector3(span+0.55,0.084,0.084), GREEN)
			frame.tube(BASE, Vector3(-span*0.5,y+0.044,z), Vector3(span*0.5,y+0.044,z), 0.013, JADE)
		for j in roundi(span/PITCH):
			var x := j*PITCH - span*0.5
			for side: float in [-1, 1]:
				frame.tube(BASE,Vector3(x+0.56,2.28,z),Vector3(x+0.56+side*0.55,2.75,z),0.026,GREEN)
		frame.block(BASE,Vector3(0,3.06,z),Vector3(span+0.52,0.55,0.087),GREEN)
		frame.block(BASE,Vector3(0,3.35,z),Vector3(span+0.58,0.045,0.13),JADE)
		frame.block(BASE,Vector3(0,2.796,z),Vector3(span+0.56,0.032,0.12),BRASS)
		var title := venue.to_upper() + "    RACECOURSE"
		var label := frame.signboard(BASE,Vector3(0,3.062,z+signf(z)*0.058),title,31,z<0)
		label.outline_size = 0
		label.pixel_size = minf(0.012,(span*0.64)/(title.length()*22.0))
		for side: float in [-1,1]:
			var end := side*span*0.42
			frame.block(BASE,Vector3(end,3.06,z+signf(z)*0.051),Vector3(span*0.155,0.44,0.026),ENAMEL)
			for j in 3:
				frame.block(BASE,Vector3(end+(j-1)*0.19,3.06,z+signf(z)*0.074),
						Vector3(0.112,0.28,0.022),JADE if j != 1 else BRASS,0.42)
	for i in 3:
		var x := (i-1)*0.42
		frame.tube(BASE,Vector3(x,3.35,-0.86),Vector3(x,3.42,-0.86),0.065,STEEL)
		frame.tube(BASE,Vector3(x,3.53,-1.01),Vector3(x,3.53,-0.76),0.154,TYRE)
		frame.tube(BASE,Vector3(x,3.53,-1.018),Vector3(x,3.53,-0.97),0.134,CHROME)
		frame.block(BASE,Vector3(x,3.68,-1.01),Vector3(0.24,0.016,0.11),GREEN)
		var lamp := MeshInstance3D.new()
		var lens := SphereMesh.new()
		lens.radius = 0.119
		lens.height = 0.238
		var paint := StandardMaterial3D.new()
		paint.emission_enabled = true
		paint.emission_energy_multiplier = 2.4
		lens.material = paint
		_lamps.append(paint)
		lamp.mesh = lens
		lamp.position = Vector3(x,3.53,-1.012)
		lamp.scale.z = 0.42
		add_child(lamp)


func _number(frame: Parts, x: float, number: int, mine: bool) -> void:
	for z: float in [-0.96,0.96]:
		for side: float in [-1,1]:
			var hinge := Vector3(x+side*0.19,2.745,z)
			frame.tube(BASE,hinge-Vector3.UP*0.084,hinge+Vector3.UP*0.022,0.017,CHROME)
			var pin := Vector3(x+side*0.195,2.655,z)
			frame.tube(BASE,pin,pin+Vector3.BACK*signf(z)*0.05,0.014,STEEL)
		frame.block(BASE,Vector3(x,2.49,z),Vector3(0.52,0.49,0.052),TYRE)
		frame.block(BASE,Vector3(x,2.49,z+signf(z)*0.03),Vector3(0.48,0.45,0.022),PLATE if not mine else ENAMEL)
		var label := frame.signboard(BASE,Vector3(x,2.49,z+signf(z)*0.049),str(number),33,z<0)
		label.modulate = TYRE
		label.outline_size = 0
		var bold := FontVariation.new()
		bold.base_font = ThemeDB.fallback_font
		bold.variation_embolden = 0.85
		label.font = bold
		if mine:
			frame.block(BASE,Vector3(x,2.18,z),Vector3(0.91,0.065,0.07),PLATE)


func _partition(frame: Parts, x: float) -> void:
	for z: float in [-0.86,0.86]:
		frame.tube(BASE,Vector3(x,0.51,z),Vector3(x,2.27,z),0.037,ENAMEL)
		frame.tube(BASE,Vector3(x,0.56,z),Vector3(x,1.44,z),0.052,STEEL)
		for dx: float in [-0.145,0.145]:
			frame.tube(BASE,Vector3(x,2.03,z),Vector3(x+dx,2.23,z),0.024,ENAMEL)
		for y: float in [0.61,1.17,1.35,2.22]:
			frame.tube(BASE,Vector3(x,y-0.037,z),Vector3(x,y+0.037,z),0.061,CHROME)
	frame.block(BASE,Vector3(x,0.88,0),Vector3(0.08,0.61,1.72),STEEL)
	for y: float in [0.59,1.17,1.38,2.25,2.76]:
		frame.tube(BASE,Vector3(x,y,-0.86),Vector3(x,y,0.86),0.035,GREEN if y>2 else CHROME)
	frame.tube(BASE,Vector3(x,2.28,-0.83),Vector3(x,2.74,0.83),0.024,GREEN)
	for i in 8:
		frame.tube(BASE,Vector3(x,1.17,i*0.2-0.7),Vector3(x,1.38,i*0.2-0.7),0.01,STEEL)


func _bogie(frame: Parts, x: float) -> void:
	frame.block(BASE,Vector3(x,0.62,0),Vector3(0.21,0.14,1.96),STEEL)
	frame.block(BASE,Vector3(x,2.75,0),Vector3(0.115,0.098,1.82),GREEN)
	for z: float in [-0.72,0.72]:
		var hub := Vector3(x,0.308,z)
		frame.tube(BASE,hub,Vector3(x,2.77,z),0.065,GREEN)
		frame.tube(BASE,Vector3(x,0.62,z),Vector3(x,1.87,-z),0.029,CHROME)
		for side: float in [-1,1]:
			var centre := hub+Vector3.RIGHT*side*0.11
			frame.tube(BASE,centre-Vector3.RIGHT*0.089,centre+Vector3.RIGHT*0.089,0.306,TYRE)
			frame.tube(BASE,centre,centre+Vector3.RIGHT*side*0.097,0.186,CHROME)
			frame.tube(BASE,centre,centre+Vector3.RIGHT*side*0.114,0.105,STEEL)
			frame.tube(BASE,centre,centre+Vector3.RIGHT*side*0.125,0.045,BRASS)
			for i in 6:
				var a := i*TAU/6
				var nut := centre+Vector3(side*0.095,0.139*sin(a),0.139*cos(a))
				frame.tube(BASE,nut,nut+Vector3.RIGHT*side*0.014,0.015,STEEL)


func _leaf(x: float, side: float) -> void:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.position = Vector3(x+side*0.51,0,-0.90)
	_leaves.append(pivot)
	var parts := Parts.new(pivot, 0)
	var end := -side*0.48
	for y: float in [0.59,0.81,1.075,1.185]:
		parts.tube(BASE,Vector3(0,y,0),Vector3(end,y,0),0.031,STEEL)
	for dx: float in [0.0,0.48]:
		parts.tube(BASE,Vector3(-side*dx,0.57,0),Vector3(-side*dx,1.205,0),0.028,STEEL)
	for i in 8:
		parts.block(BASE,Vector3(-side*(i+1)*0.053,0.84,0),Vector3(0.008,0.48,0.009),TYRE)
	for i in 7:
		parts.block(BASE,Vector3(end*0.5,0.64+0.056*i,0),Vector3(0.48,0.008,0.01),TYRE)
	parts.block(BASE,Vector3(end*0.5,1.13,0),Vector3(0.48,0.102,0.07),STEEL)
	parts.block(BASE,Vector3(end,0.87,-0.032),Vector3(0.065,0.115,0.035),CHROME)
	parts.build()


func signal_lights(count: int) -> void:
	for i in _lamps.size():
		var color := Color("4af792") if count > 3 else Color("fa3220") if i < count else TYRE
		_lamps[i].albedo_color = color
		_lamps[i].emission = color if i < count else Color.BLACK


func release() -> void:
	if released:
		return
	released = true
	signal_lights(4)
	var swing := create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for i in _leaves.size():
		swing.tween_property(_leaves[i], "rotation:y", PI*0.5 if i%2 == 0 else -PI*0.5, 0.16)


func retire(metres: float, tick: int) -> void:
	if visible and (metres > 2.2 or tick >= 8):
		hide()
