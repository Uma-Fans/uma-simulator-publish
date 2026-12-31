extends RefCounted

const Parts := preload("res://game/main/racing/course/stadium_parts.gd")
const PORCELAIN := Color("fbf4df")
const BRASS := Color("eeae45")
const GREEN := Color("0d655e")
const INK := Color("172f45")

var _face: Label3D
var _title := ""
var _remaining_laps := -1


func update(remaining: float, period: int) -> void:
	var laps := maxi(0,ceili(remaining/period) - 1) if period > 0 else 0
	if laps == _remaining_laps:
		return
	_remaining_laps = laps
	_face.text = _title if not laps else "1 LAP TO GO" if laps == 1 else "%d LAPS TO GO" % laps
	_face.pixel_size = minf(0.012,6.98/(_face.text.length()*34.0))
	_face.modulate = PORCELAIN if not laps else BRASS


func build(parts: Parts, base: Transform3D, width: float, venue: String) -> void:
	var span := width * 0.5 + 0.83
	for side: float in [-1, 1]:
		_tower(parts, base.translated_local(Vector3(side*span,0,0)), side)
	_arch(parts, base, span)
	# Suspended enamel field with chequered wings and a gilded border.
	parts.block(base, Vector3(0,5.09,0), Vector3(7.56,1.06,0.29), GREEN)
	parts.block(base, Vector3(0,5.09,0.15), Vector3(7.38,0.89,0.035), INK)
	for side: float in [-1,1]:
		parts.tube(base,Vector3(-3.77,5.09+side*0.49,0.15),Vector3(3.77,5.09+side*0.49,0.15),0.038,BRASS)
		for i in 4:
			for j in 3:
				var centre := Vector3(side*(3.84+i*0.275),4.97+(j-1)*0.275,0)
				parts.block(base,centre,Vector3(0.276,0.276,0.185),PORCELAIN if (i+j)%2 else GREEN)
		for x: float in [1.32,3.47]:
			parts.tube(base,Vector3(x*side,5.61,0),_point(x*side/span,span),0.029,BRASS)
	_title = venue.to_upper() + "   •   FINISH"
	_face = parts.signboard(base,Vector3(0,5.09,0.185),_title,49)
	var back := parts.signboard(base,Vector3(0,5.09,-0.16),"CHAMPIONSHIP SERIES",40,true)
	back.modulate = PORCELAIN
	for i in 32:
		for row in 2:
			parts.block(base,Vector3((i-15.5)*width/32.0,0.018,(row-0.5)*0.34),
					Vector3(width/32.0,0.03,0.34),PORCELAIN if (row+i)%2 else INK)


static func _tower(parts: Parts, base: Transform3D, side: float) -> void:
	parts.block(base,Vector3(0,0.23,0),Vector3(1.08,0.78,1.24),GREEN)
	for y: float in [0.23,0.53]:
		parts.block(base,Vector3(0,y,0),Vector3(1.12,0.064,1.28),BRASS)
	for z: float in [-0.31,0.31]:
		for dx: float in [-0.24,0.24]:
			parts.tube(base,Vector3(dx,0.58,z),Vector3(dx*0.68,5.57,z*0.58),0.075,PORCELAIN)
	parts.tube(base,Vector3(0,0.62,0),Vector3(0,5.6,0),0.22,GREEN)
	for i in 5:
		parts.tube(base,Vector3(0,0.82+i*0.73,0),Vector3(0,1.08+i*0.73,0),0.225,PORCELAIN)
	# Paired photo-finish cameras, with their lenses trained across the line.
	for y: float in [1.47,3.85]:
		parts.block(base,Vector3(0,y,0),Vector3(0.78,0.33,0.81),INK)
		parts.block(base,Vector3(0,y+0.17,0),Vector3(0.85,0.055,0.88),BRASS)
		parts.tube(base,Vector3(-side*0.39,y,0),Vector3(-side*0.52,y,0),0.12,Parts.STEEL)
		parts.tube(base,Vector3(-side*0.5,y,0),Vector3(-side*0.534,y,0),0.079,Color("80bdd4"))
	for y: float in [4.59,5.33,5.57]:
		parts.tube(base,Vector3(0,y,0),Vector3(0,y+0.115,0),0.48,BRASS)
	parts.tube(base,Vector3(0,5.63,0),Vector3(0,6.24,0),0.16,GREEN)
	parts.tube(base,Vector3(0,6.23,0),Vector3(0,6.32,0),0.24,BRASS)
	parts.flag(base, Vector3(0,7.55,0), GREEN)


static func _point(u: float, span: float) -> Vector3:
	return Vector3(u*span,4.65+1.63*(1-u*u),0)


static func _arch(parts: Parts, base: Transform3D, span: float) -> void:
	var rise := Vector3.UP*0.48
	for i in 32:
		var a := _point(i/16.0-1,span)
		var b := _point((i+1)/16.0-1,span)
		for z: float in [-0.18,0.18]:
			var trim := Vector3.BACK*z
			parts.tube(base,a+trim,b+trim,0.061,GREEN)
			parts.tube(base,a+rise+trim,b+rise+trim,0.072,BRASS)
			parts.tube(base,a+trim+(rise if i%2 else Vector3.ZERO),
					b+trim+(Vector3.ZERO if i%2 else rise),0.032,PORCELAIN)
		parts.tube(base,a-Vector3.BACK*0.18,a+Vector3.BACK*0.18,0.046,GREEN)
	# The three strokes repeat the original team mark on the starting gate and stands.
	var crest := Vector3(0,6.65,0.29)
	parts.tube(base,crest-Vector3.BACK*0.15,crest,0.76,BRASS)
	parts.tube(base,crest,crest+Vector3.BACK*0.05,0.66,GREEN)
	for j in 3:
		parts.block(base,crest+Vector3((j-1)*0.263,0,0.09),Vector3(0.143,0.68,0.08),
				BRASS if j == 1 else PORCELAIN,0.42)
