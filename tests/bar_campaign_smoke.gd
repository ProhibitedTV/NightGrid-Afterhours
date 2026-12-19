extends SceneTree
## Run only with an isolated APPDATA or XDG_DATA_HOME under .bar-qa.
const Home = preload("res://scripts/starter_home.gd")
const Bar = preload("res://scripts/bar_state.gd")
const RoadCars = preload("res://scripts/road_car_catalog.gd")
var world: Node
var session: Node
var failed := false

func _initialize() -> void:
	call_deferred("_boot")

func _check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error("BAR CAMPAIGN: " + reason)
		quit(1)

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func press(key: Key, pad := -1) -> void:
	for down in [true, false]:
		var event: InputEvent
		if pad >= 0:
			event = InputEventJoypadButton.new()
			event.button_index = pad
		else:
			event = InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame

func click(button: Button) -> void:
	await process_frame
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = button.get_global_rect().get_center()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
		await process_frame

func still(label: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.has_environment("BAR_STILLS"):
		return
	for i in 3:
		await RenderingServer.frame_post_draw
	var frame := root.get_texture().get_image()
	frame.resize(960, 540, Image.INTERPOLATE_LANCZOS)
	frame.save_jpg("user://" + label + ".jpg", .92)

func place(at: Vector3) -> void:
	world.city_details.set_focus(at)
	world.player.global_position = at
	world.player.velocity = Vector3.ZERO
	world._snap_camera()
	await ticks(5)

func enter(site: String) -> void:
	await place(world.venue_system.venue_position(site))
	await press(KEY_H)
	_check(world.interiors.active_site_id() == site, "enter " + site)
	var flights: Array = world.interiors._room.find_children("TideMarks*", "Node3D", true, false)
	_check(flights.size() >= 4, "stocked counter and shelves")
	world.player.global_position = world.interiors.get_counter_point()
	await ticks(4)

func buy(strong := false, pad := false) -> void:
	var cash: int = world.cash
	await press(KEY_G, JOY_BUTTON_X if pad else -1)
	_check(world._bar_button.visible, "staffed counter")
	if pad:
		await press(KEY_F, JOY_BUTTON_RIGHT_SHOULDER)
	else:
		await press(KEY_F)
	_check(world._drink_menu, "drink menu")
	if pad:
		await press(KEY_2 if strong else KEY_1, JOY_BUTTON_X if strong else JOY_BUTTON_A)
	elif world.bar.stage == Bar.Stage.DRUNK:
		await click(world.venue_service_button)
	else:
		await press(KEY_2 if strong else KEY_1)
	_check(not world._drink_menu, "purchase dismissed")
	world._order_drink(0)
	_check(world.cash == cash - (14 if strong else 8) and not world.venue_panel.visible, "single charge")
	print("ORDER ", world.interiors.active_site_id(), " ", Bar.NAMES[world.bar.stage], " cash ", world.cash)

func leave() -> void:
	world.player.global_position = world.interiors.get_exit_point()
	await press(KEY_H, JOY_BUTTON_LEFT_SHOULDER)
	_check(not world.interiors.is_inside(), "exit")

func save_reload() -> void:
	await place(Home.entry())
	_check(world._save_game(), "hotel checkpoint " + str(world.save_availability()))
	var expected: Dictionary = session.read_snapshot()
	await press(KEY_F9)
	while current_scene == null or current_scene == world:
		await process_frame
	world = current_scene
	await ticks(8)
	_check(world.cash == int(expected.cash) and absf(world.bar.points - expected.bar.points) < .1, "reload")
	_check(not world._blacking_out() and not world.player.input_blocked, "reload control")
	print("RELOAD ", world.bar.snapshot())

func _boot() -> void:
	if not OS.get_user_data_dir().replace("\\","/").contains("/.bar-qa/"):
		push_error("Refusing to use a normal profile")
		quit(1)
		return
	session = root.get_node("GameSession")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	while current_scene == null or not current_scene.has_node("GameMenus"):
		await process_frame
	world = current_scene
	if world.game_menu.is_open():
		world.game_menu.hide_for_game()
	await ticks(24)
	print("BOOT ", world.scene_file_path, " ", RenderingServer.get_video_adapter_name(), " ", world.cash)
	world._accept_opening()
	world.day_night.set_hour(21.0)
	world.day_night.paused = true
	world.venue_system.set_hour(21.0)
	world.game_menu.update_setting("bar_blur", true)
	var legacy: Dictionary = world._capture_snapshot()
	legacy.erase("bar")
	_check(session.is_valid_snapshot(session.make_snapshot(legacy)), "legacy slot")
	_check(world._wake_point(Bar.FALLBACK).is_finite(), "reserve walk")
	_check(not world._wake_point(Vector3.ZERO).is_finite(), "no roadway")
	await enter("ink_tonic")
	await press(KEY_G)
	await press(KEY_F)
	await still("order")
	world.day_night.set_hour(12.0)
	world._order_drink(0)
	_check(world.cash == 75 and world.bar.points == 0, "closed")
	world.day_night.set_hour(21.0)
	await press(KEY_F)
	_check(not world._drink_menu and world.venue_service_button.visible, "return to service")
	await press(KEY_2)
	_check(world.venue_job_active == "dead_frequency", "original venue side job")
	await press(KEY_G)
	await buy()
	_check(world.bar.stage == Bar.Stage.BUZZED and world.bar_effects.blur.visible, "buzzed")
	await leave()
	await save_reload()
	await enter("afterimage")
	await buy(false, true)
	_check(world.bar.stage == Bar.Stage.DRUNK, "drunk")
	await ticks(8)
	_check(world.player.is_on_floor() and world.player.stamina == 100, "A purchase must not jump")
	await still("drunk")
	world.game_menu.update_setting("bar_blur", false)
	await still("off")
	_check(not world.bar_effects.blur.visible and world.bar.steering(1) < 1, "accessible")
	await buy()
	_check(world.bar.stage == Bar.Stage.VERY_DRUNK, "very drunk")
	world.yaw = 0
	await ticks(4)
	var start_x: float = world.player.global_position.x
	Input.action_press("move_backward")
	await ticks(36)
	Input.action_release("move_backward")
	_check(absf(world.player.global_position.x - start_x) > .025, "impaired footwork")
	await leave()
	await drive()
	world.game_menu.update_setting("bar_blur", true)
	await enter("dock_nine")
	world.bar.rng.seed = 54
	var seen := {}
	for i in 4:
		var start: float = world.day_night.hour
		var before: Dictionary = world._capture_snapshot()
		await buy(true, true)
		_check(world._blacking_out() and not world._save_game(), "transition guard")
		await ticks(95)
		var after: Dictionary = world._capture_snapshot()
		_check(world.bar.stage == Bar.Stage.SOBER and not world.player.input_blocked and not world.interiors.is_inside(), "wake on foot")
		_check(absf(fposmod(world.day_night.hour - start, 24) - Bar.HOURS) < .05, "time advanced once")
		_check(world.venue_job_active == "dead_frequency" and world.cash == before.cash - 14, "job and wallet after wake")
		for key in ["consumables", "progression", "story_mission", "venue_job_active"]:
			_check(before.get(key) == after.get(key), "preserve " + key)
		print("WAKE ", world.bar.last, " ", world.player.global_position, " ", world.notification)
		_check(world.player.is_on_floor() and world.bar.last >= 0 and not seen.has(world.bar.last), "safe distinct wakes")
		seen[world.bar.last] = true
		if i == 0:
			await still("wake")
			await save_reload()
			_check(world.bar.used == 1 << world.bar.last, "wake cycle restored")
			# Nonempty inventory and title fixtures after the severance-funded run.
			world.progression.credit(100 + RoadCars.title_price("street:kestrel_01"))
			_check(world.progression.buy_vehicle("street:kestrel_01"), "title fixture")
			world.consumable_inventory["soda"] = 2
		if i < 3:
			world.day_night.paused = true
			world.day_night.set_hour(21.0)
			world.venue_system.set_hour(21.0)
			await enter("ink_tonic")
			await buy()
			await buy()
	await seated_fallback()
	_check(world.progression.owns_vehicle("street:kestrel_01") and world.consumable_inventory.get("soda") == 2, "property after blackout")
	world._apply_snapshot(legacy)
	_check(world.bar.stage == Bar.Stage.SOBER and world.bar.used == 0, "legacy restore")
	world.bar.restore({"points": .001})
	await ticks(10)
	_check(world.bar.stage == Bar.Stage.SOBER, "gradual recovery")
	if failed:
		quit(1)
		return
	print("BAR CAMPAIGN PASS")
	quit()

func seated_fallback() -> void:
	# Inject a threshold crossing while seated. Sales themselves are indoor-only.
	var car: CharacterBody3D = world.cars[0]
	await place(car.to_global(Vector3(-2.06,.23,.03)))
	await press(KEY_E)
	_check(world.current_car == car, "seated fixture")
	var barriers := []
	for spot in Bar.SPOTS:
		var body := StaticBody3D.new()
		var hit := CollisionShape3D.new()
		hit.shape = BoxShape3D.new()
		body.add_child(hit)
		world.add_child(body)
		body.global_position = spot[1] + Vector3.UP
		barriers.append(body)
	await ticks(3)
	var balance: int = world.cash
	world.bar.points = Bar.LIMIT
	world.bar.stage = Bar.Stage.BLACKOUT
	await ticks(95)
	_check(not car.occupied and world.current_car == null and not world.player.driving, "detached")
	_check(world.player.visible and world.player.collision_layer == 1 and world.player.visual.get_parent() == world.player, "rider")
	_check(world.player.global_position.distance_to(Bar.FALLBACK) < 1.1 and world.cash == balance, "blocked pool reserve")
	for body in barriers:
		body.queue_free()
	print("SEATED RESERVE ", world.player.global_position)

func drive() -> void:
	var car: CharacterBody3D = world.cars[0]
	var start := Vector3(234.6, .78, 40)
	var impaired: Dictionary = world.bar.snapshot()
	var speeds := []
	var turns := []
	for state in [{}, impaired]:
		world.bar.restore(state)
		car.global_position = start
		car.rotation.y = 0
		car.velocity = Vector3.ZERO
		car.speed = 0
		car.set_meta("claimed", true)
		await place(start + Vector3(-2.1, .3, 0))
		await ticks(15)
		await press(KEY_E)
		_check(world.current_car == car, "vehicle entry")
		Input.action_press("drive_accelerate")
		await ticks(30)
		Input.action_press("move_right")
		await ticks(13)
		Input.action_release("drive_accelerate")
		Input.action_release("move_right")
		speeds.append(car.speed)
		turns.append(absf(car.rotation.y))
		print("TURN ", car.rotation.y, " speed ", car.speed, " condition ", car.condition)
		Input.action_press("drive_brake")
		await ticks(60)
		Input.action_release("drive_brake")
		_check(absf(car.speed) < .35 and car.condition == 100, "clean stop")
		await press(KEY_E)
		_check(world.current_car == null, "vehicle exit")
	_check(absf(speeds[0] - speeds[1]) < .02, "matched speeds")
	_check(turns[1] < turns[0] * .85 and turns[1] > 0, "reduced response")
