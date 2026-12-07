extends SceneTree
## First walking segment of the Glassline survey. Uses standard movement
## inputs, not teleports between waypoints or an independent movement body.
const HQ = preload("res://scripts/synaxis_office.gd")
const TOLERANCE := .60
var player: CharacterBody3D
var world: Node3D

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	create_timer(60.0).timeout.connect(func():
		Input.action_release("move_forward")
		push_error("Glassline walking survey timed out")
		quit(2))
	world = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	await process_frame
	world.get_node("GameMenus").call("hide_for_game")
	world.get_node("HUD").hide()
	world.get_node("SurfaceTraffic").process_mode = Node.PROCESS_MODE_DISABLED
	player = world.get("player")
	var rail: Node3D = world.get("rail")
	var ground: Vector3 = rail.call("station_entrance", 3)
	var start := Vector2(ground.x, ground.z)
	player.global_position = ground
	world.get("city_details").call("set_focus", ground)
	for tick in range(22):
		await physics_frame
	var legs: Array[Vector2] = [Vector2(start.x,-47.7), Vector2(106.0,-47.7),
		Vector2(106.0,-49.45), Vector2(HQ.ENTRY.x,-49.45), Vector2(HQ.ENTRY.x,HQ.ENTRY.z)]
	var results: Array[Dictionary] = []
	var success := true
	for goal in legs:
		var leg := await _walk_to(goal)
		results.append(leg)
		if not leg["ok"]:
			success = false
			break
	var reachable := HQ.entrance_reachable(player.global_position)
	print("GLASSLINE_STATION_WALK ", JSON.stringify({"live_station_ground_point": str(ground),
		"synaxis_entry_reachable": reachable, "legs": results, "traffic": "disabled"}))
	quit(0 if success and reachable else 1)

func _walk_to(goal: Vector2) -> Dictionary:
	var from := Vector2(player.global_position.x, player.global_position.z)
	var max_ticks := ceili(from.distance_to(goal) / 7.5 * 60.0) + 100
	var lowest_feet := INF
	var highest_feet := -INF
	var ticks := 0
	while ticks < max_ticks:
		var at := Vector2(player.global_position.x, player.global_position.z)
		var offset := goal - at
		if offset.length() <= TOLERANCE:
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
		"ok": finish.distance_to(goal) <= TOLERANCE, "physics_ticks": ticks,
		"last_contact": contact, "min_player_y": lowest_feet if ticks > 0 else player.global_position.y,
		"max_player_y": highest_feet if ticks > 0 else player.global_position.y}
