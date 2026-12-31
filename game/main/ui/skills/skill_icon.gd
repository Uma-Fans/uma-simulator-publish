extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")
const Style := preload("res://game/main/ui/shared/style.gd")
const Symbols := preload("res://game/main/ui/skills/skill_symbols.gd")

enum Kind { SIGNATURE, SPEED, ACCELERATION, RECOVERY, CONDITION, TACTICS, DISRUPTION, OTHER }
const TITLES := ["signature", "speed", "acceleration", "recovery", "condition", "tactics", "disruption", "other"]
# Each palette holds the light, base and outline colours.
const COLOURS := [
	["fff997", "fa8fcc", "9442bb"], ["ffed70", "ffab17", "ba5904"],
	["ffcb61", "ff7828", "c44216"], ["71edff", "2696fc", "1054b9"],
	["baee48", "57c53c", "287c26"], ["caa9ff", "9263f9", "5229aa"],
	["ffad99", "f44862", "a4204b"], ["acc5db", "7592b9", "405b7c"],
]

# iconid selects an original effect silhouette. Rarity controls only the frame.
# Keep the category API stable for the skill sheet, including unique skills.
const FAMILIES := {
	0: [Kind.OTHER, "star", "skill.kind.other"],
	10011: [Kind.CONDITION, "speed", "skill.effect.speed"],
	10021: [Kind.CONDITION, "heart", "skill.effect.stamina"],
	10031: [Kind.CONDITION, "boot", "skill.effect.power"],
	10041: [Kind.CONDITION, "flame", "skill.effect.guts"],
	10051: [Kind.CONDITION, "gear", "skill.effect.wit"],
	10061: [Kind.CONDITION, "burst", "skill.effect.stats"],
	20011: [Kind.SPEED, "dash", "skill.effect.boost"],
	20013: [Kind.SPEED, "comet", "skill.effect.boost"],
	20021: [Kind.RECOVERY, "vitality", "skill.effect.heal"],
	20023: [Kind.RECOVERY, "wingheart", "skill.effect.heal"],
	20041: [Kind.ACCELERATION, "bolt", "skill.kind.acceleration"],
	20043: [Kind.ACCELERATION, "wing", "skill.kind.acceleration"],
	20051: [Kind.TACTICS, "lanes", "skill.effect.shift"],
	20061: [Kind.TACTICS, "clock", "skill.effect.start"],
	20091: [Kind.TACTICS, "eye", "skill.effect.vision"],
	30011: [Kind.DISRUPTION, "down", "skill.effect.slowdown"],
	30051: [Kind.DISRUPTION, "drop", "skill.effect.drain"],
	30071: [Kind.DISRUPTION, "blind", "skill.effect.blind"],
}

# In-use skills from design/mechanism/gametora/skills.json. Entries contain
# iconid, rarity, condition/identity badge, seconds per km and optional accent.
# The longest base time is an estimate when multiple groups share one ID.
const DESIGNS := {
	10071: [20013, 3, "target", 6.0, "bolt"],
	10081: [20013, 3, "speed", 5.0],
	10091: [20013, 3, "spade", 5.0],
	10111: [20013, 3, "target", 5.0, "eye"],
	10141: [20013, 3, "heart", 5.0],
	10181: [20013, 3, "crown", 5.0],
	10451: [20023, 3, "heart", 0.0],
	10621: [20023, 3, "flag", 5.0],
	10661: [20013, 3, "gear", 13.0],
	100011: [20013, 5, "star", 6.0],
	100021: [20013, 5, "wing", 5.0],
	100031: [20013, 5, "boot", 5.0],
	100041: [20043, 5, "gear", 4.0],
	100051: [20013, 5, "shine", 5.0],
	100061: [20013, 5, "heart", 5.0],
	100071: [20013, 4, "anchor", 6.0],
	100081: [20013, 4, "speed", 5.0],
	100091: [20013, 4, "spade", 5.0],
	100101: [20043, 5, "target", 5.0],
	100111: [20013, 4, "shield", 5.0],
	100121: [20013, 5, "people", 5.0],
	100131: [20013, 5, "crown", 5.0, "gem"],
	100141: [20013, 4, "wing", 5.0],
	100151: [20013, 5, "note", 5.0],
	100161: [20013, 5, "moon", 5.0, "bolt"],
	100171: [20013, 5, "crown", 5.0, "star"],
	100181: [20013, 4, "flame", 5.0],
	100191: [20013, 5, "burst", 5.0],
	100201: [20043, 5, "corner", 4.0],
	100211: [20013, 5, "bolt", 5.0],
	100281: [20013, 5, "dash", 5.0],
	100331: [20013, 5, "moon", 5.0, "star"],
	100451: [20023, 4, "heart", 0.0],
	100581: [20013, 5, "shield", 5.0],
	100621: [20023, 4, "flag", 5.0],
	100661: [20013, 4, "burst", 13.0],
	100671: [20013, 5, "gem", 5.0],
	100771: [20013, 5, "track", 5.0, "cup"],
	100971: [20013, 5, "flower", 5.0],
	101201: [20013, 5, "track", 4.0, "target"],
	101271: [20013, 5, "target", 5.0],
	110451: [20013, 5, "ribbon", 5.0],
	110581: [20013, 5, "moon", 5.0, "ribbon"],
	120241: [20023, 5, "target", 6.0],
	200012: [10011, 1, "corner", 0.0],
	200142: [10021, 1, "track", 0.0],
	200152: [10031, 1, "hill", 0.0],
	200172: [10011, 1, "flower", 0.0],
	200212: [10041, 1, "sun", 0.0],
	200282: [10031, 1, "people", 0.0],
	200332: [20011, 1, "corner", 2.4, "speed"],
	200342: [20041, 1, "corner", 3.0],
	200352: [20021, 1, "corner", 0.0],
	200362: [20011, 1, "track", 3.0, "speed"],
	200382: [20021, 1, "track", 0.0],
	200432: [20061, 1, "flag", 0.0],
	200452: [20051, 1, "shield", 3.0, "clock"],
	200472: [20021, 1, "heart", 0.0, "speed"],
	200482: [20021, 1, "people", 0.0],
	200492: [20041, 1, "lanes", 3.0],
	200502: [20051, 1, "wave", 3.0],
	200512: [20011, 1, "flag", 2.4, "speed"],
	200532: [20041, 1, "up", 1.2, "clock"],
	200542: [20011, 1, "speed", 3.0, "clock"],
	200552: [20041, 1, "up", 3.0, "flag"],
	200562: [20021, 1, "heart", 0.0, "plus"],
	200572: [20021, 1, "lanes", 0.0],
	200582: [20011, 1, "corner", 1.8, "arrow"],
	200592: [20011, 1, "lanes", 2.4],
	200602: [20041, 1, "wing", 1.8],
	200632: [20011, 1, "spade", 3.0],
	200702: [20041, 1, "wind", 3.0],
	200712: [20021, 1, "flower", 0.0],
	200722: [20011, 1, "note", 2.4],
	200732: [20011, 1, "shield", 3.0],
	200742: [20021, 1, "wind", 0.0],
	200771: [30051, 1, "spade", 0.0],
	200871: [30051, 1, "burst", 0.0],
	200881: [30011, 1, "clock", 3.0],
	200962: [20011, 1, "track", 3.0, "bolt"],
	201002: [20051, 1, "target", 4.0],
	201052: [20011, 1, "gear", 2.4],
	201062: [20041, 1, "speed", 3.0],
	201072: [20011, 1, "flame", 2.4, "up"],
	201102: [20011, 1, "track", 3.0, "arrow"],
	201112: [20011, 1, "corner", 3.0, "dash"],
	201122: [20091, 1, "wing", 3.0],
	201132: [20051, 1, "boot", 4.0],
	201152: [30011, 1, "tether", 3.0],
	201162: [30051, 1, "bubble", 0.0],
	201192: [20011, 1, "flag", 3.0],
	201212: [20011, 1, "speed", 3.0, "up"],
	201242: [20011, 1, "track", 3.0, "flag"],
	201262: [20051, 1, "shield", 3.0],
	201282: [20021, 1, "hill", 0.0],
	201312: [20011, 1, "track", 3.0, "boot"],
	201332: [20041, 1, "boot", 3.0],
	201352: [20021, 1, "drop", 0.0],
	201372: [30071, 1, "eye", 3.0],
	201382: [20011, 1, "track", 3.0, "wing"],
	201472: [20091, 1, "plus", 3.0],
	201492: [20021, 1, "wave", 0.0],
	201532: [10051, 1, "eye", 0.0],
	201591: [20011, 1, "people", 3.0],
	201611: [20011, 1, "wing", 3.0],
	201682: [20051, 1, "arrow", 3.0],
	201692: [20021, 1, "leaf", 0.0],
	201902: [20041, 1, "arrow", 1.8],
	202012: [20011, 1, "star", 2.4],
	202192: [20021, 1, "clock", 0.0],
	202392: [20011, 1, "flame", 2.7, "heart"],
	202482: [20041, 1, "flame", 1.2],
	202772: [20041, 1, "target", 1.2],
	202822: [20041, 1, "dash", 0.9],
	203061: [20011, 1, "bolt", 3.0, "two"],
	203071: [20011, 1, "bolt", 3.0, "three"],
	203202: [20011, 1, "eye", 4.0],
	203781: [10061, 1, "up", 0.0],
	203792: [20011, 1, "flame", 3.0, "corner"],
	203802: [20011, 1, "heart", 2.4],
}
const DEFAULT := [0, 1, "", 0.0]
static var _textures := {}


static func effect(id: int) -> Kind:
	return FAMILIES[DESIGNS.get(id, DEFAULT)[0]][0]


static func kind(id: int) -> Kind:
	return Kind.SIGNATURE if DESIGNS.get(id, DEFAULT)[1] > 1 else effect(id)


static func effect_label(id: int) -> String:
	var caption := I18n.t(FAMILIES[DESIGNS.get(id, DEFAULT)[0]][2])
	return I18n.t("skill.effect.unique", [caption]) if kind(id) == Kind.SIGNATURE else caption


static func seconds_per_km(id: int) -> float:
	return DESIGNS.get(id, DEFAULT)[3]


static func category(id: int) -> String:
	return I18n.t("skill.kind." + TITLES[kind(id)])


static func tint(id: int) -> Color:
	return Color(COLOURS[kind(id)][1])


static func accent(id: int) -> Color:
	return Color(COLOURS[kind(id)][2])


# The same colour key follows a skill from the offer sheet to the race banner.
static func stripe(canvas: CanvasItem, rect: Rect2, id: int) -> void:
	var colours: Array[Color] = [Color(COLOURS[kind(id)][0]), tint(id)]
	if kind(id) == Kind.SIGNATURE:
		colours = [Color("5edfff"), Color("a071fa"), Color("ff71ae"), Color("ffcd4e")]
	var radius := rect.size.x * .5
	var top := rect.position + Vector2.DOWN * radius
	var step := Vector2.DOWN * (rect.size.y - 2 * radius) / (colours.size() - 1)
	var across := Vector2.RIGHT * rect.size.x
	canvas.draw_circle(top + across * .5, radius, colours.front(), true, -1, true)
	for i in colours.size() - 1:
		var a := top + step * i
		canvas.draw_polygon(PackedVector2Array([a, a + across, a + across + step, a + step]),
				PackedColorArray([colours[i], colours[i], colours[i+1], colours[i+1]]))
	canvas.draw_circle(rect.end - Vector2.ONE * radius, radius, colours.back(), true, -1, true)


static func texture(id: int) -> Texture2D:
	var key := id if DESIGNS.has(id) else 0
	if not _textures.has(key):
		_textures[key] = _paint(DESIGNS.get(key, DEFAULT))
	return _textures[key]


static func _rim(rarity: int, family: Kind) -> String:
	match rarity:
		3:
			return '<stop stop-color="#fffcb1"/><stop offset=".5" stop-color="#ffbc25"/><stop offset="1" stop-color="#f5950c"/>'
		4:
			return '<stop stop-color="#8fcdff"/><stop offset=".44" stop-color="#fff"/><stop offset="1" stop-color="#b48bff"/>'
		5:
			return """<stop stop-color="#59f7da"/><stop offset=".3" stop-color="#8ab9ff"/>
				<stop offset=".59" stop-color="#ec7aff"/><stop offset=".78" stop-color="#ff809b"/>
				<stop offset="1" stop-color="#ffdf56"/>"""
	var edge := "dfddeb"
	if family == Kind.CONDITION:
		edge = "76e055"
	elif family == Kind.DISRUPTION:
		edge = "ff5366"
	return '<stop stop-color="#fff"/><stop offset="1" stop-color="#%s"/>' % edge


static func _paint(design: Array) -> Texture2D:
	var family: Array = FAMILIES[design[0]]
	var colours: Array = COLOURS[family[0]]
	var rim := _rim(design[1], family[0])
	var path: String = Symbols.PATHS[family[1]]
	var artwork := """<defs>
		<linearGradient id="rim" x1="0" y1="0" x2=".65" y2="1">%s</linearGradient>
		<linearGradient id="fill" x1="0" y1="0" x2=".35" y2="1">
		<stop stop-color="#%s"/><stop offset="1" stop-color="#%s"/></linearGradient></defs>
		<rect x="1" y="2" width="62" height="61" rx="14" fill="#%s"/>
		<rect x="2" y="2" width="60" height="58" rx="13" fill="url(#rim)"/>
		<rect x="6.5" y="6.5" width="51" height="49" rx="9" fill="url(#fill)" stroke="#%s" stroke-width="1.6"/>
		<path d="M7 24L20 7H29L7 35ZM9 42L37 7H49L14 53ZM29 55L57 21V28L37 55Z" fill="white" opacity=".22"/>
		<path d="M6 16Q7 6 17 6H29" fill="none" stroke="white" stroke-linecap="round" stroke-width="2"/>
		<g transform="translate(5 5) scale(.76)" fill-rule="evenodd">
		<path d="%s" fill="#%s" stroke="#%s" stroke-width="5" stroke-linejoin="round" transform="translate(0 1.8)"/>
		<path d="%s" fill="#fffef6" stroke="#fff" stroke-linejoin="round" stroke-width="1"/></g>""" % [
			rim, colours[0], colours[1], colours[2], colours[2], path, colours[2], colours[2], path]
	if design[2] != "":
		artwork += """<circle cx="49" cy="48" r="13.3" fill="#%s" stroke="white" stroke-width="2.5"/>
			<path transform="translate(37 36) scale(.375)" d="%s" fill-rule="evenodd" fill="#fff"
			stroke="#fff" stroke-linejoin="round" stroke-width="2"/>""" % [colours[2], Symbols.PATHS[design[2]]]
	if design.size() > 4:
		artwork += """<circle cx="11" cy="12" r="9" fill="#fff7c4" stroke="#%s" stroke-width="1.5"/>
			<path transform="translate(2 3) scale(.28)" d="%s" fill-rule="evenodd"
			fill="#%s"/>""" % [colours[2], Symbols.PATHS[design[4]], colours[2]]
	# The top gem also distinguishes frames at small sizes and in greyscale.
	match design[1]:
		3:
			artwork += '<path d="M51 2L59 10L51 18L43 10Z" fill="#ffe253" stroke="#fff" stroke-width="1.6"/>'
		4:
			artwork += '<path d="M51 0L54 7L61 10L54 13L51 20L48 13L41 10L48 7Z" fill="#b296ff" stroke="#fff" stroke-width="1.6"/>'
		5:
			artwork += '<path d="M51 1L54 7L61 8L56 13L57 20L51 17L45 20L46 13L41 8L48 7Z" fill="#fff57d" stroke="#fff" stroke-width="1.6"/>'
	return Style.vector(artwork)
