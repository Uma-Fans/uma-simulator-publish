## A local cast for walks outside an active career. Slot numbers never enter a career request.
extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")
const Walker := preload("res://game/main/npc/walker.gd")
const Paths := preload("res://game/main/npc/campus_routes.gd")
const Roster := preload("res://game/main/player/character_roster.gd")

const GROUPS := [
	{"route":Paths.COURT, "count":4, "activity":"Courtyard", "tip":"campus.tip.court"},
	{"route":Paths.EAST_COURT, "count":3, "activity":"Fountain", "tip":"campus.tip.fountain"},
	{"route":Paths.FRONT, "count":4, "activity":"Main gate", "tip":"campus.tip.gate"},
	{"route":Paths.DINING, "count":4, "activity":"Dining lodge", "tip":"campus.tip.dining"},
	{"route":Paths.LIBRARY, "count":3, "activity":"Study", "tip":"campus.tip.library"},
	{"route":Paths.STRAIGHT, "count":5, "activity":"Sprint", "tip":"campus.tip.straight"},
	{"route":Paths.PITCH, "count":3, "activity":"Football", "tip":"campus.tip.pitch"},
	{"route":Paths.POOL, "count":2, "activity":"Swimming", "tip":"campus.tip.pool"},
	{"route":Paths.HALL, "count":1, "activity":"Swimming", "tip":"campus.tip.hall"},
	{"route":Paths.GYM, "count":2, "activity":"Gym", "tip":"campus.tip.gym"},
	{"route":Paths.SHELTER, "count":2, "activity":"Cycling", "tip":"campus.tip.shelter"},
	{"route":Paths.DORMS, "count":3, "activity":"Dorms", "tip":"campus.tip.dorms"},
]


static func route(group: Dictionary, index: int) -> Array:
	if group.route != Paths.STRAIGHT:
		return group.route
	# The turf between the timed lane (z = -243) and the rail (z = -237.5)
	# has room for five separate runs. Leave the career paths unchanged.
	var lane := Paths.STRAIGHT.duplicate()
	for i in lane.size():
		lane[i].z += .90 * index
	return lane


static func identity(slug: String) -> String:
	# Alternate outfits are still the same person.
	return slug.trim_suffix("-halloween").trim_suffix("-mummy")


static func classmates(roster: PackedStringArray, current: String) -> PackedStringArray:
	var seen := {}
	seen[identity(current)] = true
	var result := PackedStringArray()
	for slug in roster:
		var key := identity(slug)
		if not seen.has(key):
			seen[key] = true
			result.append(slug)
	return result


static func profile(slug: String, slot: int) -> Walker.Profile:
	var title := Roster.display_name(slug) if slug else I18n.t("campus.student", [slot])
	return Walker.Profile.new(slug, title)


static func greeting(minutes: float, tip: String) -> String:
	if minutes < 5 * 60 or minutes >= 21 * 60:
		return I18n.t("campus.greeting.late")
	if minutes < 12 * 60:
		return I18n.t("campus.greeting.morning", [tip])
	if minutes < 17 * 60:
		return I18n.t("campus.greeting.day", [tip])
	return I18n.t("campus.greeting.evening", [tip])
