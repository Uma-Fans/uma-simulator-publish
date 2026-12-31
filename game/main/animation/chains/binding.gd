## Discover passive bones once per rig. Links are ordered from root to tip
## so motion and support passes can use the same parent-space chain.
extends RefCounted

const Pose := preload("res://game/main/animation/pose.gd")
enum Kind { BANG, LOCK, BACK, BOW, CAPE, HEM, ORNAMENT }

# Root rotations for a full arm swing, in parent axes (radians).
# Mirror yaw and roll at bind time. These are measured per fastening in
# Blender, including both edges of the stitched mantle and jacket fronts.
const SWING_FIT := {
	"symboli-rudolf": {"Sp_Sh_Mantle0_B": Vector3(.035, .089, -.149)},
	"fuji-kiseki": {"Sp_Wa_Jacket0_F": Vector3(-.059, .197, .150)},
	"vodka": {"Sp_Si_Jacket0_F": Vector3(.055, .084, .119)},
	"maruzensky": {"Sp_Hi_Ribbon1_": Vector3(-.109, .341, .089)},
	"tm-opera-o": {
		"Sp_Ch_Mantle0_": Vector3(.128, .280, .246),
		"Sp_Ch_Mantle1_": Vector3(.101, .276, -.046),
	},
	"tokai-teio": {"Sp_Ch_Mantle1_": Vector3(.003, -.014, -.103)},
	"air-groove": {"Sp_Ch_Mantle0_": Vector3(.016, .328, -.060)},
}


class Link:
	var bone: StringName
	var kind: Kind
	var index: int
	var side: float
	var rear: bool
	var head: bool
	var belt: bool
	var boot: bool
	var length: float
	var above: bool
	var mane: bool
	var edge: Vector3
	var rest_direction := Vector3.ZERO  # Root to tip, including the authored curve.
	var parent: StringName
	var shoulder_room := Vector3.ZERO
	# Constant per-link response terms. Airflow, turns and immersion
	# remain live inputs to the integrator.
	var wave: int
	var tension: float
	var lift: float
	var long_tie: float
	var span: float
	var rate: float
	var flex: float
	var swing_room := Vector3.ZERO
	var angle := Vector3.ZERO
	var velocity := Vector3.ZERO
	var fold := Quaternion.IDENTITY


static func collect(p: Pose, slug: String) -> Array[Link]:
	var links: Array[Link] = []
	if not p.rest.has(&"Head"):
		return links
	for bone in p.rest:
		var name := String(bone)
		if not name.begins_with("Sp_") or not name.ends_with("_00"):
			continue
		var kind: Kind
		var point: Vector3 = p.rest[bone]
		var axis := "Head" if name.begins_with("Sp_He_") else "Hip"
		var v: Vector3 = (point - p.rest[axis]) / p.size
		if name.begins_with("Sp_He_Hair"):
			kind = Kind.BACK if v.z < 0 else (Kind.BANG if absf(v.x) < .070 else Kind.LOCK)
		elif "Ribbon" in name or "Robbon" in name:
			kind = Kind.BOW
		elif "Mantle" in name:
			kind = Kind.CAPE
		elif "Jacket" in name:
			kind = Kind.HEM
		elif name.begins_with("Sp_He_Ear") or name.begins_with("Sp_He_Acc"):
			kind = Kind.ORNAMENT
		else:
			continue
		var prefix := name.trim_suffix("00")
		var chain: Array[StringName] = []
		for i in 16:
			var segment := StringName(prefix + "%02d" % i)
			if not p.rest.has(segment):
				break
			chain.append(segment)
		var end: Vector3 = p.rest[chain.back()]
		for i in chain.size():
			var link := Link.new()
			link.bone = chain[i]
			link.kind = kind
			link.index = i
			link.mane = i == 0 and name.begins_with("Sp_He_Hair4_")
			link.parent = p.rig.get_bone_name(p.rig.get_bone_parent(p.rig.find_bone(link.bone)))
			if i + 1 < chain.size():
				link.edge = p.rest[chain[i+1]] - p.rest[chain[i]]
			link.side = signf(v.x) if absf(v.x) > .009 else 0.0
			link.length = point.distance_to(end) / p.size
			link.head = axis == "Head"
			link.belt = name.begins_with("Sp_Hi_") or name.begins_with("Sp_Wa_") or name.begins_with("Sp_Si_")
			link.boot = name.begins_with("Sp_Kn_") or name.begins_with("Sp_An_")
			link.rear = end.z < p.rest[axis].z - .008 or v.z < -.017
			link.above = end.y > point.y + .028
			# The two narrow cuts meet the rear arm at different
			# edges. Bias the root in the knot's local axes.
			if i == 0 and kind == Kind.CAPE:
				var s := link.side
				if slug == "tm-opera-o" and name.begins_with("Sp_Ch_Mantle0_"):
					link.shoulder_room = Vector3(.116, -.063 * s, .30 * s)
				elif slug == "admire-vega" and name.begins_with("Sp_So_Mantle0_F"):
					link.shoulder_room = Vector3(-.034, -.37 * s, .215 * s)
			if i == 0:
				link.swing_room = _swing_room(link, slug, name)
				if link.head:
					link.rest_direction = point.direction_to(end)
			link.tension = 1.0 if i == 0 else .19
			match kind:
				Kind.BANG, Kind.LOCK:
					link.rate = 37.
				Kind.BACK:
					link.span = smoothstep(.078, .333, link.length)
					link.rate = 23.
					if not link.above and link.edge.y < .017 * p.size:
						if i == 0:
							link.lift = .27 + .21 * link.span + .134 * absf(link.side)
				Kind.CAPE, Kind.HEM, Kind.BOW:
					link.span = smoothstep(.09, .7, link.length)
					link.flex = 1.0 if kind == Kind.BOW else (.78 if kind == Kind.CAPE else .44)
					link.rate = 30. - 12. * link.span
					if link.belt and kind == Kind.BOW:
						link.long_tie = smoothstep(.625, 1.03, link.length)
				Kind.ORNAMENT:
					link.rate = 34.
			link.rate /= 1. + .112 * i
			links.append(link)
	return links


# The upper arm cuts two different arcs. Keep the long back panels behind
# the elbow, and let the long temple pieces float in front of the sleeve.
static func _swing_room(link: Link, slug: String, name: String) -> Vector3:
	var s := link.side
	if link.kind == Kind.BACK and not link.above and link.edge.y < 0.0:
		var span := smoothstep(.185, .294, link.length)
		return Vector3(.202, .161 * s, -.137 * s) * span
	if link.kind == Kind.LOCK and not link.above:
		return Vector3(-.282, .085 * s, .393 * s) * smoothstep(.163, .208, link.length)
	if slug == "tamamo-cross" and name.begins_with("Sp_Si_Jacket0_"):
		if "FLL" in name or "FRR" in name:
			return Vector3(-.235, .197 * s, -.242 * s)
		if "_F" in name:
			return Vector3(-.258, .297 * s, .048 * s)
		return Vector3(.016, -.102 * s, -.066 * s)
	if SWING_FIT.has(slug):
		for prefix: String in SWING_FIT[slug]:
			if name.begins_with(prefix):
				return SWING_FIT[slug][prefix] * Vector3(1, s, s)
	return Vector3.ZERO
