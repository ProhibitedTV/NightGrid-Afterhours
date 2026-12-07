extends SceneTree
## Exercise the real player controller from Helix to the existing interaction
## areas. Do not teleport between waypoints, jump, or modify the city.
const HQ = preload("res://scripts/synaxis_office.gd")
const TOLERANCE := 0.60
const AFTERIMAGE_TOLERANCE := 0.08
var player: CharacterBody3D
var world: Node3D

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	create_timer(85.0).timeout.connect(func():
		Input.action_release("move_forward")
		push_error("Glassline walking survey timed out")
		quit(2))
	world = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	await process_frame
	world.get_node("GameMenus").call("hide_for_game")
	world.get_node("HUD").hide()
	var traffic_on := "--glassline-traffic-on" in OS.get_cmdline_user_args()
	if not traffic_on:
		world.get_node("SurfaceTraffic").process_mode = Node.PROCESS_MODE_DISABLED
	player = world.get("player")
	var rail: Node3D = world.get("rail")
	var ground: Vector3 = rail.call("station_entrance", 3)
	var city: Node = world.get("city_details")
	var venues: Node = world.get("venue_system")
	var afterimage: Vector3 = venues.call("venue_position", "afterimage")
	player.global_position = ground
	city.call("set_focus", ground)
	for tick in range(22):
		await physics_frame

	var legs: Array[Dictionary] = []
	var helix_to_synaxis: Array[Vector2] = [Vector2(ground.x,-47.7), Vector2(106.0,-47.7),
		Vector2(106.0,-49.45), Vector2(HQ.ENTRY.x,-49.45), Vector2(HQ.ENTRY.x,HQ.ENTRY.z)]
	var synaxis_ok := await _walk_section("Synaxis", helix_to_synaxis, legs)
	synaxis_ok = synaxis_ok and HQ.entrance_reachable(player.global_position)

	# Cross the service street at the existing paint. Take the building side
	# of the corner mast rather than walking directly into it.
	var synaxis_to_afterimage: Array[Vector2] = [Vector2(76.5,-49.45), Vector2(68.3,-49.45),
		Vector2(68.3,-67.0), Vector2(66.8,-69.0), Vector2(66.8,-103.9), Vector2(71.0,-103.9),
		Vector2(afterimage.x, afterimage.z)]
	var afterimage_ok := false
	var afterimage_distance := -1.0
	if synaxis_ok and afterimage != Vector3.ZERO:
		afterimage_ok = await _walk_section("Afterimage", synaxis_to_afterimage, legs, AFTERIMAGE_TOLERANCE)
		afterimage_distance = player.global_position.distance_to(afterimage)
		var venue: Dictionary = venues.call("nearest_venue", player.global_position)
		# Match the world interaction's legacy anchor check, not just frontage.
		afterimage_ok = afterimage_ok and venue.get("id", "") == "afterimage" and afterimage_distance < 0.3

	var afterimage_to_quay: Array[Vector2] = [Vector2(105.5,-105.7), Vector2(126.5,-105.7),
		Vector2(134.5,-105.7), Vector2(134.5,-103.4)]
	var quay_ok := false
	var fitted_door := false
	var expect_pilot := "--glassline-quay-pilot" in OS.get_cmdline_user_args()
	if afterimage_ok:
		quay_ok = await _walk_section("Quay Coffee", afterimage_to_quay, legs)
		var lot: Node3D = city.call("nearby_walk_in", player.global_position)
		if lot != null:
			fitted_door = lot.has_node("EntryDoor/FittedDoorArt")
		quay_ok = quay_ok and lot != null and lot.name == &"WalkInLot_0" \
			and lot.call("doorway_reachable", player.global_position) and fitted_door == expect_pilot

	print("GLASSLINE_STATION_WALK ", JSON.stringify({"live_station_ground_point": str(ground),
		"synaxis_entry_reachable": synaxis_ok, "afterimage_anchor_reachable": afterimage_ok,
		"afterimage_anchor_distance_m": afterimage_distance, "quay_entry_reachable": quay_ok,
		"quay_fitted_door": fitted_door, "legs": legs, "traffic": "enabled" if traffic_on else "disabled"}))
	quit(0 if synaxis_ok and afterimage_ok and quay_ok else 1)

func _walk_section(section: String, goals: Array[Vector2], results: Array[Dictionary],
		final_tolerance: float = TOLERANCE) -> bool:
	for index in goals.size():
		var tolerance := final_tolerance if index == goals.size() - 1 else TOLERANCE
		var leg := await _walk_to(goals[index], tolerance)
		leg["section"] = section
		results.append(leg)
		if not leg["ok"]:
			return false
	return true


func _walk_to(goal: Vector2, tolerance: float) -> Dictionary:
	var from := Vector2(player.global_position.x, player.global_position.z)
	var max_ticks := ceili(from.distance_to(goal) / 7.5 * 60.0) + 100
	var lowest_feet := INF
	var highest_feet := -INF
	var ticks := 0
	while ticks < max_ticks:
		var at := Vector2(player.global_position.x, player.global_position.z)
		var offset := goal - at
		if offset.length() <= tolerance:
			break
		var heading := atan2(-offset.x, -offset.y)
		world.set("yaw", heading)
		player.set("camera_yaw", heading)
		Input.action_press("move_forward")
		await physics_frame
		ticks += 1
		lowest_feet = minf(lowest_feet, player.global_position.y)
		highest_feet = maxf(highest_feet, player.global_position.y)
	Input.action_release("move_forward")
	var finish := Vector2(player.global_position.x, player.global_position.z)
	var contact := ""
	if player.get_slide_collision_count() > 0:
		var collider := player.get_slide_collision(0).get_collider() as Node
		if collider != null:
			contact = str(collider.get_path())
	return {"start": str(from), "waypoint": str(goal), "finish": str(finish),
		"ok": finish.distance_to(goal) <= tolerance, "physics_ticks": ticks,
		"last_contact": contact, "min_player_y": lowest_feet if ticks > 0 else player.global_position.y,
		"max_player_y": highest_feet if ticks > 0 else player.global_position.y}
