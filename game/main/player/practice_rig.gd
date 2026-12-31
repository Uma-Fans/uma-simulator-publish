extends RefCounted

# An original articulated training dummy. The same joint names let campus activities,
# equipment alignment and races work with a partial installation of the private roster.
var _rig := Skeleton3D.new()
var _joints := {}
var _team := StandardMaterial3D.new()
var _ink := StandardMaterial3D.new()
var _trim := StandardMaterial3D.new()


func build(number: int) -> Node3D:
	var model := Node3D.new()
	model.name = "PracticeRig"
	model.add_child(_rig)
	_team.albedo_color = Color.from_hsv(fposmod(number * 0.618,1.0),0.65,0.9)
	_ink.albedo_color = Color("182f49")
	_trim.albedo_color = Color("eaf3f7")
	_joint("Root","",Vector3.ZERO)
	_joint("Hip","Root", Vector3(0,.892,-.034))
	_joint("Waist","Hip",Vector3(0,0.95,0))
	_joint("Spine","Waist",Vector3(0,1.02,0))
	_joint("Chest","Spine",Vector3(0,1.15,0))
	_joint("Neck","Chest",Vector3(0,1.31,0))
	_joint("Head","Neck",Vector3(0,1.39,0))
	_part("Hip",Vector3(0,0.01,0),Vector3(.29,.19,.19),_ink)
	_part("Waist",Vector3(0,.043,0),Vector3(.235,.23,.17),_team)
	_part("Chest",Vector3(0,.016,0),Vector3(.315,.275,.21),_team)
	_part("Chest",Vector3(0,.061,-.01),Vector3(.32,.06,.21),_trim)
	_part("Neck",Vector3.ZERO,Vector3(.105,.135,.105),_ink)
	_part("Head",Vector3(0,.058,.01),Vector3(.25,.315,.25),_trim)
	_part("Head",Vector3(0,.06,.086),Vector3(.242,.145,.115),_ink)
	_part("Head",Vector3(0,.061,.128),Vector3(.17,.035,.04),_team)
	for side in ["L","R"]:
		var k: float = 1 if side == "L" else -1
		var s: String = "_" + side
		_joint("Shoulder" + s,"Chest",Vector3(k*.07,1.235,0))
		_joint("Arm" + s,"Shoulder" + s,Vector3(k*.177,1.235,0))
		_joint("Elbow" + s,"Arm" + s,Vector3(k*.44,1.235,0))
		_joint("Wrist" + s,"Elbow" + s,Vector3(k*.679,1.235,0))
		_joint("Hand_Attach" + s,"Wrist" + s,Vector3(k*.743,1.235,0))
		# Match the normalized leg chain and forefoot pivot used by the stride IK.
		# Keep the training shell's wider stance and exactly 74 cm of leg height.
		_joint("Thigh" + s,"Hip",Vector3(k*.086,.865,-.034))
		_joint("Knee" + s,"Thigh" + s,Vector3(k*.086,.519,-.032))
		_joint("Ankle" + s,"Knee" + s,Vector3(k*.086,.125,-.0615))
		_joint("Toe" + s,"Ankle" + s,Vector3(k*.086,.043,.0195))
		_part("Arm" + s,Vector3(k*.125,0,0),Vector3(.34,.105,.105),_team)
		_part("Elbow" + s,Vector3(k*.11,0,0),Vector3(.30,.082,.082),_trim)
		_part("Wrist" + s,Vector3(k*.057,0,0),Vector3(.145,.095,.09),_ink)
		_part("Thigh" + s,Vector3(0,-.17,0),Vector3(.142,.48,.15),_ink)
		_part("Knee" + s,Vector3(0,-.194,-.014),Vector3(.113,.48,.125),_trim)
		_part("Ankle" + s,Vector3(0,-.062,.044),Vector3(.13,.126,.253),_team)
	_rig.reset_bone_poses()
	return model


func _joint(id: String, parent: String, rest: Vector3) -> void:
	var index := _rig.add_bone(id)
	var delta := rest
	if not parent.is_empty():
		_rig.set_bone_parent(index,_rig.find_bone(parent))
		delta -= _joints[parent]
	_joints[id] = rest
	_rig.set_bone_rest(index,Transform3D(Basis.IDENTITY,delta))


func _part(bone: String, center: Vector3, size: Vector3, paint: Material) -> void:
	var joint := BoneAttachment3D.new()
	_rig.add_child(joint)
	joint.bone_name = bone
	var part := MeshInstance3D.new()
	var shell := SphereMesh.new()
	shell.radius = .5
	shell.height = 1.0
	shell.radial_segments = 16
	shell.rings = 8
	shell.material = paint
	part.mesh = shell
	part.position = center
	part.scale = size
	joint.add_child(part)
