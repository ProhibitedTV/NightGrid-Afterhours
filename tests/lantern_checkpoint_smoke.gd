extends "res://tests/first_shift_smoke.gd"
## Cross the real threshold in both directions. Only travel between addresses
## and between furniture stations is shortened for this test.
const Home = preload("res://scripts/starter_home.gd")
var capture := ""
var player: CharacterBody3D
var city: Node3D

func walk(direction: float) -> void:
	for i in 60:
		player.velocity = Vector3(0,0,direction*5)
		player.move_and_slide()
		await physics_frame
	player.velocity = Vector3.ZERO

func view_room(home: Node3D,hour: float,filename: String) -> bool:
	world.day_night.set_hour(hour)
	player.global_position = home.to_global(Vector3(.1,1.15,7.8))
	world.yaw = PI
	world.pitch = .18
	world._snap_camera()
	if not check(home.contains(world.camera.global_position) and world.camera.global_position.distance_to(world._camera_focus())>.8,"indoor camera clearance"):
		return false
	if not capture.is_empty():
		for i in 8:
			await RenderingServer.frame_post_draw
		return check(root.get_texture().get_image().save_png(capture.path_join(filename+".png"))==OK,"capture")
	return true

func _run() -> void:
	capture = OS.get_environment("NIGHTGRID_LANTERN_CAPTURE")
	if not capture.is_empty() and (DisplayServer.get_name()=="headless" or not capture.is_absolute_path() or DirAccess.make_dir_recursive_absolute(capture)!=OK):
		quit(1)
		return
	var session := root.get_node("GameSession")
	session.boot_menu_shown = true
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.game_menu.hide_for_game()
	world.day_night.paused = true
	world.day_night.set_hour(14.)
	world.civic_services.set_hour(14.)
	world.venue_system.set_hour(14.)
	world._accept_opening()
	if not talk_to_mara():
		return
	world.player.global_position = world.venue_system.venue_position("moon_noodles")
	world._use_nearby()
	world.player.global_position = world.civic_services.position_for("freight_control")
	world._use_nearby()
	if not talk_to_mara():
		return
	# The referral alone pays $195 including severance. Earn the rest of
	# the $296 deposit on the certified route without a cash fixture.
	for pair in [["","start"],["freight_control","collect"],["harbor_library","read"],["","community"],["union_supply","accept"],["dock_watch","verify"],["power_annex","stamp"],["dock_watch","pickup"],["union_supply","deliver"]]:
		world.game_menu.hide_for_game()
		if pair[0]!="":
			world.player.global_position = world.civic_services.position_for(pair[0])
		world.game_menu.open_journal(world._journal_context())
		world._on_menu_action("payroll_"+world.payroll.step+"_"+pair[1])
	world.game_menu.hide_for_game()
	if not check(world.payroll.step=="complete" and world.cash>=Home.move_in_price(),"earn deposit from Wrong Package and Loose Ends"):
		return
	city = world.city_details
	player = world.player
	player.set_physics_process(false)
	player.global_position = Home.entry()
	city.set_focus(Home.entry())
	var home: Node3D = city.nearby_walk_in(Home.entry())
	var balance: int = world.cash
	world._toggle_interior()
	for i in 4:
		await process_frame
	if not check(world.venue_panel.visible and world._tenancy_panel,"rental confirmation survives input frames"):
		return
	world._venue_action(3)
	if not check(world.progression.owns_home() and world.cash==balance-Home.move_in_price(),"rent from real referral earnings"):
		return
	world._toggle_interior()
	if not check(world.world_audio.get("_last_event")=="DOOR","entry cue"):
		return
	for i in 52:
		await physics_frame
	if not check(home.door.openness()>.95,"open threshold"):
		return
	await walk(1.)
	if not check(home.contains(player.global_position) and not world.interiors.is_inside() and world.world_audio.get("_indoors"),"continuous entry and room mix"):
		return
	player.global_position = home.home_action_point("rest")
	if not check(player.test_move(player.global_transform,Vector3(0,0,2)),"solid bed"):
		return
	world.health = 43.
	world._toggle_interaction()
	if not check(world.health==100.,"rest at bed"):
		return
	player.global_position = home.home_action_point("storage")
	world.ration_packs = 3
	world._toggle_interaction()
	for i in 4:
		await process_frame
	if not check(world.venue_panel.visible and world._home_panel,"storage stays available"):
		return
	world._venue_action(1)
	world._close_venue()
	player.global_position=home.home_action_point("exchange")
	world._toggle_interaction()
	for i in 4:
		await process_frame
	if not check(world.venue_panel.visible and world._exchange_panel,"exchange stays available"):
		return
	player.global_position=home.home_action_point("rest")
	for i in 2:
		await process_frame
	if not check(not world.venue_panel.visible and not world.player.input_blocked,"release controls out of reach"):
		return
	if not await view_room(home,14.,"day") or not await view_room(home,23.,"night"):
		return
	player.global_position = home.home_action_point("save")
	if not check(world.save_availability().allowed,"desk save"):
		return
	var path := "user://tests/lantern-%d.json"%OS.get_process_id()
	if not check(session.save_snapshot_to(world._capture_snapshot(),path),"disk save"):
		return
	var saved: Dictionary = session.read_snapshot_from(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not check(saved.get("home_door_open")==true,"door persisted"):
		return
	var bad := saved.duplicate(true)
	bad.home_door_open=1
	if not check(not session.is_valid_snapshot(bad),"reject wrong door type"):
		return
	var previous_id := home.get_instance_id()
	var original_count := home.find_children("*","CollisionShape3D",true,false).size()
	var fleet: int = world.cars.size()
	# Let the population owner release out-of-view parcel reservations
	# before freezing the fixture. Never invalidate a live pedestrian lease.
	player.global_position=Vector3(203,1.15,203)
	city.set_focus(player.global_position)
	world._snap_camera()
	for i in 180:
		await physics_frame
		if city.nearby_walk_in(Home.entry())==null:
			break
		if i%15==14:
			city.set_focus(player.global_position)
	world.set_process(false)
	world.set_physics_process(false)
	await process_frame
	if not check(city.nearby_walk_in(Home.entry())==null,"home streamed out"):
		return
	world._apply_snapshot(saved)
	await physics_frame
	home = city.nearby_walk_in(Home.entry())
	if not check(is_instance_valid(home) and home.get_instance_id()!=previous_id and home.door.is_requested_open() and home.home_action(player.global_position)=="save","new parcel at desk, door open"):
		return
	world._apply_snapshot(saved)
	if not check(world.cars.size()==fleet and home.find_children("*","CollisionShape3D",true,false).size()==original_count and world.ration_packs==2 and world.progression.home_supplies==1 and world.cash==balance-Home.move_in_price(),"no duplication on repeat load"):
		return
	var old := saved.duplicate(true)
	old.erase("home_door_open")
	world._apply_snapshot(old)
	if not check(session.is_valid_snapshot(old) and not home.door.is_requested_open(),"legacy door default"):
		return
	world._apply_snapshot(saved)
	player.global_position = home.to_global(Vector3(0,1.15,2.5))
	await physics_frame
	await walk(-1.)
	if not check(home.to_local(player.global_position).z < -1.0,"walk back to street"):
		return
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	print("LANTERN CHECKPOINT PASS")
	quit(0)
