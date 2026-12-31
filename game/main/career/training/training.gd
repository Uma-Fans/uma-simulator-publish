extends RefCounted

const I18n := preload("res://game/main/i18n/i18n.gd")
const Activity := preload("res://game/main/apis/catalog/models/ActivityDefinition.gd")
const Preview := preload("res://game/main/apis/training/models/TrainingPreview.gd")
const Book := preload("res://game/main/career/book.gd")
const UI := preload("res://game/main/career/desk_ui.gd")
const Season := preload("res://game/main/career/state/season.gd")
const Portrait := preload("res://game/main/ui/portraits/portrait.gd")
const Status := preload("res://game/main/career/components/trainee_status.gd")
const Icons := preload("res://game/main/ui/shared/icons.gd")
const LOCATIONS := {
	"Sprint": "100 m start", "Swimming": "Swimming pool", "Cycling": "Cycle shelter",
	"Football": "Practice field", "Study": "Reading room",
}


static func show(book: Book, parent: Control, season: Season) -> void:
	var plan := book.training
	var activities := UI.row(parent, 10)
	var activity: Activity
	for a in season.catalog.info.activities:
		var selected: bool = a.kind == plan.workout
		if selected:
			activity = a
		var tone := UI.Tone.ACTIVE if selected else UI.Tone.LIGHT
		var item := UI.button(activities, I18n.term("activity", a.kind), plan.select.bind(a.kind), tone, true,
				Icons.SPORTS[a.kind], 38)
		item.custom_minimum_size.y = 55 if selected else 49
		item.size_flags_vertical = Control.SIZE_SHRINK_END
	var preview: Preview
	for info in season.snapshot.view.training:
		if info.activity == plan.workout:
			preview = info
	var columns := UI.row(parent, 16)
	UI.expand(columns, true)
	var summary := UI.card(columns, UI.WHITE, 17, true, 7)
	var stats := UI.heading(summary, Icons.SPORTS[plan.workout], I18n.landmark(LOCATIONS[plan.workout]), 21)
	UI.stretch(stats)
	UI.tag(stats, I18n.t("career.training.one_turn"))
	_risk(stats, int(preview.risk))
	UI.text(summary, I18n.t("career.training.tips." + plan.workout), 16, UI.GREY, false, true)
	Status.show(summary, season.snapshot.me.record)
	var gains := UI.card(summary, UI.CREAM, 10, false, 3)
	UI.text(gains, I18n.t("career.training.standard"), 16, UI.AMBER, true)
	Status.rewards(gains, preview.standard, int(preview.points), int(preview.energy))
	var bond := 0
	var friends := PackedStringArray()
	for id: int in plan.partners:
		bond += int(season.snapshot.runners[id].friendship)
		friends.append(I18n.character(season.snapshot.profile(id).slug))
	var label := I18n.t("career.training.solo") if friends.is_empty() else "   ·   ".join(friends)
	var group := UI.row(summary, 8)
	UI.tag(group, I18n.t("career.training.total_bond", [bond]), UI.Style.BERRY, Color("ffe2ee"))
	UI.text(group, label, 15, UI.GREEN, true, true)
	Status.current_stats(summary, season.snapshot.me.record, season.snapshot.profile(season.snapshot.view.trainee).growth)
	UI.text(summary, I18n.t("career.training.training_hint"),
			15, UI.GREY, false, true)
	UI.cta(summary, I18n.t("career.training.campus_train"), plan.begin_activity.bind(activity, "Manual"), UI.Tone.ACTION, Icons.mark("play"))
	var bottom := UI.row(summary)
	UI.button(bottom, I18n.t("career.training.auto"), plan.begin_activity.bind(activity, "Automatic"), UI.Tone.SOFT, true)
	UI.button(bottom, I18n.t("career.training.guide"), book.guide_to.bind(LOCATIONS[plan.workout]), UI.Tone.LIGHT, true, Icons.mark("flag"))
	var invites := UI.card(columns, UI.WHITE, 17, true, 9)
	var title := UI.heading(invites, Icons.RUNNERS, I18n.t("career.training.invite_partners"))
	UI.stretch(title)
	UI.tag(title, I18n.t("career.training.party", [plan.partners.size(), plan.MAX_PARTNERS]), Color("ae3b69"), Color("ffe8f0"))
	if not plan.reply.is_empty():
		UI.text(invites, plan.reply, 15, UI.GREEN, true, true)
	var pane := UI.scroll(invites)
	var ids := season.snapshot.runners.keys()
	ids.erase(season.snapshot.view.trainee)
	ids.sort_custom(func(a: int, b: int) -> bool:
		var left := int(a in plan.partners)*2 + int(season.snapshot.runners[a].plan.activity == plan.workout)
		var right := int(b in plan.partners)*2 + int(season.snapshot.runners[b].plan.activity == plan.workout)
		return left > right if right != left else a < b)
	for id: int in ids:
		var npc := season.snapshot.runners[id]
		var status: String = npc.plan.activity if npc.plan.activity != null else npc.plan.action
		var selected: bool = id in plan.partners
		var tile := UI.card(pane, UI.PALE if selected else UI.CREAM, 7)
		tile.alignment = BoxContainer.ALIGNMENT_CENTER
		var line := UI.row(tile, 12)
		var profile := season.snapshot.profile(id)
		Portrait.add(line, book.portraits, profile.slug, Portrait.Framing.AVATAR, 52)
		var who := UI.column(line, 0)
		UI.expand(who)
		who.alignment = BoxContainer.ALIGNMENT_CENTER
		UI.text(who, I18n.character(profile.slug), 17, UI.INK, true)
		var level := int(npc.friendship)
		var progress := UI.row(who, 9)
		var activity_label := I18n.term("action" if npc.plan.activity == null else "activity", status)
		UI.text(progress, I18n.t("career.training.activity_bond", [activity_label, level]),
				14, UI.Style.BERRY if level == 100 else UI.GREY)
		Status.Meter.add(progress, Status.Meter.Kind.FRIENDSHIP, level)
		var action := Callable() if not selected and plan.partners.size() >= plan.MAX_PARTNERS else plan.invite.bind(id, activity)
		var tone := UI.Tone.WARNING if selected else UI.Tone.ACTION if status == plan.workout else UI.Tone.LIGHT
		var caption := "career.training.join_partner" if status == plan.workout else "career.training.invite"
		var choice := UI.button(line, I18n.t("career.training.remove_partner" if selected else caption), action, tone)
		choice.custom_minimum_size.x = 109
		choice.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	UI.fit_rows(pane.get_parent(), pane, 66, 8)


static func _risk(parent: Control, risk: int) -> void:
	var strong := risk >= 30
	var hue := Color("dc3052") if strong else Color("ffac1c") if risk > 0 else UI.PALE
	var ink := UI.WHITE if strong else Color("753100") if risk > 0 else UI.GREEN
	var label := UI.tag(parent, I18n.t("career.training.risk", [risk]), ink, hue)
	label.add_theme_font_size_override("font_size", 16)
	label.get_parent().tooltip_text = I18n.t("career.training.risk_hint")
