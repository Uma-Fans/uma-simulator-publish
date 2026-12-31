## Career-specific labels, ratings and page identities.
extends "res://game/main/ui/shared/widgets.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")
const StatValues := preload("res://game/main/apis/catalog/models/Stats.gd")
const Aptitudes := preload("res://game/main/apis/catalog/models/Aptitudes.gd")
const Course := preload("res://game/main/apis/catalog/models/CourseSummary.gd")
const Profile := preload("res://game/main/apis/catalog/models/StartingProfile.gd")
const SkillIcon := preload("res://game/main/ui/skills/skill_icon.gd")
const Stats := preload("res://game/main/career/components/ratings.gd")

enum Page { SIGN_IN, SAVES, NEW, TODAY, TRAINING, SKILLS, RIVALS, RACES, HISTORY, RESULT, SWITCH }
const STATS := Stats.KEYS


static func skill_tag(parent: Node, id: int) -> void:
	var accent := SkillIcon.accent(id)
	tag(parent, SkillIcon.category(id), accent.darkened(.13), accent.lerp(WHITE, .89))


static func stats(parent: Node, values: StatValues, growth: StatValues = null) -> void:
	var strip := Stats.new()
	strip.values = values
	strip.growth = growth
	strip.custom_minimum_size.y = 74 if not growth else 88
	parent.add_child(strip)


static func grades(parent: Node, aptitudes: Aptitudes) -> void:
	var grid := Stats.new()
	grid.aptitudes = aptitudes
	grid.custom_minimum_size.y = 114
	parent.add_child(grid)


static func gains(values: StatValues) -> String:
	var labels: PackedStringArray
	for key: String in STATS:
		if int(values[key]) > 0:
			labels.append("+%d %s" % [values[key], I18n.term("stat", key)])
	return "   ".join(labels)


static func race_name(course: Course) -> String:
	return "%s    %d m   ·   %s   ·   %s" % [I18n.venue(course.venue), course.length,
			I18n.term("surface", course.surface), I18n.term("direction", course.direction)]


static func profile_name(p: Profile) -> String:
	var variant := profile_variant_label(p.slug)
	return I18n.character(p.slug) + ("  /  " + variant if not variant.is_empty() else "")


static func profile_variant_label(slug: String) -> String:
	if slug.ends_with("-halloween"):
		return I18n.t("career.halloween")
	if slug.ends_with("-mummy"):
		return I18n.t("career.mummy")
	return ""
