## Metres in the packed academy's XZ plane. The baker and HUD share this frame.
extends RefCounted

const CENTER := Vector2(0, -130)
const SPAN := 768.0
const RADIUS := 54.0


static func world_to_uv(xz: Vector2) -> Vector2:
	return (xz - CENTER) / SPAN + Vector2(0.5, 0.5)


static func uv_to_world(uv: Vector2) -> Vector2:
	return (uv - Vector2(0.5, 0.5)) * SPAN + CENTER
