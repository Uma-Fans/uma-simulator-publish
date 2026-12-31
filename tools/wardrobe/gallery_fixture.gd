## Small offline catalog and revision. No server, authentication or save files.
extends RefCounted

const Season := preload("res://game/main/career/state/season.gd")
const PROFILE := 102801
const STATS := {"speed": 100, "stamina": 100, "power": 100, "guts": 100, "wit": 100}
const GRADES := {"turf": "A", "dirt": "C", "sprint": "A", "mile": "B", "medium": "B", "long": "C",
		"frontRunner": "B", "paceChaser": "A", "lateSurger": "C", "endCloser": "D"}


static func catalog() -> Season.CatalogIndex:
	var profile := {"characterId": 1028, "profileId": PROFILE, "slug": "hishi-akebono",
			"name": "Hishi Akebono", "stats": STATS, "growth": STATS, "aptitudes": GRADES,
			"offers": [], "uniqueVersions": [], "authored": true}
	var rival := profile.duplicate()
	rival.merge({"characterId": 1001, "profileId": 100101, "slug": "special-week", "name": "Special Week"}, true)
	var course := {"courseId": 1, "venue": "Academy", "length": 1200, "surface": "Turf",
			"direction": "Right", "distance": "Sprint", "pathVersion": "local-1"}
	return Season.CatalogIndex.new(Season.Profiles.Response.new({"version": "local", "profiles": [profile, rival],
			"courses": [course], "activities": [], "skillNames": {}}))


static func snapshot(index: Season.CatalogIndex) -> Season.Snapshot:
	var runners := []
	for profile in index.info.profiles:
		var id := runners.size() + 1
		var record := {"runnerId": id, "profileId": profile.profileId, "characterId": profile.characterId,
				"stats": STATS, "aptitudes": GRADES, "energy": 90, "points": 0, "goals": []}
		var plan: Variant = {"runnerId": id, "action": "Rest", "activity": null, "reason": "Resting"} if id != 1 else null
		runners.append({"record": record, "skills": {"learned": [], "hints": {}}, "friendship": 0, "plan": plan})
	var goal := {"turn": 4, "courseId": 1, "top": 3, "stage": "Debut"}
	return Season.Snapshot.new(Season.View.new({"careerId": "wardrobe-test", "trainee": 1, "turn": 2,
			"revision": 7, "retries": 3, "status": "Exploring", "goals": [goal], "runners": runners,
			"offers": [], "training": [], "catalogVersion": index.info.version, "rulesVersion": 1}), index)
