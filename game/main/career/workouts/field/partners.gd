## Invited runners use their own profiles at the venue. The trainee and camera stay with Player.
extends Node3D

const Exercise := preload("res://game/main/career/workouts/exercises/exercise.gd")
const Profile := preload("res://game/main/apis/catalog/models/StartingProfile.gd")
const Pacer := preload("res://game/main/career/workouts/field/sprint_partner.gd")
const Athlete := preload("res://game/main/racing/runners/athlete.gd")
const Pool := preload("res://game/main/activities/swimming/pool.gd")
const SwimPose := preload("res://game/main/activities/swimming/swim_pose.gd")
const Cycle := preload("res://game/main/activities/cycling/cycle.gd")
const Rider := preload("res://game/main/activities/cycling/rider_pose.gd")
const Kick := preload("res://game/main/activities/football/kick_pose.gd")
const Football := preload("res://game/main/activities/football/football.gd")
const Reading := preload("res://game/main/activities/furniture/books/reading.gd")
const Practice := preload("res://game/main/activities/practice.gd")

# CampusLife tests membership here to hide each invited runner's campus copy.
var ids: Dictionary[int, Profile] = {}
var actors: Array[Athlete] = []
var pacers: Array[Pacer] = []
var bikes: Array[Cycle] = []
var books: Array[Reading] = []
var balls: Array[Football] = []
var _activity: Exercise
var _kick := Kick.new()
var _time := 0.0
var _travel: Array[float] = []
var _effort: Array[float] = []
var _leg: Array[int] = []


func prepare(exercise: Exercise, group: Dictionary[int, Profile]) -> void:
	_activity = exercise
	ids = group
	ids.make_read_only()


func _arrive() -> void:
	for id in ids:
		var actor := Athlete.new()
		add_child(actor)
		actor.build(id, ids[id], true)
		actors.append(actor)
		_leg.append(_activity.index)
		_travel.append(0.0)
		_effort.append(0.0)
	match _activity.kind:
		"Study": _library()
		"Cycling": _cycles()
		"Football": _passes()
		"Sprint":
			for i in actors.size():
				var start := _activity.point(_activity.target.start)
				actors[i].position = Vector3(start.x,.056,Practice.START.z + [-2.9,3.05,-4.1][i])
				actors[i].rotation.y = PI*.5
				pacers.append(Pacer.new(actors[i], i))


func _library() -> void:
	# Use table copies on the opposite side of the aisle. The exam shelves stay free.
	var seats := []
	var room: Dictionary = _activity.layout.library
	var centre := Vector3(room.aisleX,.1,(room.shelves[0].z+room.shelves[-1].z)*.5)
	for spot in _activity.player.activity.furniture_index.spots:
		if spot.kind == "read" and spot.floor < .5 and not spot.get("shelf",false) and spot.book.available() \
				and spot.approach.distance_to(centre) < 9 and absf(spot.approach.x - room.aisleX) > .85:
			seats.append(spot)
	seats.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		return a.approach.distance_squared_to(centre) < b.approach.distance_squared_to(centre))
	for spot: Dictionary in seats:
		if books.size() == actors.size():
			break
		if actors.slice(0,books.size()).any(func(a: Athlete) -> bool:
				return a.position.distance_to(spot.approach) < 1.05):
			continue
		var actor := actors[books.size()]
		actor.position = spot.approach + spot.forward * .20
		actor.position.y = spot.floor
		actor.rotation.y = atan2(spot.forward.x,spot.forward.z)
		var reader := Reading.new()
		reader.bind(actor)
		reader.begin(spot.book)
		books.append(reader)
	for i in range(books.size(),actors.size()):
		actors[i].position = _activity.entrance + Vector3(-.05,-.03,-.1-i)


func _cycles() -> void:
	# Build visual bikes from the same wheel, crank and frame groups. These do not take
	# a rideable spot out of the player's pool or alter any parked collision shapes.
	for original in _activity.player.activity.equipment_index.bikes:
		if original.stationary or bikes.size() >= actors.size():
			continue
		var i := bikes.size()
		var actor := actors[i]
		var bike := Cycle.new()
		bike.source = MeshInstance3D.new()
		bike.source.mesh = original.source.mesh
		bike.add_child(bike.source)
		bike.layout = original.layout
		actor.add_child(bike)
		bike.take()
		bike.scale = Vector3.ONE * actor.gait.pose.size
		bikes.append(bike)
		var start := _activity.point(_activity.target.start)
		var direction := start.direction_to(_activity.point(_activity.target.finish))
		actor.position = start + direction*(i+1)*1.8
		actor.rotation.y = atan2(direction.x,direction.z)


func _passes() -> void:
	for i in actors.size():
		var actor := actors[i]
		actor.position = _activity.entrance + Vector3(-4.8,-.021,6.8+i*2.35)
		actor.rotation.y = -PI*.5
		var ball := Football.new()
		ball.skin = MeshInstance3D.new()
		var original: Football = _activity.player.activity.equipment_index.balls[0]
		ball.skin.mesh = original.skin.mesh
		ball.skin.scale = original.skin.scale
		ball.add_child(ball.skin)
		add_child(ball)
		ball.freeze = true
		balls.append(ball)


func encourage() -> void:
	for actor in actors:
		if actor.gait:
			actor.gait.reaction.start(true, actor.gait.speed)


func step(delta: float) -> void:
	if ids.is_empty():
		return
	if actors.is_empty():
		if _activity.player.global_position.distance_to(_activity.entrance) > 50:
			return
		_arrive()
	_time += delta
	for i in actors.size():
		var actor := actors[i]
		match _activity.kind:
			"Sprint":
				pacers[i].step(delta, _activity.active, _activity.index == _activity.targets.size(),
						_activity.target.start.x, _activity.player.global_position, _activity.player.velocity.x)
			"Swimming": _swim(actor,i,delta)
			"Cycling": _ride(actor,i,delta)
			"Study":
				if i < books.size() and books[i].move(minf(1.0,_time*.70),_time,actor.gait.pose.size):
					actor.gait.update(delta,0.0,books[i].study,1.0)
				else:
					actor.animate(delta,0.0)
			"Football": _pass(actor,balls[i],i,delta)


func _swim(actor: Athlete, i: int, delta: float) -> void:
	var start := _activity.point(_activity.target.start)
	if not _activity.active and actor.position == Vector3.ZERO:
		actor.position.z = start.z
	var speed := 0.0
	if _activity.active:
		var goal := _activity.player.global_position.z
		var step_z := clampf(goal-actor.position.z,-2.75*delta,2.75*delta)
		if absf(step_z) > .001:
			actor.rotation.y = rotate_toward(actor.rotation.y,PI if step_z < 0 else 0.0,delta*4.6)
		# Let the shoulders come around before pushing off in the new direction.
		step_z *= maxf(0.0, cos(actor.rotation.y) * signf(step_z))
		actor.position.z += step_z
		_travel[i] += absf(step_z)
		speed = absf(step_z) / delta
	actor.position.x = [145.25,140.25,147.75][i]
	actor.position.y = Pool.WATER - 1.23*actor.gait.pose.size
	_effort[i] = move_toward(_effort[i], minf(speed / 1.8, 1.0), 1.8 * delta)
	var clock := _time + .57 * i
	var phase := SwimPose.phase_at(clock, _travel[i])
	actor.gait.update(delta, 0.0, SwimPose.stroke.bind(phase, clock, smoothstep(0, 1, _effort[i])), 1.0)


func _ride(actor: Athlete, i: int, delta: float) -> void:
	if i >= bikes.size():
		return
	var speed := 0.0
	var yaw := actor.rotation.y
	if _activity.active and _leg[i] < _activity.targets.size():
		var goal := _activity.point(_activity.targets[_leg[i]].finish)
		var direction := actor.position.direction_to(goal)
		actor.rotation.y = rotate_toward(actor.rotation.y,atan2(direction.x,direction.z),delta*3.45)
		speed = 6.3+i*.32
		var step_m := speed * delta
		actor.position += actor.basis.z * step_m
		_travel[i] += step_m / actor.gait.pose.size
		if actor.position.distance_to(goal) < 1.65:
			_leg[i] += 1
	var phase := _travel[i] * TAU / 5.2
	bikes[i].ride(_travel[i],phase,1.0)
	var rate := angle_difference(yaw, actor.rotation.y) / maxf(delta, .001)
	actor.rotation.z = Rider.corner(actor.rotation.z, speed, rate, delta)
	_effort[i] = lerpf(_effort[i], speed / 8.0, 1.0 - exp(-7.0 * delta))
	var ride := Rider.ride.bind(phase, 1.0, _effort[i], .65 * _effort[i], actor.rotation.z)
	actor.gait.update(delta, 0.0, ride, 1.0)


func _pass(actor: Athlete, ball: Football, i: int, delta: float) -> void:
	var at := fposmod(_time+i*.60,3.6)
	if at < Kick.CONTACT:
		ball.freeze = true
		ball.global_position = actor.to_global(Kick.ball_position(actor.gait.pose))
	elif ball.freeze:
		ball.freeze = false
		ball.kick(Vector3(-1,.20,0),8.0)
	actor.gait.update(delta, 0.0, _kick.sample.bind(minf(at, Kick.DURATION)), Kick.blend(at))


func release() -> void:
	for book in books:
		book.restore()
	hide()
