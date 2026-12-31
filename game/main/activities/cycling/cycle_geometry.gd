extends RefCounted

# Model metres, +Z forward. The pose solver uses the same hard points as the mesh.
const SADDLE := Vector3(0, 0.766, -0.095)
const AXLE := Vector3(0, 0.26, 0.052)
const RADIUS := 0.295
const FRONT := Vector3(0, RADIUS, 0.58)
const REAR := Vector3(0, RADIUS, -0.395)
const PLATFORM := 0.015
const BAR_RISE := .073
const ARM := 0.15


static func pedal(side: float, crank: float) -> Vector3:
	return AXLE + Vector3(side * 0.117, PLATFORM + side * ARM * cos(crank), side * ARM * sin(crank))


static func grip(side: float) -> Vector3:
	return Vector3(side * 0.212, 0.945 + BAR_RISE, 0.385)
