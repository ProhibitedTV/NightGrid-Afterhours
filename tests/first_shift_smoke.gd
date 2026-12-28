extends SceneTree
## Post-prologue fixture on the actual campaign scene. No disk saves or QA
## currency grants. The opening itself is exercised in menus_gamepad_smoke.
var world

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error("FIRST SHIFT: " + message)
		quit(1)
	return ok

func talk_to_mara() -> bool:
	world.player.global_position = world.venue_system.venue_position("lantern_cup")
	world._use_nearby()
	if not check(world.interiors.active_site_id() == "lantern_cup", "contextual café entry"):
		return false
	world.player.global_position = world.interiors.get_counter_point() + Vector3(0,0,2.2)
	world._use_nearby()
	if not check(world.venue_selected_id == "lantern_cup", "Mara service counter"):
		return false
	world._venue_action(3)
	world._close_venue()
	world.player.global_position = world.interiors.get_exit_point()
	world._use_nearby()
	return check(not world.interiors.is_inside(), "café exit")

func _run() -> void:
	var session := root.get_node("GameSession")
	session.boot_menu_shown = true
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.game_menu.hide_for_game()
	world.day_night.paused = true
	var shops = world.venue_system
	var bank = world.progression
	var initial: int = bank.balance
	world._accept_opening()
	world._accept_opening()
	var grouped := 0
	for site in world.civic_services.get("_entries").values():
		var depth := site.get_node_or_null("FixtureDepth") as MultiMeshInstance3D
		if depth:
			var count := 0
			for part in site.get_children():
				if part is MeshInstance3D and part.mesh is BoxMesh and part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					count += 1
			if not check(count == depth.multimesh.instance_count and depth.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "site-local caster coverage"):
				return
			grouped += count - 1
	if not check(grouped > 0, "no civic casters consolidated"):
		return
	print("CIVIC grouped casters minus batches ", grouped)
	var pickup: Vector3 = shops.venue_position("moon_noodles")
	var handoff: Vector3 = world.civic_services.position_for("freight_control")
	var fit := shops.get_node("moon_noodles/CounterFit") as Node3D
	if not check(bank.balance == initial + 75 and world.mission_position == pickup, "severance and order"):
		return
	if not check(not world.has_node("DeliveryBeacon") and world.get_radar_state().mission_active,
			"map guidance without geometry or a beacon light"):
		return
	for node in [fit, shops.get_node("lantern_cup/CounterFit"), world.civic_services.get_node("freight_control/CounterFit")]:
		if not check(node.get_node("Print").material_override == fit.get_node("Print").material_override and
				node.find_children("*","CollisionObject3D",true,false).is_empty(), "shared print sheet and unchanged collision"):
			return
	shops.set_focus(pickup)
	shops.set_hour(5.)
	world.player.global_position = pickup
	world._use_nearby()
	if not check(not world.carrying and not fit.get_node("Steam").visible and fit.get_node("Shutter").visible,
			"closed kitchen cannot issue meals"):
		return
	shops.set_hour(19.25)
	if not check(fit.get_node("Steam").visible and not fit.get_node("Shutter").visible, "hot kitchen"):
		return
	if not talk_to_mara() or not check(world.story_mission.step == 1, "referral started"):
		return
	world._route_order()
	world.player.global_position = pickup
	world._use_nearby()
	if not check(world.carrying and world.navigation_waypoint == Vector2(handoff.x,handoff.z) and
			bank.balance == initial+75, "unpaid pickup follows the selected order"):
		return
	var save: Dictionary = session.make_snapshot(world._capture_snapshot())
	if not check(session.is_valid_snapshot(save), "mid-order snapshot"):
		return
	world._apply_snapshot(save)
	if not check(world.carrying and world._order_route, "order and routing restored"):
		return
	world.player.global_position = handoff
	world._use_nearby()
	var cafe: Vector3 = shops.venue_position("lantern_cup")
	if not check(not world.carrying and bank.balance == initial+95 and world.story_mission.step == 2 and
			world.navigation_waypoint == Vector2(cafe.x,cafe.z), "paid handoff and return route"):
		return
	if not talk_to_mara() or not talk_to_mara() or not check(bank.balance == initial+195, "one referral"):
		return
	save.erase("order_route")
	world._apply_snapshot(save)
	var custom := Vector2(11.5,43.)
	world.set_navigation_waypoint(custom,false)
	world.player.global_position = handoff
	world._use_nearby()
	if not check(world.navigation_waypoint == custom and not world._order_route, "legacy save and unrelated route"):
		return
	print("FIRST SHIFT PASS")
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	quit(0)
