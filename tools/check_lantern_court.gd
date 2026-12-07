extends SceneTree
## Exact player collision shape against the live city including unstreamed props.
const PILOT = preload("res://scripts/lantern_court_pilot.gd")
const Drive = preload("res://scripts/driving_trial.gd")
const START = Vector3(29.0, 1.16, 125.25)
const ROUTE = [
	START, Vector3(29.1, 1.16, 134.5), Vector3(29.3, 1.16, 147.2),
	Vector3(30.12, 1.16, 152.0), Vector3(30.12, 1.16, 156.8),
	Vector3(30.12, 1.16, 159.7), Vector3(38.8, 1.16, 159.7),
	Vector3(30.12, 1.16, 159.7), Vector3(19.2, 1.16, 159.7)]
var world: Node3D

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("LANTERN COURT QA: " + message)
	world.queue_free()
	await process_frame
	quit(1)

func _run() -> void:
	var enabled := "--lantern-court-pilot" in OS.get_cmdline_user_args()
	world = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	await process_frame
	world.set_process(false)
	world.set_process_input(false)
	world.get_node("GameMenus").call("hide_for_game")
	world.get_node("HUD").hide()
	world.get_node("SurfaceTraffic").process_mode = Node.PROCESS_MODE_DISABLED
	var player: CharacterBody3D = world.get("player")
	player.set_physics_process(false)
	player.global_position = START
	var city: Node = world.get("city_details")
	city.call("set_focus", START)
	for i in range(8):
		await physics_frame
	var chunk: Node = city.get("_loaded").get(PILOT.BLOCK)
	if not is_instance_valid(chunk):
		await _fail("Pilot block not loaded")
		return
	var court := chunk.get_node_or_null("LanternCourtPilot")
	if (court != null) != enabled or not chunk.has_node("WalkInLot_0") or not chunk.has_node("WalkInLot_1"):
		await _fail("Pilot toggle or legacy shell regression")
		return
	var prop := chunk.get_node_or_null("StreetPropCollision/AlleyDumpster") as StaticBody3D
	if prop == null or prop.find_children("*", "CollisionShape3D", false, false).size() != 2:
		await _fail("Dumpster lost its two original contact shapes")
		return
	var shaped := prop.find_children("*", "CollisionShape3D", false, false)
	if (shaped[0].shape as BoxShape3D).size != Vector3(2.35,1.30,1.80) or (shaped[1].shape as BoxShape3D).size != Vector3(2.48,.14,1.90):
		await _fail("Dumpster collision footprint changed")
		return
	if (not prop.find_children("FoundryDetailBatch*", "MultiMeshInstance3D", false, false).is_empty()) != enabled:
		await _fail("Dumpster finish leaked outside pilot or is missing")
		return
	var bus: Array = world.get("traffic").call("get_map_stops")
	if bus.size() <= 4 or bus[4] != Vector2(41.0, 112.75):
		await _fail("Nearby bus support changed")
		return
	for i in range(ROUTE.size() - 1):
		var at: Vector3 = ROUTE[i]
		var motion: Vector3 = ROUTE[i+1] - at
		var witness := KinematicCollision3D.new()
		if player.test_move(Transform3D(Basis.IDENTITY, at), motion, witness, .01, true):
			await _fail("Capsule blocked at leg %s by %s" % [i, witness.get_collider()])
			return
		var checkpoints := ceili(motion.length())
		for j in range(checkpoints + 1):
			var p := at + motion * (float(j) / checkpoints)
			var ray := PhysicsRayQueryParameters3D.create(p, p - Vector3.UP * 1.75, 1, [player.get_rid()])
			if player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				await _fail("No walkable support at %s" % p)
				return
	if enabled:
		var batches := court.find_children("FoundryDetailBatch*", "MultiMeshInstance3D", false, false)
		var instances := 0
		var photographed := 0
		for view: MultiMeshInstance3D in batches:
			instances += view.multimesh.instance_count
			var mat := view.material_override as StandardMaterial3D
			if mat != null and mat.normal_texture != null and mat.roughness_texture != null:
				photographed += 1
		if batches.size() < 6 or batches.size() > 15 or instances < 420 or photographed < 2:
			await _fail("Missing material/geometry batches, or excessive batch count")
			return
		print("FOUNDRY DETAILS: %s meshes in %s static batches" % [instances, batches.size()])
		for fixture in court.find_children("*", "CollisionShape3D", true, false):
			var collision := fixture as CollisionShape3D
			var box := collision.shape as BoxShape3D
			var minimum_z := collision.global_position.z - box.size.z * .5
			var maximum_z := collision.global_position.z + box.size.z * .5
			if minimum_z < 124.0 or maximum_z >= Drive.START.y - Drive.RADIUS:
				await _fail("New contact geometry enters the street edge or Southworks race start")
				return
		var ray := PhysicsRayQueryParameters3D.create(Vector3(19.6,.46,162.45), Vector3(19.6,.46,163.45), 1)
		var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
		if hit.is_empty() or "LanternCourtPilot" not in str(hit["collider"].get_path()):
			await _fail("Bench does not own its solid collision")
			return
	print("LANTERN COURT PASS: pilot=%s, %s capsule sweeps; pavement, both original shops and bus stop intact" % [enabled, ROUTE.size()-1])
	if "--court-play" in OS.get_cmdline_user_args():
		if not enabled or DisplayServer.get_name() == "headless":
			await _fail("Play mode needs native rendering and --lantern-court-pilot")
			return
		world.get_node("SurfaceTraffic").process_mode = Node.PROCESS_MODE_INHERIT
		world.get_node("HUD").show()
		world.set_process(true)
		world.set_process_input(true)
		player.set_physics_process(true)
		world.call("_snap_camera")
		print("LANTERN COURT PLAY: start at the north service lane entrance")
		return
	var output := OS.get_environment("NIGHTGRID_COURT_CAPTURE_DIR")
	if not output.is_empty():
		if not enabled or DisplayServer.get_name() == "headless" or not output.is_absolute_path() or not DirAccess.dir_exists_absolute(output):
			await _fail("Capture needs enabled pilot, native renderer and existing output folder")
			return
		var clock: Node = world.get("day_night")
		clock.set("paused", true)
		var wet := "--court-wet" in OS.get_cmdline_user_args()
		clock.call("set_weather", "rain" if wet else "clear")
		clock.call("set_hour", 19.55 if wet else 17.3)
		var camera: Camera3D = world.get("camera")
		camera.make_current()
		camera.fov = 64.0
		player.hide()
		for record in [
			["service-lane", Vector3(28.3,2.25,125.3), Vector3(29.35,2.69,144.1)],
			["court", Vector3(23.5,2.26,165.22), Vector3(24.9,1.67,153.9)],
			["service-prop", Vector3(30.9,1.68,158.05), Vector3(28.1,.96,155.0)],
			["bench-detail", Vector3(23.15,1.75,161.35), Vector3(19.95,.94,164.2)],
			["approach", Vector3(34.5,7.2,120.5), Vector3(28.8,3.5,137.5)]]:
			camera.global_position = record[1]
			camera.look_at(record[2])
			for i in range(35):
				await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(output.path_join(record[0] + ".png")) != OK:
				await _fail("Could not save " + record[0])
				return
		print("LANTERN COURT CAPTURES: ", root.size)
	world.queue_free()
	await process_frame
	quit()
