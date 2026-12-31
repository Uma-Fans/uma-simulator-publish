## Drive a real CharacterBody with keyboard and mouse events, including equipment approach.
@abstract
extends "res://tools/walk/walk_driver.gd"

const Workout := preload("res://game/main/career/workouts/workout.gd")
const Route := preload("res://game/main/career/workouts/exercises/route.gd")
const Finishing := preload("res://game/main/career/workouts/exercises/finishing.gd")
const Library := preload("res://game/main/career/workouts/exercises/library.gd")
const Exercise := preload("res://game/main/career/workouts/exercises/exercise.gd")
const Practice := preload("res://game/main/activities/practice.gd")


func _look(dir: Vector3) -> void:
	if dir.slide(Vector3.UP).length_squared() < .0001:
		return
	if not player.orbit.looking:
		player.orbit.capture(true)
	var yaw := atan2(-dir.x,-dir.z)
	var drag := InputEventMouseMotion.new()
	drag.screen_relative.x = wrapf(player.orbit.rotation.y-yaw,-PI,PI) / player.orbit.settings.radians_per_pixel()
	drag.relative = drag.screen_relative
	Input.parse_input_event(drag)
	Input.flush_buffered_events()


func _step_to(goal: Vector3, radius := .12, run := false, limit := 510) -> bool:
	if run:
		_key(KEY_SHIFT,true)
	_key(KEY_W,true)
	for i in limit:
		var delta := (goal-player.global_position).slide(Vector3.UP)
		if delta.length() <= radius:
			break
		_look(delta)
		await physics_frame
	_key(KEY_W,false)
	if run:
		_key(KEY_SHIFT,false)
	await _ticks(3)
	var arrived := (goal-player.global_position).slide(Vector3.UP).length() <= radius+.12
	if not arrived:
		printerr("Blocked at ",player.position," en route to ",goal," ",player.activity.hint())
	return arrived


func _follow_guide(e: Exercise) -> float:
	_key(KEY_W,true)
	_key(KEY_SHIFT,true)
	var stuck := 0
	var travelled := 0.0
	var opened := 0
	for i in 6000:
		if not e.guiding:
			break
		var before: Vector3 = player.position
		_look(e.destination-before)
		var door: Dictionary = player.activity.target
		if door.get("kind") == "door" and not door.node.want_open:
			_tap(KEY_E)
			opened += 1
		await physics_frame
		var move := before.distance_to(player.position)
		travelled += move
		stuck = stuck+1 if move < .012 else 0
		if stuck > 90:
			printerr("Blocked ",e.kind," at ",player.position," to ",e.destination)
			break
	_key(KEY_W,false)
	_key(KEY_SHIFT,false)
	print(e.kind," approach  ",snappedf(travelled,.1)," m, ",opened," doors, end ",player.position)
	return travelled


func _capture(label: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://backend/target/field-" + label + ".png")


func _sprint(e: Route, pause := Callable()) -> void:
	if e.index == 0:
		_check(await _step_to(Practice.START + Vector3.LEFT*.58,.12,true),"walk to start")
		await _ticks(4)
		_check(player.activity.target.get("kind") == "track","real gate detected")
		_tap(KEY_E)
		await _ticks(4)
		_check(player.practice.trial == Practice.Trial.READY,"E arms the existing timed straight")
	else:
		_check(await _step_to(e.destination,.12,true),"walk to the saved split")
		await _ticks(4)
		_check(e.use_mark(),"arm the saved section")
	_key(KEY_W,true)
	_accelerate(true)
	var jumped := -1
	var interrupted := false
	for i in 950:
		if e.index == 5:
			break
		if not interrupted and pause.is_valid() and e.index == 2 and player.position.x > -6:
			_key(KEY_W,false)
			_accelerate(false)
			interrupted = true
			e = await pause.call()
			_key(KEY_W,true)
			_accelerate(true)
		if e.active:
			_look(e.destination-player.position)
			if e.target.action == "Hurdle" and e.index != jumped and e.destination.x-player.position.x < 3.40:
				_tap(KEY_SPACE)
				jumped = e.index
		if i == 83:
			await _capture("Sprint")
		if i == 188:
			await _capture("Hurdle")
		await physics_frame
	_key(KEY_W,false)
	_accelerate(false)


func _swim(e: Route) -> void:
	_check(await _step_to(Vector3(144,1.73,-44),.1),"walk to pool edge")
	if player.activity.mode != player.Mode.SWIM:
		_tap(KEY_E)
	for tick in 145:
		await physics_frame
		if player.activity.pool.swimming():
			break
	_check(player.activity.pool.swimming(),"enter water")
	_key(KEY_W,true)
	var spend := false
	for i in 2040:
		if e.index == 5:
			break
		_look(e.destination-player.position)
		var boost := e.active and (e.index in [0,2,4])
		if boost != spend:
			_key(KEY_SHIFT,boost)
			spend = boost
		if i == 212:
			await _capture("Swimming")
		await physics_frame
	_key(KEY_SHIFT,false)
	_key(KEY_W,false)


func _ride(e: Route) -> void:
	_check(await _step_to(Vector3(49.009,.06,-38.89),.05),"walk to rack")
	_check(player.activity.target.get("kind") == "bike","road bike selectable")
	_tap(KEY_E)
	await _ticks(47)
	_check(player.activity.riding.mounted(),"physical bike mounted")
	_key(KEY_W,true)
	var running := false
	for i in 1870:
		if e.index == 5:
			break
		if running and not e.active:
			printerr("Left circuit ", e.index, " at ", player.position, " mode ",player.activity.mode," speed ", player.activity.riding.speed)
		running = e.active
		_look(e.destination-player.position)
		if i == 172:
			await _capture("Cycling")
		await physics_frame
	_key(KEY_W,false)


func _shoot(e: Finishing, miss := false) -> void:
	for i in range(e.index,5):
		var start := e.point(e.target.start)
		var direction := start.direction_to(e.point(e.target.finish))
		_check(await _step_to(start-direction*.76,.11,true),"get behind shot %d" % i)
		_look(Vector3.BACK if miss and i == 0 else direction)
		await _ticks(4)
		_check(player.activity.target.get("node") == e.ball,"actual ball in reach")
		if i == int(miss):
			await _capture("Football")
		_tap(KEY_E)
		# An oblique shot needs extra time to turn before boot contact.
		for tick in Engine.physics_ticks_per_second:
			if e.active or e.index != i:
				break
			await physics_frame
		_check(e.active and e.ball.linear_velocity.length() > 5.0, "contact sent shot %d into flight" % i)
		for j in 165:
			if e.index != i:
				break
			await physics_frame
		if e.index == i:
			printerr("Shot not recorded at ",player.position," ball ",e.ball.position)
			return


func _read(e: Library, choice: int, cancel_first := false) -> void:
	var spot: Dictionary = e.volumes[choice]
	var slot := e.index
	_check(not spot.is_empty(),"assigned volume present")
	if spot.is_empty():
		return
	var at: Vector3 = spot.approach
	at.x = -31.72
	_check(await _step_to(at,.12,true),"walk to shelf %d" % slot)
	_look(spot.forward)
	await _ticks(4)
	_check(player.activity.target.get("book") == spot.book,"select the indicated physical volume")
	if slot == 0:
		await _capture("Shelf")
	if cancel_first:
		_tap(KEY_E)
		await _ticks(28)
		_tap(KEY_E)
		await _ticks(40)
		_check(not e.active and e.index == slot and spot.book.available(),"cancel before opening earns nothing")
	_tap(KEY_E)
	await _ticks(142)
	_check(e.active and player.activity.furniture.reading.held != null and not spot.book.available(),
			"real volume held and its shelf slot empty")
	if slot == 0:
		await _capture("Study")
	_tap(KEY_E)
	for i in 160:
		if e.index > slot:
			break
		await physics_frame
	_check(e.index == slot+1 and spot.book.available(),"return selected volume and record once")
