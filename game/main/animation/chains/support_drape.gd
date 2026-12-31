## Resolve contact with the supporting seat, bed, or bicycle after
## wind and swing have been applied to the same set of links.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
const Binding := preload("res://game/main/animation/chains/binding.gd")
const Kind := Binding.Kind
const Link := Binding.Link

# Side, rise, reach (mm in parent axes) and fold at a pedal or chair
# leg. Measured on the weighted ribbon, including the unweighted ends.
const BOOT_TIES := {
	"gold-ship": [Vector4(.2, 7.556, 1.847, .46), Vector4(-1.374, 3.361, -.455, .783)],
	"narita-top-road": [Vector4(1.884, -1.126, .203, .7), Vector4(0, 0, 0, 1)],
	"meisho-doto": [Vector4(10.247, 7.501, -7.193, .609), Vector4(3.084, -2.014, -6.269, .573)],
	"still-in-love": [Vector4(2.663, 8.36, -2.049, .785), Vector4(0, 0, 0, 1)],
	"mayano-top-gun-halloween": [Vector4(22.501, 10.872, -5.562, .205), Vector4(4.508, 5.71, 12.271, .74)],
}

var _outfit := ""
var _short_jacket := false
var _seat := preload("res://game/main/animation/chains/seat_fit.gd").new()


func bind(p: Pose, slug: String, short_jacket: bool) -> void:
	_outfit = slug
	_short_jacket = short_jacket
	_seat.bind(p, slug)


func reading(p: Pose) -> void:
	_seat.reading(p)


# Moving head and chest attachments pass above the back rail, then
# descend behind it. Low ties gather against the waist during a transfer.
func apply(p: Pose, links: Array[Link], support: Pose.Support, pressure: Vector2, delta: float) -> void:
	var bike := support in [Pose.Support.BIKE, Pose.Support.TRAINER]
	var bed := support == Pose.Support.BED
	var near := pressure.y
	if bike:
		near = maxf(near, smoothstep(.008, .136, p.mix))
	elif bed:
		near = maxf(near, p.mix)
	elif p.motion in [Pose.Motion.SIT, Pose.Motion.EAT]:
		near = maxf(near, smoothstep(0, .55, p.effort))
	if near <= 0:
		for link in links:
			link.fold = Quaternion.IDENTITY
		return
	var pillow := p.effort if bed else .0
	var axes := Quaternion.IDENTITY
	var frames := _torso(p)
	var point := Vector3.ZERO
	var scale := 1.0
	var detached := false
	for link in links:
		if link.boot and link.index == 0 and not bed and BOOT_TIES.has(_outfit):
			var tie: Vector4 = BOOT_TIES[_outfit][0 if bike else 1]
			if tie.w == 1.0:
				continue
			var press := near if bike else near * (1.0 - smoothstep(.12, .56, p.effort))
			p.gathers[link.bone] = lerpf(1.0, tie.w, press)
			p.offsets[link.bone] = Vector3(tie.x * link.side, tie.y, tie.z) * (.001 * press)
		var bow := bed and link.head and link.kind == Kind.BOW
		if link.kind in [Kind.BANG, Kind.LOCK, Kind.ORNAMENT] or not (link.rear or link.belt or bow):
			continue
		if link.index == 0:
			var joint := link.parent
			if joint in [&"Shoulder_L", &"ShoulderRoll_L", &"ShoulderRoll_R"]:
				joint = &"Chest"
			detached = not frames.has(joint)
			if detached:
				continue
			var frame: Transform3D = frames[joint]
			axes = frame.basis.get_rotation_quaternion()
			point = frame * (p.rest[link.bone] - p.rest[joint])
			scale = _gather(p, link, near, bike, bed)
			point = _clearance(p, link, point, axes, near, bike, bed)
		if detached or link.edge.is_zero_approx():
			continue
		var q: Quaternion = p.turns[link.bone]
		var direction := axes * (q * link.edge)
		var target := direction.normalized()
		var force := smoothstep(.096, .245, link.length)
		if link.belt:
			# Low bows cannot pass over the rail with the shoulder.
			target = Vector3(link.side, -.08, .38)
			if link.side == 0:
				target = Vector3(0, -.87, -.33)
			elif not bed and not bike:
				target = target.lerp(Vector3(link.side * .036, -.76, .53), 1.0 - p.effort)
			if bed:
				target = target.lerp(Vector3(target.x, .05, .46), pillow)
			force = .84 if link.side != 0 else .25
			if bed and _short_jacket and link.kind == Kind.HEM:
				var local := p.rest[link.bone] - p.rest.Hip
				var high := smoothstep(.0, .106, local.z)
				var forward := .07 + .74 * high * (1.0 - pillow)
				target = frames.Spine.basis * Vector3(.14 * link.side, -1, forward)
				force = .91
			if not bike and not bed and (link.kind == Kind.HEM or link.parent == &"Spine"):
				var settle := smoothstep(.29, .824, p.effort)
				# The first part of a jacket falls between forearm and hip.
				# Roll the remaining length forwards across the lap.
				var local := p.rest[link.bone] - p.rest.Hip
				var high := point.y - p.shift.y - p.rest.Hip.y
				var front := smoothstep(.008, .059, local.z / p.size)
				var ratio := clampf((high - .095 * p.size) / (link.edge.length() * scale), .06, .995)
				var along := Vector3(-.082 * link.side, -ratio, sqrt(1 - ratio * ratio))
				var outside := Vector3(.396 * link.side, -1, .042)
				target = target.lerp(outside.lerp(along, front), settle)
				force = lerpf(force, .965, settle)
		elif bike:
			if not link.head:
				continue
			var rise := .63 if link.index == 0 else -.084
			target = Quaternion(Vector3.RIGHT, rise * smoothstep(.34, .68, link.length)) * target
		elif link.head or link.kind == Kind.CAPE:
			var fan := link.side * (.233 if link.index < 2 else .085)
			if bed:
				target = _on_bed(p, link, point, scale, fan)
				force = smoothstep(.098, .206, link.length)
			else:
				target = _over_rail(p, link, point, fan)
		else:
			continue
		if link.kind == Kind.BACK and not bike:
			target = _outside(frames.Head, point, target, bed)
		var align := Quaternion(direction.normalized(), target.normalized())
		var fold := Quaternion.IDENTITY.slerp(axes.inverse() * align * axes, near * force)
		fold = _filter(link, fold, bike, delta)
		q = fold * q
		p.turns[link.bone] = q
		axes = (axes * q).normalized()
		point += axes * link.edge * scale
	if bed:
		_seat.bed(p, near)
	elif not bike:
		_seat.apply(p, near)


func _torso(p: Pose) -> Dictionary:
	var axes := Quaternion.IDENTITY
	var anchor := p.rest.Hip + p.shift
	var last := p.rest.Hip
	var frames := {}
	for bone in ["Hip", "Waist", "Spine", "Chest", "Neck", "Head"]:
		anchor += axes * (p.rest[bone] - last)
		axes *= p.turns[bone]
		last = p.rest[bone]
		frames[bone] = Transform3D(Basis(axes), anchor)
	return frames


func _gather(p: Pose, link: Link, near: float, bike: bool, bed: bool) -> float:
	var scale := 1.0
	if link.belt:
		var span := .207 if bike else .22
		var tuck := near
		if bike or (bed and link.length > .8):
			tuck = 1.0 - pow(1.0 - near, 3)
		scale = lerpf(1, minf(1, span / maxf(link.length, .01)), tuck)
		if bed and _short_jacket and link.kind == Kind.HEM:
			# Gather the hem during the leg swing. Let it hang again on
			# the mattress when the hips and knees have straightened out.
			var fraction := maxf(p.mix, near) * (1.0 - smoothstep(.54, 1.0, p.effort))
			scale *= 1.0 - (.49 if _outfit == "fuji-kiseki" else .415) * fraction
	elif bed and (link.head or link.kind == Kind.CAPE):
		var compact := .631 if link.kind == Kind.CAPE else .718 - .168 * smoothstep(.76, .9, link.length)
		if link.kind == Kind.CAPE and _outfit == "matikane-tanhauser":
			compact -= .256 * smoothstep(.08, .77, p.effort)
		elif link.head and _outfit == "tamamo-cross":
			compact -= (.128 if link.kind == Kind.BOW else .091) * smoothstep(.05, .89, p.effort)
		scale = lerpf(1, compact, near * smoothstep(.13, .31, link.length))
	if not bike and not bed and link.kind == Kind.HEM:
		var length := maxf(.01, link.length)
		var above := (p.rest[link.bone].y - p.rest.Hip.y) / p.size
		var folded := clampf((above - .081) / length, .53, .81)
		scale = lerpf(scale, minf(scale, folded), smoothstep(.27, .82, p.effort))
	if scale < 1:
		p.gathers[link.bone] = scale
	return scale


func _clearance(p: Pose, link: Link, point: Vector3, axes: Quaternion,
		near: float, bike: bool, bed: bool) -> Vector3:
	var pillow := p.effort if bed else .0
	var raise_by := .0
	if link.head and bed:
		var crown := smoothstep(.177, .202, p.rest[link.bone].y - p.rest.Head.y)
		raise_by = .058 * crown * pillow
		if _outfit == "rigantona" and link.bone == &"Sp_He_Hair4_C_00":
			raise_by += .058 * pillow
		if _outfit == "satono-diamond" and link.bone == &"Sp_He_Hair4_C_00":
			raise_by -= .024 * pillow
	elif link.belt:
		if bed:
			raise_by = clampf(.804 - point.y, 0, .149) * near
		elif not bike:
			raise_by = clampf(.645 - point.y, 0, .085) * near
	elif link.kind == Kind.CAPE and not bike:
		raise_by = clampf((.904 if bed else 1.076) - point.y, 0, .117) * near
	if not is_zero_approx(raise_by):
		p.offsets[link.bone] = axes.inverse() * Vector3.UP * raise_by
		point.y += raise_by
	# Final clearance of the thick centre locks, measured with the
	# fitted head and the mattress on the same Blender take.
	if bed and pillow > 0 and link.bone == &"Sp_He_Hair4_C_00" and _outfit in ["rigantona", "satono-diamond"]:
		var slide := Vector3(-.007825, -.01058, -.00348) if _outfit == "rigantona" else Vector3(-.001446, .002142, -.009481)
		slide.x *= p.lateral
		p.offsets[link.bone] = p.offsets.get(link.bone, Vector3.ZERO) + axes.inverse() * slide * pillow
	if bed and link.bone == &"Sp_He_Hair4_R_00" and _outfit == "satono-diamond":
		var draw := .036 * sin(PI * pillow)
		p.offsets[link.bone] = axes.inverse() * Vector3.UP * draw
	if link.belt and not bike and not bed and link.kind == Kind.HEM and p.effort > .32:
		var tuck := Vector3(.014 * -link.side, -.013, -.024) * smoothstep(.32, .86, p.effort)
		p.offsets[link.bone] = p.offsets.get(link.bone, Vector3.ZERO) + axes.inverse() * tuck
		point += tuck
	if not bike and not bed and link.belt and link.kind == Kind.BOW:
		var inside := Vector3(-.044 * link.side, .021, .029) * near * (1.0 - p.effort)
		p.offsets[link.bone] = p.offsets.get(link.bone, Vector3.ZERO) + axes.inverse() * inside
		point += inside
	return point


func _on_bed(p: Pose, link: Link, point: Vector3, scale: float, fan: float) -> Vector3:
	var pillow := p.effort
	var pillow_line := smoothstep(.288, .54, -point.z)
	var mattress := maxf(.62, p.support_height)
	var floor_y := mattress + .172 + .133 * pillow_line * pillow
	var elbow := -.39 if link.side < 0 else -.174
	elbow *= p.lateral
	var spread := clampf((elbow - point.x) * 3.1, -.78, .78)
	var sag := clampf((floor_y - point.y) / maxf(.062, link.edge.length() * scale), -1.43, .51)
	var under := smoothstep(.1, .93, pillow)
	var target := Vector3(lerpf(fan, spread, under), sag, lerpf(-.77, 1.05, under))
	target.x -= p.lateral * (.98 if link.side > 0 else .87) * sin(PI * under)
	if _outfit == "tamamo-cross" and link.head and link.side != 0:
		target.x += link.side * .74 * under
		target.z -= .58 * under
	return target


func _over_rail(p: Pose, link: Link, point: Vector3, fan: float) -> Vector3:
	var close := smoothstep(.16, .99, p.effort)
	var reach := lerpf(.831, .429, close)
	var rail := maxf(.0, p.support_height - .506)
	var height := maxf(.0, point.y - rail - lerpf(1.114, 1.041, close))
	var angle := atan2(maxf(.103, point.z + reach), height)
	angle += .085 * (1.0 - close) + .078 * sin(PI * close)
	var over := smoothstep(reach - .087, reach + .194, -point.z - link.edge.z * .52)
	angle = lerpf(angle, .06, over)
	var approach := Vector3(fan, -cos(angle), -sin(angle))
	if p.seat_back.is_zero_approx() or (link.kind == Kind.CAPE and link.length < .5):
		return approach
	# Aim over the actual upper edge of the occupied chair. As each
	# link passes the rail it gives way to gravity.
	var loose := link.length < .382 or _outfit in ["agnes-digital", "mayano-top-gun-halloween", "silence-suzuka", "vodka"]
	if link.kind == Kind.BACK and loose and _outfit not in ["rigantona", "fenomeno", "satono-diamond"]:
		var to_back := .093 + point.z
		var settle := smoothstep(.02, .434, p.effort)
		var spread := clampf((.061 * link.side - point.x) / maxf(.028, link.edge.length()), -.52, .52)
		var direction := Vector3(spread, -1, -clampf(to_back / maxf(.028, link.edge.length()), -.46, 1.31))
		return approach.lerp(direction.normalized(), settle)
	var trim := .0
	if _outfit in ["calstone-light-o", "satono-diamond"]:
		trim = .061
	elif _outfit in ["rigantona", "hishi-amazon"]:
		trim = .038
	elif _outfit in ["narita-brian", "maruzensky", "speed-symboli", "oguri-cap", "tamamo-cross", "symboli-rudolf"]:
		trim = .024
	var rear := p.seat_back.y + .064 + trim
	var gap := point.z + rear
	var clear := point.y - p.seat_back.x - .088 - trim
	var tangent := atan2(maxf(.028, gap), maxf(.025, clear))
	var hang := smoothstep(-.048, .062, -gap - link.edge.z * .34)
	tangent = lerpf(tangent, .08, hang)
	var fall := Vector3(.46 * fan, -cos(tangent), -sin(tangent))
	return approach.lerp(fall, smoothstep(.66, 1.0, p.effort))


func _outside(head: Transform3D, point: Vector3, target: Vector3, bed: bool) -> Vector3:
	# The initial tangent stays outside the temples as the tip
	# sweeps round on the pillow or over the chair.
	var delta := head.basis.inverse() * (point - head.origin)
	var rel := head.basis.inverse() * target
	var guard := 1.0 - smoothstep(.01, .21, -delta.y)
	rel.z = lerpf(rel.z, minf(rel.z, -.165 if bed else -.014), guard)
	if absf(delta.x) > .045:
		rel.x = lerpf(rel.x, maxf(.036, rel.x * signf(delta.x)) * signf(delta.x), guard)
	return head.basis * rel


func _filter(link: Link, fold: Quaternion, bike: bool, delta: float) -> Quaternion:
	if not bike and delta > 0:
		# Smooth the pressure correction along the rail. It changes
		# fastest at a free tip as the parent clears the support.
		var gap := link.fold.angle_to(fold)
		if gap > .001:
			var step := (1.0 - exp(-97 * delta)) * gap
			var step_max := 17.4 * delta
			step /= pow(1.0 + pow(step / step_max, 4), .25)
			fold = link.fold.slerp(fold, step / gap)
	link.fold = fold
	return fold
