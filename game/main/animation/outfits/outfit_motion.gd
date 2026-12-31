## Bind only the panels and secondary chains carried by this outfit.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const Fit := preload("res://game/main/animation/outfits/outfit_fit.gd")
const StrideState := preload("res://game/main/animation/stride/stride_state.gd")
const Clearance := preload("res://game/main/animation/outfits/outfit_clearance.gd")
const FRONT := [&"Sp_Hi_MSkirt0_FL_00", &"Sp_Hi_MSkirt0_FR_00"]
const CORNER := [&"Sp_Hi_MSkirt0_FLL_00", &"Sp_Hi_MSkirt0_FRR_00"]
const SIDE := [&"Sp_Hi_MSkirt0_L_00", &"Sp_Hi_MSkirt0_R_00"]
const CENTRE := &"Sp_Hi_MSkirt0_F_00"
const REAR := [&"Sp_Hi_MSkirt0_B_00", &"Sp_Hi_MSkirt0_BL_00", &"Sp_Hi_MSkirt0_BR_00"]
const DRAPE_WEIGHTS := [.12, .44, .31, .13]

var _clearance := Clearance.new()
var pose: Pose
var _slug: String
var palm_rest := .0
var cuff_load := .0
var _walk_room := 0.0
var _back_lift := 0.0
var _knee := Vector4.ZERO
var _cuff := Vector2.ZERO
var _sash := false
var _trim := Vector3.ZERO
var _panels: Dictionary[StringName, float] = {}
var secondary := preload("res://game/main/animation/chains/secondary_motion.gd").new()
var _surge_panel: StringName
var _front_trim: Quaternion
var _side_trim: Array[Quaternion] = []
var _layers: Dictionary[StringName, StringName] = {}


func bind(model: Node3D, skeleton: Pose, slug := "") -> void:
	pose = skeleton
	# A slug identifies the face, but only the original GLB has per-costume
	# clearance tables. Other cuts use the measured panels and neutral fit.
	if model.has_meta("wardrobe_style"):
		slug = "wardrobe/" + str(model.get_meta("wardrobe_style"))
	secondary.bind(pose, slug)
	_panels.clear()
	_layers.clear()
	if not pose.rig:
		return
	if slug.is_empty():
		slug = model.scene_file_path.get_file().get_basename() if model.scene_file_path.ends_with(".glb") else String(model.name)
	_slug = slug
	palm_rest = Fit.PALM_REST.get(slug, 0.0)
	cuff_load = 1.0 if slug in ["grass-wonder", "gold-ship", "mejiro-mcqueen", "super-creek-mummy", "twin-turbo"] else .0
	_trim = Fit.FIT.get(slug, Vector3.ZERO)
	match slug:
		"agnes-digital":
			_surge_panel = &"Sp_Hi_MSkirt0_FL_00"
		"gold-ship":
			_surge_panel = &"Sp_Hi_MSkirt0_FLL_00"
		_:
			_surge_panel = &""
	_front_trim = Quaternion(Vector3.LEFT, _trim.x)
	_side_trim = [Quaternion(Vector3.BACK, _trim.y), Quaternion(Vector3.BACK, -_trim.y)]
	pose.sleeve_room = _trim.z
	# Turn the wide cuff past the hanging curl as the hand rises.
	pose.wave_room = Vector3(.205, .42, -.175) if slug == "twin-turbo" else Vector3.ZERO
	pose.rail_space = Fit.RAIL_SPACE.get(slug, .04)
	pose.table_rest = Fit.TABLE_REST.get(slug, Vector2.ZERO)
	pose.lap_height = Fit.LAP.get(slug, Vector2(.14, .14))
	_walk_room = Fit.WALK_ROOM.get(slug, .40 * _trim.z)
	_back_lift = Fit.BACK_LIFT.get(slug, 0.0)
	_knee = Fit.KNEE_FIT.get(slug, Vector4.ZERO)
	_cuff = Fit.CUFF_FIT.get(slug, Vector2.ZERO)
	_sash = slug == "matikane-tanhauser" and pose.rest.has("Sp_Hi_MSkirt1_F_00")
	for bone in pose.rest:
		var name := String(bone)
		if not name.ends_with("_00"):
			continue
		if name.contains("_MSkirt"):
			# The root-to-hem distance varies more than threefold, even
			# among outfits on the same body. Keep it in rider units.
			var tip := bone
			for i in range(1, 9):
				var next := StringName(name.trim_suffix("00") + "%02d" % i)
				if not pose.rest.has(next):
					break
				tip = next
			_panels[bone] = pose.rest[bone].distance_to(pose.rest[tip]) / pose.size
		if name.begins_with("Sp_Hi_MSkirt1_") or name.begins_with("Sp_Hi_MSkirt2_"):
			var part := name.get_slice("_", 3)
			if pose.rest[bone].z < pose.rest.Hip.z:
				part = "B" if part.length() == 1 else part
			_layers[bone] = "Sp_Hi_MSkirt0_" + part + "_00"
	_clearance.bind(pose, _slug, _trim, _sash, _panels)


func knee_clearance(drive: float, power: float) -> Vector2:
	return Vector2(_knee.z, _knee.w) * (smoothstep(.85, 1.67, drive) * power)


# Abduction of upper arm and forearm, then their forward inclination.
# Extra room at the bottom of a breath for a long side lock or chest tie.
func recovery_room() -> float:
	match _slug:
		"hishi-amazon": return .065
		"mejiro-mcqueen": return .147
		"silence-suzuka": return .082
		"grass-wonder", "taiki-shuttle": return .058
		"twin-turbo": return .042
		"daiwa-scarlet", "maruzensky", "narita-brian", "fenomeno", "special-week", "tamamo-cross", "speed-symboli": return .037
	return -.008


func recovery_pitch() -> float:
	return .46 if _slug == "hishi-amazon" else 1.0


func resting_arm() -> Vector4:
	var standard := Vector4(.208, .208, .28, .78) if _panels else Vector4(.19, .15, .015, .448)
	return Fit.CUFF_REST.get(_slug, standard)


func hang(amount: float) -> void:
	if amount <= 0:
		return
	var tuck: float = Fit.SIDE_REST.get(_slug, .0) * amount
	if not tuck:
		return
	for name in _panels:
		if not pose.turns.has(name):
			continue
		var part := name.get_slice("_", 3)
		var side := 1.0 if part.ends_with("L") else -1.0
		var weight := 1.0 if part in ["L", "R", "FLL", "FRR"] else .0
		if part in ["FL", "FR", "BL", "BR", "BLL", "BRR"]:
			# Wide flounces take up the fold across adjacent gores.
			weight = (.5 if part.length() == 3 else .22) if tuck >= .25 * amount else .08
		if weight > 0:
			pose.turns[name] = Quaternion(Vector3.BACK, -side * tuck * weight) * pose.turns[name]


func arm_offset(sign_x: float, space: float, run: float, fast: float, passing: float) -> Quaternion:
	var roll := space + lerpf(_walk_room, _trim.z, run)
	# The cropped jacket ends level with the elbow. Give the arm a
	# short outside path, tapering off where the swing already opens.
	if _slug == "tamamo-cross":
		roll += .166 * (1 - smoothstep(.12, .44, space))
	var yaw := sign_x * _cuff.x * fast * passing
	return Quaternion.from_euler(Vector3(_cuff.y * fast, yaw, sign_x * roll))


# The panels start above the hip. Counter pelvic tilt before fitting them
# to the actual raised femur. Keep object-specific seated poses independent.
func fit(moving: float, run: float, fast: float, power: float, local := false) -> void:
	if not pose.rest.has(FRONT[0]):
		return
	var hip: Quaternion = Quaternion.IDENTITY if local else pose.turns.Hip
	var level := Quaternion.IDENTITY.slerp(hip.inverse(), .9)
	var apron := pose.rest.has("Sp_Wa_MSkirt0_F_00")
	var spread := .07 + .02 * run + .01 * fast + .14 * power
	var peak := 0.0
	for i in 2:
		var sign_x := 1.0 if i == 0 else -1.0
		var thigh := hip * pose.turns[Pose.THIGH[i]]
		var femur := thigh * (pose.rest[Pose.KNEE[i]] - pose.rest[Pose.THIGH[i]])
		var lift := .005 + .86 * maxf(0, atan2(femur.z, -femur.y))
		if local and pose.motion in [Pose.Motion.BIKE, Pose.Motion.SIT, Pose.Motion.EAT, Pose.Motion.SET]:
			var tight := .17 if pose.motion == Pose.Motion.SET else .094
			if pose.motion == Pose.Motion.BIKE:
				tight = minf(.073, _trim.x * .218)
			lift -= tight * smoothstep(.2, .92, lift)
		if not local and _slug == "super-creek-mummy":
			# The stiff diagonal band shares vertices with the pelvis.
			# Let it slide back 14 mm as the hip closes against the thigh.
			var fold := smoothstep(.86, 1.47, atan2(femur.z, -femur.y))
			pose.offsets[FRONT[i]] = Vector3.FORWARD * (.014 * fold * power)
		var forward := maxf(0, femur.normalized().z)
		lift += _knee.x * forward * forward
		peak = maxf(peak, lift)
		if apron:
			continue
		var opening := sign_x * _knee.y * forward * forward
		if local and pose.motion == Pose.Motion.BIKE:
			opening += sign_x * .092 * forward
		if local:
			# Flexion and abduction both matter for a leg reaching up a wall.
			# Roll about the femur's lifted frame, so lateral room remains
			# available when the thigh approaches horizontal.
			var sideways := maxf(0, asin(clampf(sign_x * femur.normalized().x, -1, 1)))
			var width := (.99 if pose.motion == Pose.Motion.CLIMB else .8) * sideways
			var bend := .035 * minf(1.0, lift) if pose.motion == Pose.Motion.CLIMB else 0.0
			if pose.motion == Pose.Motion.LEAP:
				bend += .173 * smoothstep(.99, 1.45, lift)
			_cover(FRONT[i], sign_x, .55 * (spread + width), lift + bend, opening)
			_cover(CORNER[i], sign_x, spread + width, lift * .65 + bend, opening)
			_cover(SIDE[i], sign_x, .75 * spread + width + bend, lift * sideways * .18, 0)
			continue
		_panel(FRONT[i], i, level, sign_x * spread * .55, lift, moving, opening)
		_panel(CORNER[i], i, level, sign_x * spread, lift * .62, moving, opening)
		_panel(SIDE[i], i, level, sign_x * spread * .75, 0, moving)
	if apron:
		_drape(level, peak, moving, run, fast, power)
		return
	_panel(CENTRE, 0, level, 0, peak * .94, moving)
	for layer in _layers:
		pose.turns[layer] = pose.turns.get(_layers[layer], Quaternion.IDENTITY)
	if _sash:
		# The offset sash crosses the left cuff if it follows the full hem.
		var front := pose.turns.Sp_Hi_MSkirt1_F_00
		var pitch := .4 * power * smoothstep(.32, .9, peak)
		pose.turns.Sp_Hi_MSkirt1_F_00 = Quaternion(Vector3.DOWN, .25 * power) * front * Quaternion(Vector3.RIGHT, pitch)


# A single woven panel spans both legs on long split outfits. Lifting its
# edges independently would stretch the hem across the stride.
func _drape(level: Quaternion, peak: float, moving: float, run: float, fast: float, power: float) -> void:
	var pitch := .09 + .93 * peak + .055 * run
	var waist := (pose.turns.Hip * pose.turns.Waist).inverse()
	var top := Quaternion(Vector3.LEFT, pitch)
	pose.turns.Sp_Wa_MSkirt0_F_00 = Quaternion.IDENTITY.slerp(waist * top, moving)
	var bend := pitch * .79 + .14 * run + .14 * fast + .14 * power
	for side: String in ["FL", "FR"]:
		var prefix := "Sp_Hi_MSkirt0_" + side + "_"
		var root := prefix + "00"
		if pose.rest.has(root):
			pose.turns[root] = Quaternion.IDENTITY.slerp(level * top, moving)
		for i in DRAPE_WEIGHTS.size():
			var bone := prefix + "%02d" % (i + 2)
			if pose.rest.has(bone):
				pose.turns[bone] = Quaternion(Vector3.RIGHT, bend * moving * DRAPE_WEIGHTS[i])


func _cover(name: StringName, s: float, width: float, lift: float, yaw: float) -> void:
	if pose.rest.has(name):
		var pitch := lift + (_trim.x if name != SIDE[0] and name != SIDE[1] else 0.0)
		var turn := Quaternion(Vector3.LEFT, pitch) * Quaternion(Vector3.BACK, s * (width + _trim.y))
		pose.turns[name] = Quaternion(Vector3.UP, yaw) * turn


func _panel(bone: StringName, i: int, level: Quaternion, spread: float, lift: float, moving: float, opening := 0.0) -> void:
	if pose.rest.has(bone):
		var panel := level * Quaternion(Vector3.BACK, spread) * Quaternion(Vector3.LEFT, lift)
		if bone != SIDE[i]:
			panel *= _front_trim
		if bone != CENTRE:
			panel = _side_trim[i] * panel
		pose.turns[bone] = Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, opening) * panel, moving)


func follow(beat: float, moving: float, run: float, wind: float, bank: float) -> void:
	# Let the back hem follow the heel as the walking foot rolls off the ground.
	var step := sin(beat - .14)
	var rear := _back_lift + moving * .075 * (1.0 - run) * step * step
	rear += wind * (.205 + .058 * sin(beat * 2 - .7))
	for name: StringName in REAR:
		if pose.rest.has(name):
			pose.turns[name] = Quaternion(Vector3.RIGHT, rear)
	secondary.ground = Vector3(beat, wind, -.55 * bank)


# Fit in pelvis space. A swimmer and a reclining reader need the same thigh
# clearance after the whole body rotates. Rear panels follow the support.
func activity(beat: float, wind: float, rear: float, sway: float) -> void:
	var open := .29 if pose.motion != Pose.Motion.SET else .56
	fit(1.0, 1, .65, open, true)
	for bone: StringName in REAR:
		if pose.rest.has(bone):
			var side := 0 if bone == REAR[0] else (1 if bone == REAR[1] else -1)
			var response := wind * .08 * sin(2 * beat - .65 + side * .32)
			pose.turns[bone] = Quaternion.from_euler(Vector3(rear + response + _back_lift, sway * .25, side * .05))
	for layer in _layers:
		if String(_layers[layer]).contains("_B"):
			pose.turns[layer] = pose.turns.get(_layers[layer], Quaternion.IDENTITY)
	_clearance.pressure()
	secondary.action = Vector3(beat, wind, sway)


func finish_frame(state: StrideState, launch: float, easing: bool, racing: bool) -> void:
	if racing and _surge_panel != &"" and state.speed > 20:
		_race_surge(state)
	_clearance.apply(state, launch, easing)


func passage(support: Pose.Support, pressure: Vector2, delta: float) -> void:
	_clearance.passage(support, pressure)
	secondary.drape(pose, support, pressure, delta)


# Sustained acceleration out of a bend brings the left knee against
# a long seam. Lifting the whole front would catch the opposite hand.
func _race_surge(state: StrideState) -> void:
	var load := smoothstep(.03, .64, state.drive)
	var lift := .012
	if _slug == "agnes-digital":
		# The inside thigh also sweeps this seam on a steady bank.
		load = maxf(load, .32 * smoothstep(.02, .08, state.bank))
		lift = .052
	if load > 0.0 and pose.turns.has(_surge_panel):
		var surge := (1.0 - pose.mix) * smoothstep(20, 21, state.speed) * load
		pose.turns[_surge_panel] = Quaternion(Vector3.LEFT, lift * surge) * pose.turns[_surge_panel]
