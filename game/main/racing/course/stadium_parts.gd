extends RefCounted

# Repeated parts are instanced in local groups so a whole lap need not render at once.
const Kit := preload("res://game/main/racing/course/academy_kit.gd")
const Crowd := preload("res://game/main/racing/course/stadium_crowd.gd")
const NAVY := Color("213953")
const TEAL := Color("078981")
const WHITE := Color("f7fcf5")
const GOLD := Color("ffbb48")
const STEEL := Color("536477")

var _boxes: Array[Transform3D] = []
var _colours := PackedColorArray()
var _pipes: Array[Transform3D] = []
var _metals := PackedColorArray()
var _rounds: Array[Transform3D] = []
var _tints := PackedColorArray()
var _flags: Array[Transform3D] = []
var _fabrics := PackedColorArray()
var _random := RandomNumberGenerator.new()
var _parent: Node3D
var kit: Kit


func _init(parent: Node3D, seed_value: int, academy: Kit = null) -> void:
	_parent = parent
	kit = academy
	_random.seed = seed_value


func block(base: Transform3D, centre: Vector3, extent: Vector3, tone: Color, tilt := 0.0) -> void:
	var axes := Basis(Vector3.FORWARD, tilt).scaled_local(extent)
	_boxes.append(base * Transform3D(axes, centre))
	_colours.append(tone)


func rail(start: Vector3, end: Vector3) -> void:
	# Centre the enamel beam on the bolts in the school rail sockets.
	var extent := Vector3(0.108, 0.126, start.distance_to(end) + 0.006)
	var axes := Basis.looking_at(end - start).scaled_local(extent)
	_boxes.append(Transform3D(axes, (start + end)*0.5))
	_colours.append(WHITE)


func tube(base: Transform3D, start: Vector3, end: Vector3, radius: float, tint: Color) -> void:
	var axis := end - start
	var basis := Basis(Quaternion(Vector3.UP, axis.normalized()))
	var placement := Transform3D(basis.scaled_local(Vector3(radius, axis.length(), radius)), (start+end)*0.5)
	_pipes.append(base*placement)
	_metals.append(tint)


func grandstand(front: Transform3D, depth: float, venue: String) -> void:
	# The front apron starts at Z = -221 in the school. Keep the steps,
	# tunnel and lamps together, including on uphill home straights.
	var site := front.translated_local(Vector3(0, 0, 221))
	kit.place(Kit.TERRACES, site, 420)
	kit.place(Kit.BANKS, site, 420)
	kit.place(Kit.AISLES, site, 200)
	signboard(site, Vector3(0, 3.03, -214.03), venue.to_upper() + "   /   GRANDSTAND", 16, true)
	if depth > 0.04:
		block(front, Vector3(0, -depth*0.5, 16), Vector3(164.95, depth, 31.98), Color("acaaa3"))
	for wing: float in [-1, 1]:
		var section := site.translated_local(Vector3(26 + wing*26, 0, 0))
		kit.place(Kit.ROOF, section, 420)
		var deck := site.translated_local(Vector3(wing*26, 0, 0))
		kit.place(Kit.RISERS, deck, 420)
		Crowd.new().build(_parent, kit, site, deck, wing, _random)


func tree(base: Transform3D, x: float) -> void:
	var scale := _random.randf_range(0.68,1.21)
	var pose := base.translated_local(Vector3(x,-0.05,0)).rotated_local(Vector3.UP,_random.randf()*TAU)
	pose.basis = pose.basis.scaled_local(Vector3.ONE*scale)
	kit.place(Kit.TREES[_random.randi_range(0, Kit.TREES.size()-1)], pose, 310)


# Reuse the school's masonry bays, piers and zinc roof for one clubhouse
# behind the stands. The recessed walls close the glazed bays at the rear.
func pavilion(front: Transform3D) -> void:
	var brick := Color("975548")
	var zinc := Color("4a6375")
	block(front, Vector3(0, 2.4, -8.9), Vector3(36.8, 25.6, 13.5), brick)
	block(front, Vector3(0, 15.13, -8.5), Vector3(37.4, 0.31, 15.8), zinc)
	kit.place(Kit.ENTRY, front, 470)
	for side: float in [-1, 1]:
		for i in 3:
			kit.place(Kit.PIER, front.translated_local(Vector3(side*(6.4+6*i), 0, -2)), 470)
		for i in 2:
			kit.place(Kit.BAY, front.translated_local(Vector3(side*(9.4+6*i), 0, -2)), 470)
		var end := front.translated_local(Vector3(side*18.4, 0, -8)).rotated_local(Vector3.UP, side*PI*0.5)
		for i in [-1, 1]:
			kit.place(Kit.BAY, end.translated_local(Vector3(i*3, 0, 0)), 470)
		kit.place(Kit.PIER, end, 470)
	var tower := front.translated_local(Vector3(0, 0, -7))
	kit.place(Kit.CROWN, tower, 540)
	kit.place(Kit.CREST, tower, 200)
	for i in 4:
		kit.place(Kit.BELFRY, tower.rotated_local(Vector3.UP, PI*0.5*i), 540)


func planting(base: Transform3D, x: float) -> void:
	block(base, Vector3(x, 0.052, 0), Vector3(1.52, 0.23, 6.75), Color("bbad96"))
	block(base, Vector3(x, 0.18, 0), Vector3(1.42, 0.04, 6.65), Color("594539"))
	var hedges: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	for i in 6:
		var z := -2.75 + 1.1*i
		var hedge := base.translated_local(Vector3(x+signf(x)*0.18, 0.14, z))
		hedge.basis = hedge.basis.scaled_local(Vector3(0.87, 0.86, 1.15))
		hedges.append(hedge)
		for gap: float in [-0.27, 0.27]:
			var plant := base.translated_local(Vector3(x-signf(x)*0.47, 0.20, z+gap))
			flowers.append(plant.rotated_local(Vector3.UP, _random.randf()*TAU))
	kit.cluster(Kit.HEDGE, hedges, 128)
	kit.cluster(Kit.FLOWERS, flowers, 60)


func shelter(base: Transform3D, side: float) -> void:
	var pose := base.translated_local(Vector3(side*9.1,0,0)).rotated_local(Vector3.UP,side*PI*0.5)
	kit.place(Kit.SHELTER,pose)
	for x: float in [-1.5,1.5]:
		kit.place(Kit.BENCH,pose.translated_local(Vector3(x,0,0.42)))


func timing_board(base: Transform3D, side: float, venue: String) -> Label3D:
	var x := side*11.0
	var face := base.translated_local(Vector3(x, 0, 0)).rotated_local(Vector3.UP, -side*0.64)
	for dx: float in [-2.5, 2.5]:
		block(face, Vector3(dx, 1.62, 0), Vector3(0.33, 3.65, 0.41), STEEL)
		block(face, Vector3(dx, 0.25, 0), Vector3(0.8, 0.8, 0.95), WHITE)
	block(face, Vector3(0, 4.5, 0), Vector3(7.1, 3.6, 0.48), NAVY)
	block(face, Vector3(0, 5.72, 0.26), Vector3(6.95, 0.93, 0.06), TEAL)
	block(face, Vector3(0, 2.85, 0.26), Vector3(6.95, 0.1, 0.06), GOLD)
	signboard(face, Vector3(0, 5.73, 0.31), venue.to_upper(), 50)
	var clock := signboard(face, Vector3(0, 4.11, 0.26), "0:00.0", 113)
	clock.modulate = GOLD
	return clock


func _round(base: Transform3D, point: Vector3, size: Vector3, tone: Color) -> void:
	_rounds.append(base * Transform3D(Basis.from_scale(size), point))
	_tints.append(tone)


func lamp(base: Transform3D, x: float) -> void:
	kit.place(Kit.FLOOD,base.translated_local(Vector3(x,0,0)).rotated_local(Vector3.UP,signf(x)*PI/2))


func signboard(base: Transform3D, point: Vector3, title: String, font_size: int, reverse := false) -> Label3D:
	var label := Label3D.new()
	label.text = title
	label.font_size = font_size
	label.pixel_size = 0.012
	label.outline_size = 4
	label.outline_modulate = NAVY
	label.transform = base * Transform3D(Basis(Vector3.UP, PI if reverse else 0.0), point)
	_parent.add_child(label)
	return label


func flag(base: Transform3D, top: Vector3, colour: Color, size := 1.0) -> void:
	var length := 1.65*size
	var height := 0.96*size
	tube(base,top-Vector3.UP*(2.7*size),top,0.032*size,STEEL)
	_round(base,top,Vector3.ONE*0.069*size,GOLD)
	for y: float in [0.19,0.98]:
		var ring := top-Vector3.UP*(y*size)
		tube(base,ring-Vector3.UP*0.03,ring+Vector3.UP*0.03,0.053*size,WHITE)
	var axes := Basis(Vector3.UP,PI/2).scaled_local(Vector3(length,height,size))
	var centre := top+Vector3(0,-height*0.61,-length*0.5)
	_flags.append(base*Transform3D(axes, centre))
	_fabrics.append(colour)


func build() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	_batch(box, _boxes, _colours)
	if not _pipes.is_empty():
		var pipe := CylinderMesh.new()
		pipe.radial_segments = 16
		pipe.rings = 0
		pipe.height = 1
		pipe.top_radius = 1
		pipe.bottom_radius = 1
		_batch(pipe, _pipes, _metals)
	var crown := SphereMesh.new()
	crown.radial_segments = 8
	crown.rings = 4
	crown.radius = 1
	crown.height = 2
	_batch(crown, _rounds, _tints)
	if not _flags.is_empty():
		var flag_mesh := PlaneMesh.new()
		flag_mesh.orientation = PlaneMesh.FACE_Z
		flag_mesh.size = Vector2.ONE
		flag_mesh.subdivide_width = 15
		flag_mesh.subdivide_depth = 4
		var cloth := ShaderMaterial.new()
		cloth.shader = preload("res://game/main/racing/shaders/flag.gdshader")
		flag_mesh.material = cloth
		_batch(flag_mesh, _flags, _fabrics)


func _batch(model: PrimitiveMesh, locations: Array[Transform3D], colours: PackedColorArray) -> void:
	if locations.is_empty():
		return
	if not model.material:
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.roughness = 0.34 if model is CylinderMesh else 0.72
		paint.metallic = 0.26 if model is CylinderMesh else 0.0
		model.material = paint
	var cells := {}
	for i in locations.size():
		var p := locations[i].origin
		var cell := Vector2i(floori(p.x/84.0), floori(p.z/84.0)) if kit else Vector2i.ZERO
		if not cells.has(cell):
			cells[cell] = []
		cells[cell].append(i)
	for indices: Array in cells.values():
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.mesh = model
		batch.instance_count = indices.size()
		for i in indices.size():
			batch.set_instance_transform(i, locations[indices[i]])
			batch.set_instance_color(i, colours[indices[i]])
		var instance := MultiMeshInstance3D.new()
		instance.multimesh = batch
		if kit and model is SphereMesh:
			instance.visibility_range_end = 156.0
			instance.visibility_range_end_margin = 12.0
		_parent.add_child(instance)
