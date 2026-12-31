## Broad relief sampled once per planted shoe. Keep in step with rain_basin
## and surfaces.gdshaderinc. Fine grain and mortar remain shader details.
extends RefCounted


# hash(vec3(cell, 0)) in single precision, including the final product.
static func _hash(cell: Vector2) -> float:
	var q := cell * Vector2(.1031, .1030)
	q -= q.floor()
	var sum := q.dot(Vector2(q.y, 0.) + Vector2.ONE * 33.33)
	var h := Vector3(q.x, q.y, 0.) + Vector3.ONE * sum
	var v := Vector2(h.x + h.y, h.z)
	var product := (v * Vector2(v.y, 0.)).x
	return product - floorf(product)


static func _catchment(p: Vector2) -> float:
	var cell := p.floor()
	var local := p - cell
	var u := smoothstep(0., 1., local.x)
	var a := lerpf(_hash(cell), _hash(cell + Vector2.RIGHT), u)
	var b := lerpf(_hash(cell + Vector2.DOWN), _hash(cell + Vector2.ONE), u)
	return lerpf(a, b, smoothstep(0., 1., local.y)) - .5


static func depth(point: Vector3, supply: float, dirt: bool) -> float:
	var p := Vector2(point.x, -point.z) * Vector2(.73, 1.04)
	var glen := .69 * _catchment(p) + .31 * _catchment(p * 4.38 + Vector2.ONE * 5.21)
	return sqrt(supply) * (.49 if dirt else .565) - (.61 + glen)


static func amount(point: Vector3, up: float, supply: float, damp: float, dirt: bool) -> float:
	var film := damp if dirt else damp * .19
	if supply <= .02 or up <= .96:
		return film
	var d := depth(point, supply, dirt)
	var hold := smoothstep(.96, .996, up) * smoothstep(.02, .21, supply)
	var puddle := hold * smoothstep(-.043, .084, d)
	var water := .65 + .35 * smoothstep(.023, .21, d)
	return lerpf(film, maxf(film, water), puddle)
