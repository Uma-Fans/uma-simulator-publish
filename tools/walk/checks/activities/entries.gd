extends "res://tools/walk/checks/activities/motion_case.gd"

const RAILS := ["corner", "rail", "arch", "outward", "along", "slant", "returning"]
const EDGES := ["north", "channel", "offset", "crosslane", "oblique", "block"]

var min_bottom := INF
var nearest_rope := INF
var nearest_rim := INF
var board_clearance := INF
var board_support := 0.0
var span_of_hands := 0.0
var splash_count := 0


func entry(clip: String) -> void:
	var pool := action.pool
	var dive := clip in RAILS or clip in ["dive", "plunge", "ladder", "north", "offset", "block"]
	var origin := Vector3(144, 1.73, -44 if dive else -41.5)
	var heading := Vector3.FORWARD
	match clip:
		"corner":
			origin = Vector3(151.3, 1.73, -44.28)
			heading = Vector3.BACK
		"outward":
			# The pool target must remain usable while facing away.
			origin = Vector3(152.22, 1.74, -45.84)
			heading = Vector3.RIGHT
		"along":
			origin = Vector3(152.121, 1.73, -45.88)
			heading = Vector3.BACK
		"slant":
			origin = Vector3(135.879, 1.73, -45.80)
			heading = Vector3(-1,0,-1).normalized()
		"returning":
			origin = Vector3(152.121, 1.73, -68.20)
			heading = Vector3.RIGHT
		"rail":
			origin = Vector3(136.044, 1.73, -68.12)
			heading = Vector3.RIGHT
		"arch":
			origin = Vector3(151.726, 1.73, -46.91)
			heading = Vector3.LEFT
		"plunge", "ladder":
			origin = Vector3(135.98, 1.73, -57 if clip == "plunge" else -45.84)
			heading = Vector3.RIGHT
		"block":
			origin = Vector3(145.25, 2.29, -44.27)
		"offset":
			# Close to the edge of the starting board. The runner should
			# centre the boots between boards before leaving the lip.
			origin = Vector3(148.64, 1.73, -44.39)
		"crosslane":
			origin = Vector3(133.724, 1.73, -56.99)
			heading = Vector3.RIGHT
		"oblique":
			origin = Vector3(154.276, 1.73, -64)
			heading = Vector3.LEFT.rotated(Vector3.UP, -.42)
		"north", "channel":
			origin = Vector3(142.75, 1.74, -70.0 if dive else -72)
			heading = Vector3.BACK
	if not _begin(clip, origin, heading):
		return
	for i in 12:
		_ground(Vector3.ZERO)
	if dive:
		_check(pool.available(), "valid deck approach")
		pool.enter(true)
		if clip == "block":
			_check(absf(pool.entry.lip.x - 1.25) < .002 and absf(pool.entry.lip.y - 2.235) < .004,
					"load on the sloped board in lane four")
	else:
		gait.speed = Travel.MAX_RUN_SPEED
		gait.phase = .53
	var hands := -1
	var head := -1
	var toes := -1
	var glide := 0
	var crossed := -1
	var surface_hit := -1
	var second_hit := -1
	var approach := ceili(pool.entry.approach_time / DT) if dive else 0
	for i in (162 + approach):
		var event := i - approach
		if not pool.active:
			if i == 4 and clip != "runin":
				player.ground.jump()
			_ground(heading * Travel.MAX_RUN_SPEED)
			if pool.inside(player.position) and player.velocity.y <= 0:
				if player.ground.airborne and clip == "splash":
					splash_count += 1
				crossed = i
				pool.enter()
				player.ground.reset()
		else:
			var previous := player.position
			pool.tick(DT, Vector2.ZERO, Vector3.ZERO)
			if not dive and i == crossed + 1:
				var retained := heading.dot(player.position - previous) / DT
				# Near the opposite edge or a rope, the cross-lane
				# component is braked earlier to clear the obstacle.
				var fraction := .55 if clip in ["crosslane", "oblique"] else .86
				_check(retained >= fraction * Travel.MAX_RUN_SPEED, "carry horizontal speed into water " + clip)
		if is_instance_valid(pool._spray):
			if surface_hit < 0 and pool._spray.visible:
				surface_hit = i
			if second_hit < 0 and pool._spray._centres.size() == 2:
				second_hit = i
		var frame: Transform3D = pool.basin.global_transform.affine_inverse() * player.facing.global_transform
		if dive:
			var total := 0
			for bone: String in ["Head", "Chest", "Hip", "Knee_L", "Knee_R", "Wrist_L", "Wrist_R",
					"Hand_Attach_L", "Hand_Attach_R", "Toe_L", "Toe_R", "Ankle_L", "Ankle_R"]:
				var point := frame * _marker(bone)
				if point.y < pool.WATER:
					total += 1
					if hands < 0 and bone.begins_with("Hand"):
						hands = i
					if head < 0 and bone == "Head":
						head = i
					if toes < 0 and bone.begins_with("Toe"):
						toes = i
				if absf(point.z) < pool.HALF.z and absf(point.x) < pool.HALF.x:
					min_bottom = minf(min_bottom, point.y - .18)
					var delta := Vector2(point.x - clampf(snappedf(point.x, 2.5), -5, 5), point.y - 1.536)
					nearest_rope = minf(nearest_rope, delta.length() - .063)
			if total == 13:
				glide += 1
			if event >= 48 and event < 96:
				span_of_hands = maxf(span_of_hands, _marker("Wrist_L").distance_to(_marker("Wrist_R")))
			if clip == "block" and event <= 35:
				var contact := INF
				for side in ["L", "R"]:
					for pad in [_sole("Toe_" + side, .045), _sole("Ankle_" + side, -.035)]:
						var pt := pool.basin.to_local(pad)
						var gap := pt.y - pool.entry.board_top(pt.z)
						board_clearance = minf(board_clearance, gap)
						if absf(pt.x - 1.25) < .296 and absf(pt.z - 12.66) < .28:
							contact = minf(contact, gap)
				if event <= 21:
					board_support = maxf(board_support, contact)
			if event >= 25 and event < 88:
				for side in ["L","R"]:
					for pad in [_sole("Toe_" + side, .045),_sole("Ankle_" + side, -.035)]:
						var pt := pool.basin.to_local(pad)
						if pool.edge_distance(pt) <= .02:
							nearest_rim = minf(nearest_rim, pt.y - pool.COPING)
		record.capture(player.facing.global_transform, {"water":pool.WATER, "entry":pool._weight, "approach":approach})
	if dive:
		_check(hands >= 0 and hands < head and head < toes, "hands, head then feet cross water " + str([hands,head,toes]))
		_check(glide >= 12, "underwater glide")
	elif clip == "runin":
		_check(crossed >= 0 and crossed <= 12 and not player.ground.airborne, "run through lip")
	_check(pool.swimming(), "settle into a tread")
	_check(surface_hit >= 0 and second_hit > surface_hit and not pool._spray.visible, "brief two-part water contact " + clip)
	if dive:
		_check(surface_hit == hands, "splash follows first hand " + clip)
	pool.reset()


# A toe can catch the lip between two adjacent stance samples. Export
# each run-in as its own take so that the first frame after a reset
# never contributes a rotation jump to the preceding approach.
func block_approach() -> void:
	var pool := action.pool
	for approach: String in ["coping", "halt", "graze", "graze_live", "coping_live"]:
		var live := approach.ends_with("_live")
		var count := 1 if live else (32 if approach == "coping" else 16)
		for j in count:
			player.reset_position()
			var control := Travel.new()
			var x := 141.06 if approach.begins_with("coping") else 147.86
			player.position = Vector3(x, 1.73, -41.73)
			player.facing.rotation.y = PI
			for i in 12:
				_ground(Vector3.ZERO)
			gait.speed = Travel.MAX_RUN_SPEED
			gait.phase = 0.0 if live else (float(j) + .25) / count
			if live:
				player.velocity = Vector3.FORWARD * Travel.MAX_RUN_SPEED
			record.begin("%s_%02d" % [approach, j])
			# Include the complete 0.33 s entry blend or the last few
			# steps as the animation catches up with a stopped capsule.
			var ticks := 135 if live else (78 if approach == "halt" else 32)
			for i in ticks:
				if pool.active:
					pool.tick(DT, Vector2.ZERO, Vector3.ZERO)
				else:
					if i == 4 and approach.begins_with("graze"):
						player.ground.jump()
					var motion := Vector3.FORWARD * Travel.MAX_RUN_SPEED
					if live:
						motion = control.motion(Vector3.FORWARD, player.velocity, player.facing, DT, false, true)
					_ground(motion, live)
					if pool.inside(player.position) and player.velocity.y <= 0:
						pool.enter()
						player.ground.reset()
				record.capture(player.facing.global_transform, {"water":pool.WATER})
			match approach:
				"coping_live", "graze_live": _check(pool.swimming(), "surface after " + approach)
				"coping": _check(pool.active, "cross coping into water")
				"halt": _check(not pool.active and player.position.z > -44, "stop at block")
				"graze": _check(player.ground.airborne and player.position.z < -45, "clear block")
			pool.reset()


func report(rigs: int) -> void:
	if record.peaks.has("block"):
		print("Block clearance ", board_clearance * 1000, " mm, support gap ", board_support * 1000, " mm")
		_check(board_clearance >= 0.0 and board_support < .003, "load on the block without cutting through it")
	if min_bottom < INF:
		print("Dive boots above coping ", nearest_rim * 1000, " mm, bottom gap ", min_bottom * 1000,
				" mm, rope gap ", nearest_rope * 1000, " mm, wrist span ", span_of_hands * 1000, " mm")
		_check(nearest_rim > -.002 and min_bottom > .0 and nearest_rope > .0, "clear coping, tiles and ropes")
		_check(span_of_hands < .15, "streamline wrists together")
	if record.peaks.has("splash"):
		_check(splash_count == rigs, "transfer from a top-speed leap")
