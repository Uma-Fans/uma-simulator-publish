extends AcceptDialog

const Style := preload("res://game/ui/meet-theme.gd")

const GROUPS := [
	{
		"title": "Movement & Exploration",
		"items": [
			["WASD", "Move or steer. Run automatically during a race."],
			["Mouse", "Look around"],
			["Alt / Shift", "Walk or run while exploring"],
			["Hold RMB", "Accelerate while running"],
			["C / Z", "Crouch or lie down"],
		],
	},
	{
		"title": "Jump & Traversal",
		"items": [
			["Space", "Jump. Press again in the air to double-jump."],
			["F", "Grab a wall, ledge, ladder or tree. Press again to let go."],
			["WASD / W and S", "Climb walls or move up and down trees and ladders"],
		],
	},
	{
		"title": "Campus & Meet",
		"items": [
			["G", "Open race entry at the start stripe or cancel solo practice"],
			["E / T", "Use a nearby door or advance the time of day"],
			["Tab / R", "Choose a character or return to the gate"],
			["Esc / Left mouse", "Leave a meet, release the mouse, or click to recapture"],
			["F2", "Return to the main menu from campus"],
		],
	},
]


func _ready() -> void:
	var dialog_theme := Style.make().duplicate() as Theme
	var shell := Style.box(Style.PANEL, Style.WHITE, 18, 16)
	shell.set_border_width_all(2)
	dialog_theme.set_stylebox("panel", "AcceptDialog", shell)
	theme = dialog_theme
	get_ok_button().theme_type_variation = &"PrimaryButton"

	var body := Style.column(12)
	body.custom_minimum_size.x = 640
	for group in GROUPS:
		var badge_row := Style.row(6)
		badge_row.add_child(Style.pill(group["title"], Style.TURF_SOFT, Style.GREEN_LIP, Style.ACCENT))
		body.add_child(badge_row)

		var list := Style.column(6)
		for binding in group["items"]:
			var item_shell := PanelContainer.new()
			item_shell.add_theme_stylebox_override("panel", Style.box(Style.WHITE, Style.EDGE, 8, 10))
			var line := Style.row(12)
			line.alignment = BoxContainer.ALIGNMENT_CENTER
			var cap := Style.keycap(binding[0])
			cap.custom_minimum_size.x = 132
			line.add_child(cap)
			var desc := Style.label(binding[1], 14, Style.TEXT)
			desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.add_child(desc)
			item_shell.add_child(line)
			list.add_child(item_shell)
		body.add_child(list)
	add_child(body)


func open() -> void:
	title = tr("Controls")
	get_ok_button().text = tr("Close")
	popup_centered()
