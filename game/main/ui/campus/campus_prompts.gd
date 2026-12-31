## The nearest classmate owns F. An object can still use E in the same frame.
extends "res://game/main/ui/shared/overlay.gd"

const I18n := preload("res://game/main/i18n/i18n.gd")
const Player := preload("res://game/main/player/player.gd")
const ACTION_ART := {
	"door": "use", "rest": "chair", "sit": "chair", "wall": "climb", "ladder": "climb",
	"read": "Study", "eat": "heart", "bike": "Cycling", "kick": "Football",
	"swim": "Swimming", "track": "Sprint",
}

var player: Player
var nearby := ""
var classmate: Node3D
var greeting := ""
var _marker_drawn := false
var _leader_node: Node3D
var _leader_slot := -1
var _leader_sign := 1.0


func contact(walker: Node3D, display_name: String) -> void:
	classmate = walker
	nearby = display_name
	greeting = ""
	queue_redraw()


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var showing := not player.activity.target.is_empty()
	if showing or _marker_drawn or not nearby.is_empty():
		queue_redraw()
	_marker_drawn = showing


func _draw() -> void:
	var target := player.activity.target
	var object := not target.is_empty()
	var y := size.y * .59
	var right := size.x - 226
	var stack := 50 if object and nearby and not greeting else 0
	var camera := get_viewport().get_camera_3d()
	if is_instance_valid(classmate) and camera and not camera.is_position_behind(classmate.global_position):
		var head := camera.unproject_position(classmate.global_position + Vector3.UP * 1.52)
		if head.x > right - 360 and head.x < right + 48:
			# Put the whole stack above the ears when there is room. If the
			# camera is pitched down, use the open space below the face.
			if head.y - 110 - stack >= 122:
				y = minf(y, head.y - 110)
			else:
				y = maxf(y, head.y + 110 + stack)
	if not nearby.is_empty():
		if greeting:
			_bubble()
		else:
			var label := I18n.t("campus.profile" if player.career_locked else "campus.greet", [nearby])
			_prompt(right, y - stack, label, "F", Icons.mark("chat"), true)
	if object:
		_marker(target)
		var art: String = ACTION_ART.get(target.kind, "use")
		var icon: Texture2D = Icons.SPORTS[art] if Icons.SPORTS.has(art) else Icons.mark(art)
		_prompt(right, y, player.activity.prompt(), "F / E" if nearby.is_empty() else "E", icon, false)
	else:
		_leader_node = null


func _prompt(right: float, y: float, label: String, key: String, icon: Texture2D, pink: bool) -> void:
	var key_width := _span(key, 15, true) + 18
	var width := minf(_span(label, 17, true) + key_width + 72, right - size.x * .48)
	var x := right - width
	_capsule(x, y - 21, width, 42)
	var ink := BERRY if pink else GREEN
	Style.ribbon(self, Rect2(x + 6, y - 16, key_width, 32), Color("ff89b7") if pink else Style.GRASS,
			Style.PINK if pink else Style.TURF)
	Style.outlined(self, Vector2(x + 6, y + 5), key, 15, ink, WHITE, key_width, 3)
	_icon(icon, x + key_width + 12, y - 14, 28)
	_text(x + key_width + 47, y + 6, label, 17, INK, true, width - key_width - 58)


# Keep the leader on one shoulder while the same object wobbles around
# the camera centre. A new bench slot should choose its natural side.
func _leader_side(target: Dictionary, dx: float) -> float:
	var slot: int = target.get("slot", -1)
	if _leader_node != target.node or _leader_slot != slot or absf(dx) >= 14.0:
		_leader_node = target.node
		_leader_slot = slot
		_leader_sign = -1.0 if dx < 0 else 1.0
	return _leader_sign


func _marker(target: Dictionary) -> void:
	var camera := get_viewport().get_camera_3d()
	var point: Vector3 = target.get("marker", target.point)
	if not camera or camera.is_position_behind(point):
		return
	var at := camera.unproject_position(point)
	if not Rect2(16, 96, size.x - 32, size.y - 192).has_point(at):
		return
	var face := camera.unproject_position(player.global_position + Vector3.UP * player.gait.pose.size * 1.48)
	if at.distance_to(face) < 46:
		return
	if is_instance_valid(classmate):
		var head := classmate.global_position + Vector3.UP * 1.52
		if not camera.is_position_behind(head) and at.distance_to(camera.unproject_position(head)) < 50:
			return
	# A bench or book directly behind the player can project onto their body.
	var side := _leader_side(target, at.x - face.x)
	if absf(at.x - face.x) < 56:
		var tip := Vector2(face.x + side * 71, at.y - 12)
		var start := Vector2(face.x + side * maxf(33, absf(at.x - face.x)), at.y)
		draw_line(start, tip, WHITE, 4, true)
		draw_line(start, tip, Style.PINK, 2, true)
		at = tip
	draw_circle(at, 7, WHITE, true, -1, true)
	draw_circle(at, 4.8, Style.PINK, true, -1, true)


func _bubble() -> void:
	var width := minf(480, _span(greeting, 16) + 38)
	width = maxf(width, _span(nearby, 17, true) + 46)
	var x := (size.x - width) * .5
	var y := size.y - 214
	# Let the text server wrap on native line breaks, including unspaced CJK.
	var font := Style.font(750)
	var text_width := width - 34
	var lines := font.get_multiline_string_size(greeting, HORIZONTAL_ALIGNMENT_LEFT, text_width, 16)
	_capsule(x, y, width, 49 + lines.y)
	_icon(Icons.mark("chat"), x + 15, y + 6, 25)
	_text(x + 47, y + 26, nearby, 17, BERRY, true)
	draw_multiline_string(font, Vector2(x + 18, y + 53).round(), greeting, HORIZONTAL_ALIGNMENT_LEFT,
			text_width, 16, -1, INK)
