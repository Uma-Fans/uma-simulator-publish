## Borrow one of the outdoor balls, retaining its real mesh, rigid body and kick interaction.
## Each shot starts at boot contact. The ball must actually cross the west goal line.
extends "res://game/main/career/workouts/exercises/exercise.gd"

const Football := preload("res://game/main/activities/football/football.gd")
var ball: Football
var _home: Transform3D
var _asleep: bool
var _sight: MeshInstance3D
var _line: MeshInstance3D
var _just_hit := false
var _ready := false


func setup() -> void:
	entrance = Venue.world(layout.football.entrance)
	entrance_yaw = PI*.5
	_reserve()


func _reserve() -> void:
	var nearest := INF
	for candidate in player.activity.equipment_index.balls:
		if not candidate.skin.is_visible_in_tree() or candidate.freeze or candidate.linear_velocity.length() > .1:
			continue
		if player.activity.mode == Mode.KICK and player.activity.kicking.ball == candidate:
			continue
		var distance := candidate.global_position.distance_to(Venue.world(layout.football.ball))
		if candidate.global_position.y < .26 and distance < nearest:
			ball = candidate
			nearest = distance
	if ball:
		_home = ball.global_transform
		_asleep = ball.sleeping
		ball.struck.connect(_contact)
		player.activity.kicking.practice_ball = ball
		_place()


func _move_ball(pose: Transform3D, sleeping: bool) -> void:
	ball.freeze = true
	ball.global_transform = pose
	ball.linear_velocity = Vector3.ZERO
	ball.angular_velocity = Vector3.ZERO
	ball.reset_physics_interpolation()
	ball.freeze = false
	ball.sleeping = sleeping


func _place() -> void:
	active = false
	_ready = true
	_move_ball(Transform3D(_home.basis,point(target.start,layout.football.spots[index].y)),true)
	markers.clear()
	var goal := point(target.finish,1.21)
	markers.ring(point(target.start,.058),.57,Markers.MINT,.044)
	var circle := markers.ring(goal,float(target.radius),Markers.GOLD,.105)
	circle.rotation.z = PI*.5
	for side: float in [-1.0,1.0]:
		markers.bar(goal+Vector3(.04,.0,side*float(target.radius)),Vector3(.05,2.34,.05),Markers.GOLD)
	_sight = markers.pin(goal,Markers.MINT,.15)
	_line = markers.bar(Vector3.ZERO,Vector3(.046,.024,1),Markers.MINT)
	_aim()


func stop() -> void:
	if not is_instance_valid(ball):
		return
	if player.activity.mode == Mode.KICK and player.activity.kicking.ball == ball:
		player.activity.reset()
	player.activity.kicking.practice_ball = null
	player.activity.kicking.practice_aim = Vector3.ZERO
	ball.struck.disconnect(_contact)
	_move_ball(_home,_asleep)
	ball = null
	active = false


func _contact() -> void:
	if not _ready or active or player.activity.mode != Mode.KICK or player.activity.kicking.ball != ball:
		return
	active = true
	_just_hit = true
	_ready = false
	_sight.hide()
	_line.hide()
	trace.begin(ball.global_position)


func _aim() -> void:
	var origin := point(target.start,.075)
	var direction := Vector3.FORWARD.rotated(Vector3.UP,player.orbit.rotation.y)
	var reach := -1.0
	if direction.x < -.05:
		reach = (float(target.finish.x)-origin.x) / direction.x
	var near := player.global_position.distance_to(origin) < 2.2
	_line.visible = near
	_sight.visible = near and reach > .0 and reach < 16.0
	player.activity.kicking.practice_aim = direction
	var length := minf(4.2,reach) if reach > .0 else 1.65
	_line.position = origin + direction * length * .5
	_line.rotation.y = player.orbit.rotation.y
	_line.scale.z = length
	if _sight.visible:
		_sight.position = origin + direction * reach + Vector3(.11,.62,0)


func tick(delta: float) -> void:
	if not ball:
		_reserve()
		if not ball:
			destination = entrance
			detail = ""
			metric = ""
			headline = I18n.t("career.workouts.waiting")
			instruction = campus_hint(I18n.t("career.workouts.west"))
			return
	var at := ball.global_position
	detail = I18n.t("career.workouts.shot", [index+1])
	metric = ""
	if not active:
		if horizontal(at,point(target.start)) > layout.football.startTolerance:
			_place()
		destination = at
		_aim()
		headline = I18n.t("career.workouts.find")
		instruction = campus_hint(I18n.t("career.workouts.move"))
		if player.activity.target.get("node") == ball:
			headline = I18n.t("career.workouts.aim")
			instruction = I18n.t("career.workouts.shoot")
		elif player.activity.mode == Mode.KICK:
			headline = I18n.t("career.workouts.striking")
			instruction = I18n.t("career.workouts.follow_through")
		elif player.global_position.distance_to(at) < 2.2:
			headline = I18n.t("career.workouts.closer")
			instruction = I18n.t("career.workouts.line_up")
		return
	destination = point(target.finish,1.2)
	headline = I18n.t("career.workouts.prompt." + target.prompt)
	instruction = I18n.t("career.workouts.watch")
	metric = "%.1f m/s" % ball.linear_velocity.length()
	if _just_hit:
		_just_hit = false
		return
	trace.track(delta,at)
	if at.x > float(target.finish.x) and trace.seconds < 1.90:
		return
	var west: Dictionary = layout.football
	var goal: bool = at.x <= float(target.finish.x) and absf(at.z-west.goal.z) <= west.halfWidth and at.y <= west.height
	var hit := goal and absf(at.z - float(target.finish.z)) <= float(target.radius)
	cue("career.workouts.hit" if hit else "career.workouts.scored" if goal else "career.pages.wide")
	active = false
	record(trace.finish(at), "", goal)
	if index < targets.size():
		_place()
