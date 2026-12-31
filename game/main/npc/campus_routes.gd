extends RefCounted

const Plan := preload("res://game/main/apis/npc/models/NpcPlan.gd")

# World axes, in metres. Each path is traversable in both directions using the player capsule.
# Shared connecting walks let the trainee meet runners away from their training station.
# Turn around beside the starting player, clear of the spring arm and camera.
const COURT := [
	Vector3(-0.45,0.06,-69.5), Vector3(0,0.06,-78), Vector3(-6.22,0.08,-84),
	Vector3(-6.22,0.08,-90), Vector3(0,0.08,-98), Vector3(0,0.10,-119)
]
const EAST_COURT := [
	Vector3(3.8,0.06,-69), Vector3(3.8,0.06,-78), Vector3(6.22,0.08,-84),
	Vector3(6.22,0.08,-90), Vector3(2.4,0.08,-98), Vector3(2.4,0.10,-111)
]
const LIBRARY := [
	Vector3(0,0.10,-119), Vector3(-31.686,0.10,-119),
	Vector3(-31.686,0.10,-127.056), Vector3(-32.16,0.10,-127.056)
]
const DINING := [
	Vector3(-3.75,0.06,-67.3), Vector3(-10,0.07,-67), Vector3(-12.97,0.07,-65.37),
	Vector3(-13.95,0.07,-64.27), Vector3(-45.14,0.08,-63), Vector3(-51,0.09,-62.96),
	Vector3(-51,0.10,-50.3), Vector3(-53.687,0.10,-50.3), Vector3(-53.687,0.10,-51.645)
]
const FRONT := [
	Vector3(0,0.07,-66), Vector3(0,0.07,-40), Vector3(0,0.07,-16), Vector3(0,0.07,20)
]
const DORMS := [
	Vector3(0,0.07,22.42), Vector3(-29,0.07,22.42), Vector3(-29,0.07,44),
	Vector3(-46.44,0.07,44), Vector3(-46.44,0.07,42.16), Vector3(-53.615,0.07,42.16)
]
const POOL := [
	Vector3(144,0.06,-29), Vector3(144,1.73,-42), Vector3(144,1.73,-43.4)
]
const GYM := [
	Vector3(166,0.09,-30.7), Vector3(167.55,0.09,-32), Vector3(167.55,0.09,-54.2),
	Vector3(163.5,0.09,-54.2)
]
const SHELTER := [
	Vector3(65,.06,-42), Vector3(55,.06,-42), Vector3(49,.06,-42), Vector3(49,.06,-39.5)
]
const PITCH := [
	Vector3(-148.42,0.05,-56.58), Vector3(-148.42,0.05,-46),
	Vector3(-139,0.05,-46), Vector3(-139,0.05,-56)
]
const STRAIGHT := [
	Vector3(-52,0.066,-241.85), Vector3(-23,0.066,-241.85),
	Vector3(21,0.066,-241.85), Vector3(51,0.066,-241.85)
]
const HALL := [
	Vector3(144,1.73,-42), Vector3(138,1.73,-42), Vector3(138,1.73,-43)
]
const ROUTES := [COURT,LIBRARY,DINING,FRONT,POOL,GYM,PITCH,STRAIGHT,HALL,SHELTER,EAST_COURT,DORMS]


static func for_plan(plan: Plan, index: int) -> Array:
	if index % 5 == 4:
		return [COURT, FRONT, DINING][plan.runnerId % 3]
	match plan.activity:
		"Study": return LIBRARY
		"Swimming": return POOL if index%2 == 0 else HALL
		"Cycling": return SHELTER
		"Football": return PITCH
		"Sprint": return STRAIGHT
	return FRONT if plan.action == "Race" else DINING


static func activity(plan: Plan) -> String:
	return plan.action if plan.activity == null else plan.activity
