extends SceneTree
## Regression for real Windows playtest issues #29 and #30.
## Verify physical cargo and bins at Southworks as well as the original
## +Z-facing courier turning in every direction relative to its camera.
const PlayerScript = preload("res://scripts/player.gd")
const WorldPlan = preload("res://scripts/world_plan.gd")

func _initialize() -> void:
	call_deferred("_check")

func _fail(reason: String) -> void:
	for action in ["move_forward", "move_backward", "move_left", "move_right", "drive_accelerate"]:
		Input.action_release(action)
	push_error("SOUTHWORKS_PLAYTEST_SMOKE: " + reason)
	quit(1)

func _has_solid(chunk: Node3D, position: Vector3, size: Vector3) -> bool:
	for entry in chunk.get_children():
		if not (entry is StaticBody3D):
			continue
		var body := entry as StaticBody3D
		if body.position.distance_to(position) > 0.025 or (body.collision_layer & 1) == 0:
			continue
		for collider in body.get_children():
			if not (collider is CollisionShape3D):
				continue
			var shape := collider as CollisionShape3D
			if shape.shape is BoxShape3D and (shape.shape as BoxShape3D).size.distance_to(size) <= 0.02:
				return true
	return false

func _verify_southworks(city: Node3D, block: Vector2i) -> bool:
	var center := Vector3((float(block.x) + 0.5) * WorldPlan.BLOCK_SIZE, 0.0,
		(float(block.y) + 0.5) * WorldPlan.BLOCK_SIZE)
	city.call("set_focus", center)
	var loaded: Dictionary = city.get("_loaded")
	var chunk := loaded.get(block) as Node3D
	if chunk == null:
		_fail("Southworks block could not stream: " + str(block))
		return false
	# These are the EXACT large street boxes and posts from the original
	# Southworks frontage: collision and visible geometry share extents.
	var checked := 0
	for side in [-1.0, 1.0]:
		var bin_base := center + Vector3(side * 19.5, 0.45, -12.8)
		if not _has_solid(chunk, bin_base, Vector3(0.8, 0.9, 0.8)):
			_fail("One Southworks waist-high bin is still an uncollidable decoration: " + str(bin_base))
			return false
		checked += 1
	for offset_x in [-2.0, 6.0]:
		for index in range(3):
			var x := float(index % 2) * 1.2
			var y := floorf(float(index) / 2.0) * 1.02 + 0.52
			var crate := center + Vector3(offset_x + x, y, -18.5)
			if not _has_solid(chunk, crate, Vector3.ONE):
				_fail("South Bus Works cargo stack has a see-through crate: " + str(crate))
				return false
			checked += 1
	for x in [-9.0, 9.0]:
		if not _has_solid(chunk, center + Vector3(x, 1.20, -17.5),
				Vector3(0.30, 2.3, 0.30)):
			_fail("Metal service post has no collision matching its visual size")
			return false
		checked += 1
	assert(checked == 10)
	return true

# The collision layer, capsule and Kestrel shape are the actual game bodies.
# Sweep from the street, then across the same face with the long side of
# the car. A return value of true alone could mean an unrelated curb.
func _sweeps(game: Node3D, phase: String) -> bool:
	var car: CharacterBody3D = game.get("cars")[0]
	var walker: CharacterBody3D = game.get("player")
	var targets := [
		Vector3(67.5,.45,190.2), Vector3(106.5,.45,190.2),
		Vector3(85,.52,184.5), Vector3(86.2,.52,184.5),
		Vector3(93,.52,184.5), Vector3(94.2,.52,184.5),
		Vector3(78,1.2,185.5), Vector3(96,1.2,185.5)]
	var checked := 0
	var failures := 0
	for point: Vector3 in targets:
		var half_width := .4 if point.y < .5 else (.5 if point.y < .6 else .15)
		# Take the clear face of each stack. The taller crate uses the
		# same footprint, and the second crate sits 1.2 m along X.
		var side := 1.0 if point.x in [85.0,93.0,96.0] else -1.0
		var radial := Vector3.BACK
		if point.y < .5 or point.x==96.0:
			radial=Vector3.RIGHT if point.x < 87 else Vector3.LEFT
		for angle in [0.0, .32*side]:
			var approach := radial.rotated(Vector3.UP,angle)
			var from := point - 4.6*approach
			from.y=1.05
			for kind in ["walker","front","side"]:
				var body := walker if kind=="walker" else car
				var rotation := atan2(-approach.x,-approach.z) + (PI*.5 if kind=="side" else 0.0)
				var witness := KinematicCollision3D.new()
				var matched := false
				if body.test_move(Transform3D(Basis(Vector3.UP,rotation),from),approach*4.6,witness,.001,false,12):
					for i in witness.get_collision_count():
						var solid := witness.get_collider(i) as StaticBody3D
						if solid and solid.global_position.distance_to(point)<.03:
							matched = true
							break
				if not matched:
					print("SWEEP MISS ",phase," ",point," ",kind," ",angle," first ",witness.get_collider().global_position if witness.get_collision_count()>0 else Vector3.INF)
					failures+=1
				elif angle==0.0:
					var reach := .45 if kind=="walker" else (2.35 if kind=="front" else 1.175)
					if absf((4.6-witness.get_travel().length())-(reach+half_width))>.04:
						print("BOUNDS ",phase," ",point," ",kind," ",witness.get_travel())
						failures+=1
				checked+=1
			var focus := point-approach*2.0
			var clamped: Vector3 = game.call("_camera_clearance",focus,point+approach)
			if clamped.distance_to(focus)>=2.0-half_width:
				print("CAMERA MISS ",point," ",angle)
				failures+=1
			checked+=1
	print("SOUTHWORKS SWEEPS ",phase," count=",checked," failed=",failures)
	return failures==0

func _capture_vehicle_check(game: Node3D, label: String) -> bool:
	var output := OS.get_environment("NIGHTGRID_SOUTHWORKS_CAPTURE_DIR")
	if output.is_empty():
		return true
	if not output.is_absolute_path() or DisplayServer.get_name() == "headless" \
			or DirAccess.make_dir_recursive_absolute(output) != OK:
		_fail("Southworks evidence requires a native renderer and absolute path")
		return false
	game.get_node("HUD").hide()
	var clock: Node = game.get("day_night")
	clock.set("paused", true)
	clock.call("set_hour", 21.5)
	var camera: Camera3D = game.get("camera")
	camera.global_position = Vector3(82.5, 3.8, 175.9)
	camera.look_at(Vector3(85, .76, 182.04), Vector3.UP)
	camera.fov = 46.0
	for i in 16:
		await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(output.path_join(label + ".png")) != OK:
		_fail("Could not capture real Southworks exit frame")
		return false
	return true

func _check_vehicle(game: Node3D, player: CharacterBody3D) -> bool:
	var fleet: Array = game.get("cars")
	var car: CharacterBody3D = fleet[0]
	var blocker: CharacterBody3D = fleet[1]
	car.global_position = Vector3(80.32, 1.04, 184.50)
	car.rotation.y = -PI * .5
	player.global_position = car.global_position - Vector3(0, 0, 1.85)
	player.velocity = Vector3.ZERO
	car.set_meta("claimed", true)
	await physics_frame
	game.call("_toggle_car")
	if game.get("current_car") != car:
		_fail("Could not enter the actual South Bus Works test vehicle")
		return false
	Input.action_press("drive_accelerate", .45)
	var contacted := false
	for tick in 95:
		await physics_frame
		for index in car.get_slide_collision_count():
			var contact := car.get_slide_collision(index)
			var obstacle := contact.get_collider() as StaticBody3D
			if obstacle != null and obstacle.global_position.distance_to(Vector3(85, .52, 184.50)) < .03:
				contacted = true
		if contacted:
			break
	Input.action_release("drive_accelerate")
	# The previous enabled/disabled diagnostic stopped at the identical
	# x=82.14972 with speed=0; one tick observer missed the exact contact.
	# Re-probe from the stopped body using Godot's real swept shape. Do not
	# relax the stop bounds or substitute a position-only success.
	if not contacted and car.global_position.x <= 82.18 and absf(float(car.get("speed"))) <= .25:
		var witness := KinematicCollision3D.new()
		if car.test_move(car.global_transform,Vector3(.08,0,0),witness,.001,false,8):
			for i in witness.get_collision_count():
				var obstacle := witness.get_collider(i) as StaticBody3D
				if obstacle != null and obstacle.global_position.distance_to(Vector3(85,.52,184.50)) < .03:
					contacted = true
					print("SOUTHWORKS swept-shape contact verified at ",car.global_position)
	if not contacted or car.global_position.x > 82.18 or absf(float(car.get("speed"))) > .25:
		print("SOUTHWORKS CONTACT DIAGNOSTIC ", JSON.stringify({"contacted":contacted,"position":str(car.global_position),"speed":float(car.get("speed")),"velocity":str(car.velocity),"slide_count":car.get_slide_collision_count(),"args":OS.get_cmdline_user_args()}))
		_fail("The Kestrel must stop against the original cargo collider at street scale")
		return false
	var hit_x := car.global_position.x
	if not await _capture_vehicle_check(game,"cargo-contact"):
		return false
	car.global_position = Vector3(85.22, .975, 182.56)
	car.velocity = Vector3.ZERO
	car.set("speed", 0.0)
	# The exact curbside stack occupies the right door. A second parked
	# car blocks the roadway side until it is moved clear.
	blocker.global_position = Vector3(85.22, .84, 179.46)
	blocker.rotation.y = car.rotation.y
	await physics_frame
	await physics_frame
	game.call("_toggle_car")
	if game.get("current_car") != car or player.visible or player.collision_layer != 0:
		_fail("A blocked exit must keep the courier seated and non-colliding")
		return false
	if not await _capture_vehicle_check(game, "both-doors-blocked"):
		return false
	blocker.global_position = Vector3(63.0, .84, 176.4)
	await physics_frame
	await physics_frame
	game.call("_toggle_car")
	if game.get("current_car") != null or not player.visible or player.collision_layer != 1 \
			or player.global_position.z >= car.global_position.z - 1.45:
		_fail("The opposite door must release the courier to the clear side of the car")
		return false
	print("SOUTHWORKS_CAR_CONTACT ", JSON.stringify({"contact_x": hit_x,
		"car": str(car.global_position), "exit": str(player.global_position)}))
	return await _capture_vehicle_check(game, "clear-side-exit")

func _check() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		_fail("Playable scene missing")
		return
	var game := scene.instantiate() as Node3D
	root.add_child(game)
	await process_frame
	var city := game.get_node_or_null("CityDetails") as Node3D
	var player := game.get("player") as CharacterBody3D
	var session := root.get_node_or_null("GameSession")
	if city == null or player == null or session == null:
		_fail("Missing world player, city streamer or save session")
		return
	var seed := int(session.get("world_seed"))
	var signature := WorldPlan.manifest_signature(session.call("get_world_manifest"))
	var block := Vector2i(1, 3)
	if not _verify_southworks(city, block):
		return
	await physics_frame
	var center := Vector3(87.0, 0.0, 203.0)
	var space := game.get_world_3d().direct_space_state
	var probe := PhysicsRayQueryParameters3D.create(center + Vector3(-2.0, 0.8, -20.2),
		center + Vector3(-2.0, 0.8, -17.3))
	probe.collision_mask = 1
	var hit := space.intersect_ray(probe)
	if hit.is_empty() or not (hit.get("collider") is StaticBody3D):
		_fail("Actual Godot physics ray passes through Southworks crate")
		return
	if not _sweeps(game,"entry"):
		_fail("Southworks approach contact")
		return
	# Leave its streaming radius and return. All ten colliders must be
	# reconstructed correctly without changing the save manifest/seed.
	city.call("set_focus", Vector3(-203.0, 0.0, -203.0))
	await process_frame
	if city.get("_loaded").has(block):
		_fail("Distant Southworks chunk failed to unload")
		return
	if not _verify_southworks(city, block):
		return
	if int(session.get("world_seed")) != seed or WorldPlan.manifest_signature(session.call("get_world_manifest")) != signature:
		_fail("Collider restoration modified the saved world layout")
		return
	game.get_node("GameMenus").call("hide_for_game")
	game.set_process(false)
	await physics_frame
	if not _sweeps(game,"streamed"):
		_fail("Reloaded Southworks approach")
		return
	player.global_position=Vector3(82,1.15,177)
	var snapshot: Dictionary = session.call("make_snapshot",game.call("_capture_snapshot"))
	var restored: Dictionary = JSON.parse_string(JSON.stringify(snapshot))
	if not session.call("is_valid_snapshot",restored):
		_fail("Southworks v1 save contract")
		return
	game.call("_apply_snapshot",restored)
	await physics_frame
	await physics_frame
	if not _sweeps(game,"restored"):
		_fail("Restored Southworks approach")
		return
	if not await _check_vehicle(game, player):
		return

	var visual := player.get_node_or_null("Visual") as Node3D
	if visual == null:
		_fail("Courier visual missing")
		return
	var rig: Skeleton3D = visual.get("skeleton")
	if rig == null or rig.find_bone("Head") < 0:
		_fail("Character has no skinned head rig")
		return
	var tests := [
		[Vector2(0.0, -1.0), 0.0], [Vector2(0.0, 1.0), 0.0],
		[Vector2(-1.0, 0.0), 0.0], [Vector2(1.0, 0.0), 0.0],
		[Vector2(-0.7, -0.7), 0.45], [Vector2(0.7, -0.7), -0.60],
		[Vector2(0.0, -1.0), PI * 0.75], [Vector2(0.0, -1.0), -PI * 0.55]
	]
	for entry in tests:
		var axis: Vector2 = entry[0]
		var view_yaw: float = entry[1]
		var direction := Vector3(axis.x, 0.0, axis.y).rotated(Vector3.UP, view_yaw).normalized()
		var target_heading := PlayerScript.visual_yaw_for_motion(direction)
		var forward := Basis(Vector3.UP, target_heading).z
		if forward.dot(direction) < 0.999:
			_fail("Walking avatar faces camera instead of motion direction: " + str(entry))
			return
	# Do not accidentally alter physics rate while fixing render-facing.
	if int(Engine.physics_ticks_per_second) != 60:
		_fail("Courier fix changed independent 60Hz game physics")
		return
	if not await preload("res://tests/retire_fixture.gd").release(self,game):
		quit(1)
		return
	print("SOUTHWORKS_PLAYTEST_SMOKE PASS: 10 solid props, real car contact, blocked/clear exit, unload/reload and eight avatar headings")
	quit(0)
