extends SceneTree
## Use the real session writer with a disposable slot, including pre-skills v1.
const Circuit = preload("res://scripts/driving_trial.gd")
const Ledger = preload("res://scripts/progression_ledger.gd")
var world
var failed := false
var capture := OS.get_environment("NIGHTGRID_SKILL_CAPTURE")

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error("EARNED SKILLS: " + message)
		failed = true
	return ok

func _driving() -> void:
	var p = world.progression
	p.set_balance(Ledger.MAX_CASH)
	check(not p.settle_taxi(1) and not p.settle_freight(1) and p.driving_rank() == 0, "unpaid")
	p.set_balance(100)
	check(p.settle_taxi(1) and not p.settle_taxi(1) and p.settle_taxi(2) and p.driving_rank() == 1, "taxi")
	check(p.settle_freight(1) and p.driving_rank() == 2, "freight")
	for key in [Circuit.BRICK_RECEIPT, Circuit.RECEIPT]:
		check(p.credit_once(key, 90) and p.driving_rank() == 3, "circuit cap")
	var car = world.cars[0]
	car.set_physics_process(false)
	for driving in [true, false]:
		car.occupied = driving
		car.condition = 100.0
		car._take_collision_wear(20.0)
		check(is_equal_approx(car.condition, 83.0 if driving else 80.0), "driver wear only")
	car.occupied = true
	car.take_arcade_damage(20)
	check(is_equal_approx(car.condition, 60.0), "direct damage unchanged")
	car.condition = 100.0
	car.occupied = false

func _handling() -> void:
	var a = world.weapons
	check(a.equip("pulse") and not a.reload() and a.discharge(), "full magazine")
	a.tick(1.0)
	check(a.reload(), "begin")
	a.holster()
	a.tick(2.0)
	check(a.handling_rank() == 0, "cancel")
	var expected := 0
	for id in ["pulse", "pulse", "arc", "rook", "breaker"]:
		if id in a.RETAIL:
			check(a.acquire(id), "purchase")
		check(a.equip(id), "equip")
		if expected != 0:
			check(a.discharge(), "use")
			a.tick(1.0)
		check(a.reload() and is_equal_approx(a.reload_left, a.spec().reload * (1.0 - .05 * expected)), "delay")
		a.tick(2.0)
		expected = {"pulse": 1, "arc": 2, "rook": 3, "breaker": 3}[id]
		check(a.handling_rank() == expected, "unique practice " + id)
	a.holster()

func _record(label: String) -> void:
	if capture.is_empty():
		return
	for i in 18:
		await process_frame
	var calls: Array[int] = []
	var ms: Array[float] = []
	var start := Time.get_ticks_usec()
	for i in 30:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		ms.append((now - start) / 1000.0)
		start = now
		calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	ms.sort()
	calls.sort()
	print("SKILL QA ", label, " median draws=", calls[15], " median wall ms=", ms[15])
	check(root.get_texture().get_image().save_png(capture.path_join(label + ".png")) == OK, "capture " + label)

func _wardrobe(session: Node) -> void:
	var p = world.progression
	var actor = world.player.get_node("Visual")
	var rig: Skeleton3D = actor.skeleton
	var player: AnimationPlayer = actor.animations
	var shapes: Array = world.player.find_children("*", "CollisionShape3D", true, false)
	var before: int = p.balance
	check(p.buy_outfit("tideline", "USD", true) and p.select_outfit("tideline", true), "outfit")
	check(p.buy_piece("hat_thread_cap", "USD", true) and p.select_piece("hat_thread_cap", true), "accessory")
	check(p.save_look("look_1", true) and before - p.balance == 79, "price and storage")
	var path := "user://tests/skills-%d.json" % OS.get_process_id()
	if not check(session.save_snapshot_to(world._capture_snapshot(), path), "write"):
		return
	var saved: Dictionary = session.read_snapshot_from(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not check(not saved.is_empty(), "read"):
		return
	for bad in [["pulse", "pulse"], ["ghost"], ["holstered"], ["pulse", "arc", "rook", "breaker"], 3]:
		var invalid := saved.duplicate(true)
		invalid.weapons.practiced = bad
		check(not session.is_valid_snapshot(invalid), "malformed practice")
	var old := saved.duplicate(true)
	old.weapons.erase("practiced")
	check(session.is_valid_snapshot(old), "old schema")
	world._apply_snapshot(old)
	check(world.weapons.handling_rank() == 0 and p.driving_rank() == 3, "legacy")
	check(p.select_outfit("dispatch", true) and p.clear_piece("hat", true), "change")
	actor.set_look(p.outfit_id, p.clothing_slots)
	world._apply_snapshot(saved)
	check(world.weapons.handling_rank() == 3 and p.driving_rank() == 3, "ranks restored")
	check(p.outfit_id == "tideline" and p.clothing_slots.get("hat") == "hat_thread_cap" and p.equip_look("look_1", true), "look restored")
	check(actor.skeleton == rig and actor.animations == player and player.has_animation("drive_car"), "same rig and poses")
	check(shapes.size() > 0 and shapes == world.player.find_children("*", "CollisionShape3D", true, false), "same collision")
	check(actor.get("_accessories").get("hat_thread_cap") != null, "fitted")
	if not capture.is_empty():
		# Compare both looks after restore, with the same streaming state and camera.
		world.player.set_physics_process(false)
		world.get_node("HUD").hide()
		var camera: Camera3D = world.camera
		var pos: Vector3 = world.player.global_position
		camera.global_position = pos + Vector3(1.1, 1.4, 2.4)
		camera.look_at(pos + Vector3.UP * .92)
		check(actor.set_look("dispatch", {}), "starter preview")
		await _record("dispatch")
		check(actor.set_look(p.outfit_id, p.clothing_slots), "saved preview")
		await _record("tideline")
		world.get_node("HUD").show()

func _inventory() -> void:
	var menu = world.game_menu
	menu.open_pause()
	await process_frame
	var inventory: Button = menu.get_buttons().get("inventory")
	if not check(is_instance_valid(inventory), "inventory button"):
		return
	inventory.grab_focus()
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await process_frame
	if not check(menu.screen == "inventory", "gamepad accept"):
		return
	var waypoint: Button = menu.get_buttons().get("save_waypoint")
	if check(is_instance_valid(waypoint), "inventory navigation"):
		waypoint.grab_focus()
		await process_frame
		var scroll: Node = waypoint
		while scroll != null and not scroll is ScrollContainer:
			scroll = scroll.get_parent()
		if scroll != null:
			scroll.ensure_control_visible(waypoint)
		check(waypoint.has_focus(), "focus")
		await _record("inventory")
	menu.hide_for_game()

func _run() -> void:
	if not capture.is_empty() and (DisplayServer.get_name() == "headless" or not capture.is_absolute_path() or DirAccess.make_dir_recursive_absolute(capture) != OK):
		quit(1)
		return
	var session = root.get_node("GameSession")
	session.boot_menu_shown = true
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.game_menu.hide_for_game()
	world.day_night.paused = true
	world.set_physics_process(false)
	world.set_process(false)
	await process_frame
	var invalid: Dictionary = session.make_snapshot(world._capture_snapshot())
	invalid.weapons.practiced = ["rook"]
	check(not session.is_valid_snapshot(invalid), "unowned")
	_driving()
	_handling()
	await _wardrobe(session)
	await _inventory()
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	if not failed:
		print("EARNED SKILLS PASS")
	quit(1 if failed else 0)
