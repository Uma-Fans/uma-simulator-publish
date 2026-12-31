## Compare only reachable objects. Scores and the switch margin are in metres.
extends RefCounted

const MARGIN := .12
const HOLD := .10
var _challenger := {}
var _seconds := 0.0


static func rank(offset: Vector3, forward: Vector3) -> float:
	var horizontal := offset.slide(Vector3.UP)
	var alignment := horizontal.normalized().dot(forward)
	# Deliberately facing a narrow slot lets a second seat win over the
	# nearer one. Adjacent tray and chair markers can share the same host.
	return horizontal.length() - .78 * alignment - .58 * smoothstep(.95, .998, alignment)


static func same(a: Dictionary, b: Dictionary) -> bool:
	return a.get("kind") == b.get("kind") and a.get("node") == b.get("node") \
			and a.get("slot") == b.get("slot") and a.get("action") == b.get("action")


func reset() -> void:
	_challenger = {}
	_seconds = 0.0


# Both inputs must be freshly checked. Never keep the old dictionary's
# marker, path, ownership or availability for the duration of the hold.
func select(current: Dictionary, best: Dictionary, delta: float) -> Dictionary:
	if not current or not best or same(current, best):
		reset()
		return best
	if best.score > current.score - MARGIN:
		reset()
		return current
	if not same(_challenger, best):
		_challenger = best
		_seconds = 0.0
	_seconds += delta
	if _seconds + .000001 < HOLD:
		return current
	reset()
	return best
