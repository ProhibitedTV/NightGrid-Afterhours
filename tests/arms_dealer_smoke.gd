extends SceneTree

const Dealer = preload("res://scripts/arms_dealer.gd")
const Arsenal = preload("res://scripts/arsenal.gd")
const Gear = preload("res://scripts/arcade_equipment.gd")
var world
var player: CharacterBody3D
var failures := 0
var captures := ""

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		push_error("ARMS_DEALER: " + why)

func _key(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	world._unhandled_input(event)

func _capture(label: String, at: Vector3, target: Vector3, fov: float) -> void:
	if captures.is_empty():
		return
	var camera: Camera3D = world.camera
	camera.fov = fov
	camera.global_position = at
	camera.look_at(target)
	for i in 5:
		await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(captures.path_join(label + ".png")) == OK, "capture " + label)

func _run() -> void:
	captures = OS.get_environment("NIGHTGRID_ARMS_CAPTURE")
	if not captures.is_empty() and (DisplayServer.get_name() == "headless" or not captures.is_absolute_path()
			or DirAccess.dir_exists_absolute(captures) or DirAccess.make_dir_recursive_absolute(captures) != OK):
		quit(1)
		return
	var legacy := Arsenal.new()
	legacy.restore({"ammo": {"pulse": 5, "rook": 15}, "reserve": {"arc": 10}})
	_check(legacy.ammo.pulse == 5 and legacy.reserve.arc == 10 and not legacy.equip("rook"), "legacy save")
	legacy.restore({"owned": ["unknown", "breaker", "breaker"], "ammo": {"breaker": 80}})
	_check(legacy.owned == ["breaker"] and legacy.ammo.breaker == 2, "sanitize purchases")
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.game_menu.hide_for_game()
	world.set_process(false)
	world.set_process_input(false)
	player = world.player
	player.set_physics_process(false)
	world.cash = 1200
	world.heat = 0
	for id in Dealer.STORES:
		await _visit(id)
		if failures:
			quit(1)
			return
	var slot := "user://dealer-test-%d.json" % Time.get_ticks_usec()
	var state: Dictionary = world._capture_snapshot()
	_check(world.session.save_snapshot_to(state, slot), "v1 disk write")
	var saved: Dictionary = world.session.read_snapshot_from(slot)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(slot))
	world.weapons.restore({})
	world.cash = 0
	if not saved.is_empty():
		world._apply_snapshot(saved)
	_check(world.cash == state.cash and world.weapons.owned.size() == 2 and world.weapons.equipped == "holstered"
		and world.weapons.ammo == state.weapons.ammo and world.weapons.reserve == state.weapons.reserve, "save and restore")
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	if not failures:
		print("ARMS_DEALER PASS")
	quit(1 if failures else 0)

func _visit(shop: String) -> void:
	var site: Dictionary = Dealer.STORES[shop]
	var id: String = site.feature
	var entry := Dealer.entry(shop)
	world.game_menu.open_journal(world._journal_context())
	var button := world.game_menu.find_child("Menu_arms_" + shop, true, false) as Button
	_check(is_instance_valid(button), "journal button")
	if not is_instance_valid(button):
		return
	button.pressed.emit()
	_check(world.navigation_waypoint == Vector2(entry.x, entry.z), "route to the correct entrance")
	world.game_menu.hide_for_game()
	await process_frame
	var city = world.city_details
	var kit: Arsenal = world.weapons
	city.set_focus(entry)
	player.global_position = entry
	var lot = city.nearby_walk_in(entry)
	_check(lot != null and lot.arms_id == shop and lot.physical_venue_id.is_empty() and lot.home_id.is_empty()
		and lot.clothing_store_id.is_empty(), "unoccupied address " + shop)
	if failures:
		return
	_key(KEY_E)
	for i in 60:
		await physics_frame
	_check(lot.door.is_requested_open() and not world.venue_panel.visible, "street door")
	var path := player.global_transform
	path.origin.y += .15
	_check(not player.test_move(path, Vector3(0,0,5.3)), "clear doorway")
	var counter: Vector3 = lot.to_global(Vector3(-2.08, 1.0, 2.98))
	player.global_position = counter
	for i in 35:
		player.get_node("Visual").update_motion(Vector3.ZERO, true, false, false, false)
		await physics_frame
	player.get_node("Visual").rotation.y = -PI * .5
	world._update_hud()
	_check(lot.safe_dealer_spawn(counter).is_equal_approx(counter) and lot.safe_dealer_spawn(lot.to_global(Vector3(-3.16, 1, 3))).is_equal_approx(lot.to_global(Vector3(0, 1, 3))), "legacy spawn safety")
	city.update_walk_in_light(counter)
	await physics_frame
	_check(lot.has_node("ArmsDealer") and lot.has_node("Rack") and lot.has_node("Counter"), "staff and fixtures")
	_check(player.test_move(player.global_transform, Vector3.LEFT * 1.0), "counter collision")
	_check(not lot.arms_reachable(lot.to_global(Vector3(-2, 4.1, 3))), "upper floor")
	await _capture(shop + "-counter", lot.to_global(Vector3(-.1,1.59,1.29)), lot.to_global(Vector3(-3.4,1.15,2.88)), 43)
	await _capture(shop + "-rack", lot.to_global(Vector3(2.7,1.54,2.45)), lot.to_global(Vector3(4.5,1.49,2.8)), 66)
	if shop == "breakline":
		world.heat = 1
		_key(KEY_E)
		_check(not world.venue_panel.visible, "wanted")
		world.heat = 0
		kit.equip("pulse")
		_key(KEY_E)
		_check(not world.venue_panel.visible, "drawn")
		kit.holster()
		_key(KEY_E)
		world._venue_action(1)
		player.global_position = entry
		world._venue_action(1)
		_check(not world.venue_panel.visible and world.cash == 1200 and not kit.equip(id), "stale checkout")
		player.global_position = counter
		world.cash = 1
		_key(KEY_E)
		world._venue_action(1)
		world._venue_action(1)
		_check(world.cash == 1 and not kit.equip(id), "insufficient cash")
		world._close_venue()
		world.cash = 1200
	var before: int = world.cash
	_key(KEY_E)
	_check(world.venue_panel.visible and world._arms_shop == shop and player.get("input_blocked"), "shared interaction")
	if failures:
		return
	var look: Vector3 = lot.to_global(Vector3(-3.48,1.31,3))
	var eye: Vector3 = lot.to_global(Vector3(-1.18,1.56,2.2))
	await _capture(id, eye, look, 52)
	if shop == "breakline":
		for item in ["pulse", "arc"]:
			_key(KEY_2)
			_check(world._arms_view.showing == item, "cycle stock")
			await _capture(item, eye, look, 52)
		_key(KEY_2)
	_key(KEY_1)
	_check(not kit.equip(id) and world.cash == before, "review without charge")
	_key(KEY_1)
	_check(world.cash == before - site.price and not world.venue_panel.visible and not player.get("input_blocked")
		and not kit.acquire(id), "exactly one purchase")
	if failures:
		return
	_check(world._open_equipment_wheel(), "wheel")
	var wheel = world.equipment_wheel
	var index: int = wheel._ids.find(id)
	_check(index >= 3 and wheel.index_for_direction(wheel._direction(index)) == index, "radial selection")
	wheel.select_index(index)
	if shop == "southline":
		await _capture("wheel", eye, look, 52)
	wheel.confirmed.emit(id)
	_check(kit.equipped == id and kit.discharge(), "equipped shot")
	var visual = player.get_node("Visual")
	Input.action_press("weapon_aim")
	for i in 35:
		visual.update_motion(Vector3.ZERO, true, false, false, false)
		await physics_frame
	_check(visual.current_pose == &"aim" and kit.inventory_text().contains(Arsenal.SPECS[id].name), "aim and inventory")
	var prop: MeshInstance3D = visual.skeleton.get_node("RightHandEquipment/EquippedWeapon/" + id.capitalize())
	var rig: Skeleton3D = visual.skeleton
	var knuckle := prop.to_local(rig.global_transform * rig.get_bone_global_pose(rig.find_bone("RightHandMiddle2")).origin)
	_check(knuckle.distance_to(Vector3(.019, -.035, .016)) < .012, "grip position")
	_check(prop.visible and prop.mesh is ArrayMesh and prop.mesh.get_surface_count() == 1
		and prop.material_override == lot.get_node("Rack").material_override, "authored shared mesh")
	if not captures.is_empty():
		var focus: Vector3 = prop.global_transform * prop.get_aabb().get_center()
		await _capture(id + "-hand", focus + Vector3(-.23,.09,.64), focus, 31)
	Input.action_release("weapon_aim")
	kit.tick(2)
	_check(kit.reload(), "reload")
	kit.tick(3)
	kit.holster()
	visual.set_weapon_pose("holstered", false)
	kit.reserve[id] = int(Arsenal.SPECS[id].reserve_max) - 1
	before = world.cash
	_key(KEY_E)
	_key(KEY_1)
	_key(KEY_1)
	_check(kit.reserve[id] == Arsenal.SPECS[id].reserve_max and world.cash == before - Dealer.REFILL_COST[id], "partial refill")
	_key(KEY_E)
	_key(KEY_1)
	_key(KEY_1)
	_check(world.cash == before - Dealer.REFILL_COST[id], "full reserve")
	world._close_venue()
	print("ARMS_VISIT ", shop, " ", id, " cash ", world.cash)
