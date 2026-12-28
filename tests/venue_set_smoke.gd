extends SceneTree
## Use the existing phone, venue frontages, music desk and input bindings.
## No synthesis, audio download or live career slot.
var world
var menu
var ledger
var failed := false
var capture := OS.get_environment("NIGHTGRID_SET_CAPTURE")

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, what: String) -> bool:
	if not ok:
		push_error("VENUE SET: " + what)
		failed = true
	return ok

func _view(label: String) -> void:
	if capture.is_empty():
		return
	for i in 8:
		await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(capture.path_join(label + ".png")) == OK, label)

func _route(action: String, destination: String) -> void:
	var state: Dictionary = ledger.snapshot()
	var cash: int = world.cash
	menu.open_pause()
	menu._choice("phone")
	menu._choice("phone_app_music")
	var key := "phone_route_music_" + action
	var point: Vector3 = world.venue_system.venue_position(destination)
	check(menu.get_buttons().has(key), key)
	menu._choice(key)
	check(not paused and world.navigation_waypoint == Vector2(point.x, point.z), destination)
	check(ledger.snapshot() == state and world.cash == cash, "route cannot pay")
	world._update_hud()
	await _view("route-" + destination)
	world.clear_navigation_waypoint()

func _open() -> bool:
	world._toggle_venue()
	world._venue_action(3)
	if not check(menu.screen == "music_desk", "counter"):
		return false
	menu._choice("music_desk_busk")
	return check(paused and menu.screen == "blue_hour_set" and menu._rhythm.mode == "busking", "loaner")

func _pad(lane: int) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = [JOY_BUTTON_A, JOY_BUTTON_X, JOY_BUTTON_Y][lane]
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame

func _exercise() -> void:
	ledger.set_balance(1000)
	check(ledger.accept_cal_quest() and ledger.collect_cal_gift() and ledger.complete_cal_quest(), "contact")
	for favor in ["venue:midnight_thermos","venue:dead_frequency","venue:glass_invoice","venue:last_shift_recipe"]:
		check(ledger.credit_once(favor, 1), "reputation")
	await _route("contact", "static_room")
	world.venue_job_active = "soundcheck_pass"
	await _route("contact", "blue_hour")
	world.venue_job_active = ""
	await _route("shop", "copper_cup")
	world.venue_system.set_hour(12.0)
	world.player.global_position = world.venue_system.venue_position("copper_cup")
	world.city_details.set_focus(world.player.global_position)
	world.yaw = PI
	await physics_frame
	await physics_frame
	world._snap_camera()
	world._update_hud()
	var cash: int = world.cash
	await _view("frontage")
	if not _open():
		return
	var run = menu._rhythm
	menu._process(run.target_time() - run.elapsed)
	await _pad((int(run.pattern[0]) + 1) % 3)
	check(run.feedback == "WRONG PAD" and run.index == 1 and run.hits == 0, "wrong pad")
	await _view("wrong")
	menu._process(2.0 * run.beat_seconds)
	check(run.feedback == "MISSED", "miss")
	await _view("miss")
	menu._choice("rhythm_cancel")
	check(not paused and world.cash == cash and not menu._rhythm_player.playing and not menu._rhythm_intro.playing, "cancel")
	if not _open():
		return
	run = menu._rhythm
	for lane in run.pattern:
		var index: int = run.index
		menu._process(run.target_time() - run.elapsed)
		var key := "rhythm_pad_%d" % lane
		var hint: String = ["1 / A", "2 / X", "3 / Y"][lane]
		check(menu._rhythm_status.text.contains(hint) and menu.get_buttons()[key].text.contains(hint), "pad prompt")
		if index == 1:
			await _view("strike")
		await _pad(lane)
		if not check(run.hits == index + 1, "bound pad %d" % lane):
			return
	await _view("result")
	check(menu._rhythm_claim.has_focus() and run.passed(), "claim focused")
	menu._choice("rhythm_claim")
	world._on_menu_action("rhythm_claim")
	check(not paused and world.cash == cash + 8 and ledger.street_activity_runs("busking") == 1, "one reward")
	check(world._music_session_site.is_empty() and not menu._rhythm_player.playing and not menu._rhythm_intro.playing, "release")
	world._update_hud()
	await _view("return")

func _run() -> void:
	if not capture.is_empty() and (DisplayServer.get_name() == "headless" or not capture.is_absolute_path() or DirAccess.make_dir_recursive_absolute(capture) != OK):
		quit(1)
		return
	root.get_node("GameSession").boot_menu_shown = true
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	menu = world.game_menu
	menu.hide_for_game()
	world.day_night.paused = true
	world.set_process(false)
	world.set_physics_process(false)
	world.player.set_physics_process(false)
	ledger = world.progression
	await process_frame
	# Drive the same timing owner explicitly while synthetic input and
	# optional native frames are processed independently.
	menu.set_process(false)
	await _exercise()
	menu.hide_for_game()
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	if not failed:
		print("VENUE SET PASS")
	quit(1 if failed else 0)
