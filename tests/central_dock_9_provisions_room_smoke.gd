extends SceneTree
## Fails closed without the opt-in, and uses the real city and player input.
const Plan = preload("res://scripts/world_plan.gd")
const Room = preload("res://scripts/central_dock_9_provisions_room.gd")
const ENTRY = Vector3(-18.5, 0.15, 29.0 - Plan.PUBLIC_FACADE_SETBACK)
var actor: CharacterBody3D

func _initialize() -> void:
	create_timer(75.0, true, false, true).timeout.connect(func() -> void: _fail("Timed out"))
	call_deferred("_check")

func _fail(why: String) -> void:
	push_error("DOCK_9_ROOM_SMOKE: " + why)
	quit(1)

func _step(action: StringName, until: Callable, for_ticks: int = 125) -> bool:
	Input.action_press(action, 0.70)
	var reached := false
	for _tick in range(for_ticks):
		await physics_frame
		if until.call():
			reached = true
			break
	Input.action_release(action)
	for _tick in range(8):
		await physics_frame
	return reached

func _check() -> void:
	if not Room.dock_enabled():
		_fail("Run with -- --dock-9-provisions-room")
		return
	var game: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	await process_frame
	game.get_node("GameMenus").call("hide_for_game")
	actor = game.get("player")
	var city: Node3D = game.get("city_details")
	var session := root.get_node("GameSession")
	var identity := Plan.manifest_signature(session.call("get_world_manifest"))
	game.set_process(false)
	game.set_physics_process(false)
	city.call("set_focus", Vector3(-203.0, 0.0, -203.0))
	await process_frame
	if (city.get("_loaded") as Dictionary).has(Vector2i(-1, 0)):
		_fail("Can’t distinguish initial collision stage from the finished room")
		return
	city.call("_run_build_stage", Vector2i(-1, 0))
	var stage: Dictionary = (city.get("_staging") as Dictionary).get(Vector2i(-1, 0), {})
	var chunk: Node3D = stage.get("node")
	if chunk == null:
		_fail("Dock 9 stage-zero chunk not found")
		return
	var initial: Array[Node] = chunk.find_children("Dock9StageZeroSolid_*", "CollisionShape3D", true, false)
	if initial.size() != 10:
		_fail("All 10 room-envelope and furniture solids must be ready before visual dressing")
		return
	city.call("set_focus", ENTRY)
	var room := chunk.get_node_or_null("PhotorealFrontage_-1_0_1/Dock9ProvisionsRoom") as Room
	if room == null or initial != chunk.find_children("Dock9StageZeroSolid_*", "CollisionShape3D", true, false):
		_fail("Finishing stage replaced collision or failed to dress actual Dock 9")
		return
	var lighting: Node3D = game.get_node("NightLighting")
	lighting.call("set_focus", ENTRY + Vector3(0, 0, Room.LENS_Z))
	game.get_node("DayNight").call("set_hour", 21.0)
	var pool: Array = lighting.get("_pool")
	var lamp_found := false
	for lamp: OmniLight3D in pool:
		var lens := ENTRY + Vector3(0, Room.LENS_Y - .16, Room.LENS_Z)
		if lamp.global_position.distance_to(lens) < 0.03 and lamp.visible and not lamp.shadow_enabled:
			lamp_found = true
	if pool.size() != 8 or not lamp_found:
		_fail("Real interior lens did not borrow a fixed slot from the original eight-light pool")
		return

	actor.global_position = ENTRY + Vector3(0, 0.95, -1.55)
	actor.velocity = Vector3.ZERO
	game.set("yaw", PI)
	actor.set("camera_yaw", PI)
	game.set_process(true)
	game.set_physics_process(true)
	for _tick in range(16):
		await physics_frame
	if not str(city.call("dock_9_notice_at", actor.global_position)).is_empty():
		_fail("Exterior sidewalk improperly triggers a room interaction")
		return
	if not await _step("move_forward", func() -> bool: return actor.global_position.z > ENTRY.z + 4.40):
		_fail("Normal controls could not walk through the original entrance into the new room")
		return
	if not actor.is_on_floor() or not await _step("move_right", func() -> bool: return actor.global_position.x < ENTRY.x - 1.06):
		_fail("Normal lateral controls did not reach the wider room")
		return
	if not await _step("move_forward", func() -> bool: return actor.global_position.z > ENTRY.z + 4.84):
		_fail("Service counter approach did not stay clear")
		return
	game.call("_toggle_interaction")
	if str(game.get("notification")) != Room.CHECKOUT_NOTE:
		_fail("Actual interaction dispatch did not show the readable crate-return notice")
		return
	Input.action_press("move_forward", 0.70)
	var blocked_count := 0
	for _tick in range(34):
		await physics_frame
		for slide in range(actor.get_slide_collision_count()):
			var hit := actor.get_slide_collision(slide)
			if hit.get_normal().z < -0.8:
				blocked_count += 1
	Input.action_release("move_forward")
	if blocked_count < 1 or actor.global_position.z >= ENTRY.z + Room.CHECKOUT.z:
		_fail("Walked through service desk furniture instead of contacting the stage-zero obstacle")
		return
	var service_at := actor.global_position
	var indoor: Dictionary = session.call("make_snapshot", game.call("_capture_snapshot"))
	if not bool(session.call("is_valid_snapshot", indoor)):
		_fail("Indoor location corrupted canonical save contents")
		return
	if not await _step("move_left", func() -> bool: return actor.global_position.x > ENTRY.x + 1.04):
		_fail("Could not traverse the broad room across the customer aisle")
		return
	game.call("_toggle_interaction")
	if str(game.get("notification")) != Room.STOCK_NOTE:
		_fail("Stock browse stop is not reachable through real normal interaction")
		return
	if not await _step("move_right", func() -> bool: return actor.global_position.x <= ENTRY.x + 0.11):
		_fail("Could not return to the central aisle")
		return
	if not await _step("move_backward", func() -> bool: return actor.global_position.z < ENTRY.z - 0.86):
		_fail("The physical room does not have a continuous exit through the original doorway")
		return
	game.call("_apply_snapshot", indoor)
	if actor.global_position.distance_to(service_at) > 0.08 or (
			Plan.manifest_signature(session.call("get_world_manifest")) != identity):
		_fail("Save restoration moved the indoor player or changed permanent lots")
		return
	if not await _step("move_left", func() -> bool: return actor.global_position.x >= ENTRY.x - .11):
		_fail("Restored player can't return to the central aisle")
		return
	if not await _step("move_backward", func() -> bool: return actor.global_position.z < ENTRY.z - 0.86):
		_fail("Restored room does not allow normal egress")
		return
	print("DOCK_9_ROOM_SMOKE PASS: %.2fm deep actual walk, 10 early solids, service note and browse, desk contact, original light budget, exterior exit, canonical restore and second exit" % [service_at.z - ENTRY.z])
	await preload("res://tests/retire_fixture.gd").finish(self, game)
