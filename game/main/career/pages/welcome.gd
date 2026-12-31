extends Control

const Studio := preload("res://game/main/ui/portraits/portrait_studio.gd")
const Emblem := preload("res://game/main/ui/shared/academy_emblem.gd")
const Portrait := preload("res://game/main/ui/portraits/portrait.gd")


func setup(slug: String, portraits: Studio) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge := Emblem.new()
	add_child(badge)
	badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if slug.is_empty():
		badge.anchor_left = .08
		badge.anchor_right = .92
		return
	badge.anchor_top = .05
	badge.anchor_bottom = .7
	badge.anchor_right = .58
	var portrait := Portrait.add(self, portraits, slug, Portrait.Framing.CUTOUT)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	portrait.anchor_left = .44
	portrait.offset_bottom = 18
