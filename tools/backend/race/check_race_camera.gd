## Deterministic camera shots, no assets, network or backend fixtures required.
extends SceneTree

const Camera := preload("res://game/main/racing/race_camera.gd")
const RacePanel := preload("res://game/main/racing/race_panel.gd")
const COUNT := RacePanel.COUNT_SECONDS

var failures := 0
var screen := SubViewport.new()


class Rig extends Node3D:
	var eye := Camera.new()
	var hero := Camera.Athlete.new()
	var gate := Camera.Gate.new()
	var lane := 6.0
	var manual := true
	var axes: Basis
	var line: Camera.Line

	func build(is_manual: bool, lateral: float) -> void:
		manual = is_manual
		lane = lateral
		var points: Array[Dictionary] = []
		# A 125 m radius bend crossing the world yaw seam.
		for i in 201:
			var angle := .63 + i * .016
			points.append({"metres": 2 * i, "x": 125 * (cos(.63) - cos(angle)), "y": 0,
					"z": 125 * (sin(.63) - sin(angle)), "yaw": angle, "curvature": .008, "surface": "Turf"})
		line = Camera.Line.new(Camera.Line.PathData.new({"courseId": 1, "version": "test",
				"period": 0, "width": 12, "points": points}), "Left")
		add_child(eye)
		add_child(hero)
		add_child(gate)
		hero.motion.set_gate(1)
		gate.transform = line.sample(0, 6)
		axes = gate.basis
		hero.transform = line.sample(0, lane).rotated_local(Vector3.UP, PI)
		eye.setup(line, gate)
		frame(0, true)

	func frame(dt: float, snap := false, done := false) -> void:
		eye.follow(hero, Vector2(0, lane), axes, manual, dt, snap, done)

	func release() -> void:
		eye.release(Camera.track_yaw(axes))
		hero.motion.release(false)
		frame(0, true)


# Per-frame spatial displacement, optical-axis angle (degrees), lens change (degrees).
class Sweep:
	var peak := Vector3.ZERO
	var last: Transform3D
	var lens: float

	func _init(eye: Camera) -> void:
		last = eye.transform
		lens = eye.fov

	func sample(eye: Camera) -> Vector3:
		var step := Vector3(eye.position.distance_to(last.origin),
				rad_to_deg(eye.basis.z.angle_to(last.basis.z)), absf(eye.fov - lens))
		peak = peak.max(step)
		last = eye.transform
		lens = eye.fov
		return step


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _rig(manual := true, lane := 6.0) -> Rig:
	var rig := Rig.new()
	screen.add_child(rig)
	rig.build(manual, lane)
	return rig


func _grid(fps: int, manual: bool, lane: float) -> void:
	var rig := _rig(manual, lane)
	var eye := rig.eye
	var path := Sweep.new(eye)
	var join := Vector3.ZERO
	var height := INF
	var ready := false
	for number in [3, 2, 1]:
		eye.countdown(number, COUNT)
		rig.frame(0, true)
		join = join.max(path.sample(eye))
		if number == 1:
			ready = eye.phase == Camera.Phase.FOLLOW_READY and rig.gate.to_local(eye.position).z > 0
		for i in ceili(fps * COUNT):
			rig.frame(1.0 / fps)
			var step := path.sample(eye)
			if number == 1:
				join = join.max(step)
			var local := rig.gate.to_local(eye.position)
			if absf(local.z) < 1.16:
				height = minf(height, local.y)
	eye.phase = Camera.Phase.WAITING_FOR_GRID
	rig.frame(.1)
	join = join.max(path.sample(eye))
	rig.release()
	join = join.max(path.sample(eye))
	var drift := absf(eye.steering_angle(Camera.track_yaw(rig.axes)))
	var optical := absf(angle_difference(Camera.track_yaw(eye.basis), Camera.track_yaw(rig.axes)))
	if fps == 60 and lane == 6 and screen.size.x == 1280:
		print("Grid manual=%s peak %s, join %s, gantry %.3f m, yaw %.6f rad" % [
				manual, path.peak, join, height, drift])
	_check(ready and drift == 0 and optical < .000001 and join.length() < .0001, "Ready / green discontinuity")
	_check(height > 3.85 and height < INF and path.peak.x * fps < 27 and path.peak.y * fps < 270 \
			and path.peak.z * fps < 10, "Grid orbit or gantry clearance %s" % path.peak)
	rig.free()


func _finish(fps: int, manual: bool, takeover := false, zoom := 0.0, lane := .43) -> void:
	var rig := _rig(manual, lane)
	rig.release()
	var eye := rig.eye
	if zoom != 0:
		eye.zoom(zoom, false)
		eye.look(Vector2(0, -.56), false)
	var motion := rig.hero.motion
	motion.coast(0, 22, false)
	for i in fps:
		rig.frame(1.0 / fps)
	var path := Sweep.new(eye)
	var origin := rig.hero.position
	var low := INF
	var clear := true
	var take := Vector3.ZERO
	var age := 0
	var duration := 0.0
	motion.acting.place = 1
	for i in 5 * fps:
		motion.coast(1.0 / fps, 22, true)
		rig.hero.position = origin - rig.axes.z * motion.runout
		if motion.remaining() <= 1.08:
			age += 1
		var interrupt := takeover and age == roundi(.32 * fps)
		if interrupt:
			eye.look(Vector2(.02, -.01), true)
		rig.frame(1.0 / fps, false, true)
		if age > 0:
			var offset := eye.position - rig.hero.position
			var across := offset.dot(rig.axes.x) + lane
			low = minf(low, offset.y)
			if across < .18 or across > rig.line.width - .18:
				clear = clear and offset.y >= 1.35
		var step := path.sample(eye)
		if interrupt:
			take = step
		if duration == 0 and eye.fov == 42:
			duration = float(age - 1) / fps
	if fps == 60:
		print("Finish manual=%s zoom %.2f lane %.2f time %.3f s, peak %s, low %.3f m, takeover %s" % [
				manual, zoom, lane, duration, path.peak, low, take])
	_check(clear and low >= (.359 if zoom != 0 else 1.3) \
			and path.peak.x * fps < (40 if zoom > 0 else 26) and path.peak.y * fps < 340 \
			and path.peak.z * fps < 50, "Finish cut %s" % path.peak)
	if takeover:
		_check(eye._review_orbit and take.x < .24 and take.y > .5 and take.y < 3 and take.z < 1.5 and eye.fov > 50,
				"Mouse could not take over the current shot")
	else:
		_check(duration >= .55 and duration <= .75 + 1.0 / fps and eye.fov == 42 \
				and rig.hero.to_local(eye.position).z > 2, "Missing finish portrait")
	rig.free()


func _framing(manual: bool) -> void:
	var rig := _rig(manual)
	rig.release()
	var eye := rig.eye
	var arm := eye.position - rig.hero.position
	var depth := arm.dot(rig.axes.z)
	var start := eye.fov
	var foot := eye.unproject_position(rig.hero.position).y / screen.size.y
	var head := eye.unproject_position(rig.hero.position + Vector3.UP * 1.75).y / screen.size.y
	_check(foot < .93 and head > .1 and foot - head > .32 and foot - head < .42, "Runner framing")
	rig.hero.motion.speed = 25
	for i in 120:
		rig.frame(1.0 / 60)
	print("Follow manual=%s depth %.3f height %.3f FOV %.2f..%.2f runner %.2f%%" % [
			manual, depth, arm.y, start, eye.fov, 100 * (foot - head)])
	if manual:
		_check(eye.distance >= 4 and eye.distance <= 4.25 and start >= 58 and start <= 59 \
				and eye.pitch >= -.21 and eye.pitch <= -.19 and eye.fov > start + 3 \
				and eye.fov <= start + 4.5, "Manual framing")
	else:
		_check(depth >= 4.1 and depth <= 4.4 and arm.y >= 1.95 and arm.y <= 2.15 \
				and start >= 56 and eye.fov <= 62, "Replay framing")
	rig.free()


func _zoom() -> void:
	var rig := _rig()
	rig.release()
	var eye := rig.eye
	# Two quick notches must add even while the first one is still travelling.
	var goal := eye.distance - .70
	eye.zoom(-.35, false)
	var path := Sweep.new(eye)
	for i in 60:
		if i == 4:
			eye.zoom(-.35, false)
		rig.frame(1.0 / 60)
		path.sample(eye)
	_check(is_equal_approx(eye.distance, goal) and path.peak.x < .075, "Stacked wheel notches")
	print("Two wheel notches, peak %.5f m" % path.peak.x)
	for limit in [1.8, 7.5]:
		var start := eye.distance
		eye.zoom(signf(limit - start) * 20, false)
		var peak := absf(start - eye.distance)
		var previous := start
		var smooth := eye.distance == start
		for i in 60:
			rig.frame(1.0 / 60)
			var change := eye.distance - previous
			peak = maxf(peak, absf(change))
			smooth = smooth and change * (limit - start) >= 0 and eye.distance >= 1.8 and eye.distance <= 7.5
			previous = eye.distance
		print("Zoom %.2f -> %.4f, peak %.4f m" % [start, eye.distance, peak])
		_check(smooth and peak < .56 and is_equal_approx(eye.distance, limit), "Zoom discontinuity")
	rig.free()


func _return(assist: bool) -> void:
	var rig := _rig()
	rig.release()
	var eye := rig.eye
	var heading := Camera.track_yaw(rig.axes)
	eye.looking = not assist
	eye.look(Vector2(PI / 2, 0), false)
	rig.frame(1.0 / 60)
	var path := Sweep.new(eye)
	if assist:
		eye.switch_direction(heading)
	else:
		eye.looking = false
	var aligned := true
	var at_200 := 0.0
	var frames := 0
	for i in 70:
		rig.frame(1.0 / 60)
		path.sample(eye)
		aligned = aligned and eye.project_input(Vector2.UP, heading).is_equal_approx(Vector2.RIGHT)
		var remaining := absf(angle_difference(heading, eye.view_yaw()))
		if i == 11:
			at_200 = rad_to_deg(remaining)
		if remaining > .001:
			frames += 1
	print("Return C=%s %.3f s, peak %.3f deg/frame, after 200 ms %.2f deg left" % [
			assist, frames / 60.0, path.peak.y, at_200])
	_check(aligned and frames >= 26 and frames <= 39 and path.peak.y < 4.5, "Orbit return")
	rig.free()


func _free() -> void:
	var rig := _rig()
	rig.release()
	var eye := rig.eye
	var expected := eye.yaw - .31
	var error := 0.0
	eye.look(Vector2(.31, 0), false)
	rig.hero.motion.speed = 20
	for i in 180:
		rig.axes = Basis(Vector3.UP, .045 * i)
		rig.hero.position -= rig.axes.z / 3.0
		rig.frame(1.0 / 60)
		var heading := Camera.track_yaw(rig.axes)
		var axis := eye.project_input(Vector2.UP, heading)
		error = maxf(error, absf(angle_difference(expected, Camera.track_yaw(eye.basis))))
		error = maxf(error, absf(angle_difference(expected, heading - axis.angle())))
	print("Free first-frame and bend optical / input error %.9f rad" % error)
	_check(error < .000001, "Delayed steering or heading drift")
	rig.free()


func _road(manual: bool) -> void:
	var rig := _rig(manual)
	rig.release()
	var eye := rig.eye
	var depth := (eye.position - rig.hero.position).dot(rig.axes.z)
	var height := eye.position.y
	rig.hero.motion.speed = 20
	# Alternate 5 cm lane and 3 cm height perturbations on a straight.
	# Use a straight tangent throughout the replay's look-ahead too.
	rig.line.angles.fill(rig.line.angles[0])
	var residual := Vector3.ZERO
	for i in 180:
		var centre := -rig.axes.z * (i / 3.0)
		var bump := rig.axes.x * .05 + Vector3.UP * .03
		rig.hero.position = centre + bump * (1 if i % 2 == 0 else -1)
		rig.frame(1.0 / 60)
		if i > 60:
			var local := (eye.position - centre) * rig.axes
			residual = residual.max((local - Vector3(0, height, depth)).abs())
	print("Road manual=%s residual lateral/vertical/longitudinal %s m" % [manual, residual])
	_check(residual.x < .005 and residual.y < .003 and residual.z < .0001, "Road shake or trail")
	rig.free()


func _replay_bend() -> void:
	var rig := _rig(false)
	rig.release()
	rig.hero.motion.speed = 22
	var path := Sweep.new(rig.eye)
	var peak_error := 0.0
	for i in 420:
		var m := 22.0 * (i + 1) / 30.0
		var point := rig.line.sample(m, rig.lane)
		rig.hero.position = point.origin
		rig.eye.follow(rig.hero, Vector2(m, rig.lane), point.basis, false, 1.0 / 30, false, false)
		path.sample(rig.eye)
		var drift := angle_difference(Camera.track_yaw(point.basis), Camera.track_yaw(rig.eye.basis))
		peak_error = maxf(peak_error, absf(drift))
	print("Replay bend 30 Hz peak %s, bearing error %.5f rad" % [path.peak, peak_error])
	_check(peak_error < .05 and path.peak.y < 1.2 and path.peak.x < .85, "Replay bend or yaw seam")
	rig.free()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(screen)
	screen.size = Vector2i(1280, 720)
	for manual in [true, false]:
		_framing(manual)
		_road(manual)
		for fps in [30, 60, 120]:
			for lane in [1.52, 6.0, 10.48]:
				_grid(fps, manual, lane)
			_finish(fps, manual)
	screen.size = Vector2i(960, 720)
	for lane in [1.52, 6.0, 10.48]:
		_grid(60, true, lane)
		_grid(60, false, lane)
	_finish(60, true, true)
	for lane in [.43, 11.57]:
		_finish(60, true, false, -4.0, lane)
		_finish(60, true, false, 4.0, lane)
	_zoom()
	_return(true)
	_return(false)
	_free()
	_replay_bend()
	screen.free()
	print("Camera failures ", failures)
	quit(0 if failures == 0 else 1)
