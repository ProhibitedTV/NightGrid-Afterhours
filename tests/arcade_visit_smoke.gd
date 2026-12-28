extends SceneTree
## Exercise the world owner, including close and reopen in the same frame.
## Optional native evidence uses the normal F8 and F10 paths in an isolated profile.
const Scores = preload("res://scripts/arcade_scores.gd")
var world
var failures := 0
var rendered := false

func _initialize() -> void:
	call_deferred("_visit")

func verify(condition: bool,label: String) -> void:
	if not condition:
		failures+=1
		push_error("ARCADE VISIT: "+label)

func trace() -> void:
	var event := InputEventKey.new()
	event.keycode=KEY_F8
	event.physical_keycode=KEY_F8
	event.pressed=true
	verify(world._handle_playtest_diagnostic(event),"F8")

func open_game(id: String) -> bool:
	var cabinet: Node3D = world.interiors.arcade_cabinet_node(id)
	if not is_instance_valid(cabinet):
		return false
	world.player.global_position=cabinet.to_global(Vector3(0,1.1,1.0))
	world._toggle_interaction()
	return is_instance_valid(world._arcade_layer) and paused and world._arcade_layer.get_child_count()==1 and world._arcade_layer.get_child(0).locked_cabinet==id

func _visit() -> void:
	rendered=DisplayServer.get_name()!="headless" and OS.get_cmdline_user_args().has("--arcade-capture")
	var session := root.get_node("GameSession")
	session.boot_menu_shown = true
	world=load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.game_menu.hide_for_game()
	world.day_night.paused=true
	world.day_night.set_hour(19.)
	world.venue_system.set_hour(19.)
	var balance: int=world.cash
	var entrance: Vector3=world.venue_system.venue_position("insert_coin")
	world.city_details.set_focus(entrance)
	world.player.global_position=entrance
	world.player.set_physics_process(false)
	world._toggle_interior()
	if world.interiors.active_site_id()!="insert_coin":
		push_error("Arcade did not open")
		quit(1)
		return
	world.yaw=0.
	world.pitch=.22
	world._snap_camera()
	var atlas := world.find_child("CascadiaAtlas",true,false) as Control
	if is_instance_valid(atlas):
		atlas.refresh()
		verify(atlas.marker==atlas.project(entrance) and world.assembly_area=="","regional street address")
	if rendered:
		for i in 16:
			await RenderingServer.frame_post_draw
		trace()
		for i in 150:
			await RenderingServer.frame_post_draw
		trace()
		verify(world.frame_time_recorder.captured_frames()>=100 and world.notification.contains("saved"),"trace export")
		await world._capture_playtest_frame()
		verify(world.notification.contains("F10 screenshot"),"frame evidence")
	world.player.global_position=world.interiors.get_counter_point()+Vector3(0,0,2.)
	world._toggle_interaction()
	verify(world.notification.begins_with("ROOK:"),"repair desk dialogue")
	var snapshot: Dictionary=session.make_snapshot(world._capture_snapshot())
	verify(session.is_valid_snapshot(snapshot),"arcade save")
	var previous
	for id in Scores.MASTERY:
		if not open_game(id):
			push_error("Cabinet unavailable "+str(id))
			quit(1)
			return
		var screen=world._arcade_layer.get_child(0)
		if is_instance_valid(previous):
			previous.score_recorded.emit(previous.locked_cabinet,500)
			previous.exit_requested.emit()
			verify(paused and world._arcade_layer.get_child(0)==screen and world._arcade_best.is_empty(),"stale modal")
		verify(not world._open_arcade(id),"single active screen")
		if rendered and id=="grand_delay":
			await world._capture_playtest_frame()
			verify(world.notification.contains("F10 screenshot"),"CRT evidence")
		screen._start_round()
		verify(screen.state=="play","start "+str(id))
		screen.exit_requested.emit()
		verify(not paused and not screen.is_processing() and not world.player.input_blocked and not world._arcade_layer,"close "+str(id))
		previous=screen
	verify(world.cash==balance and world._arcade_best.is_empty(),"free abandoned practice")
	await process_frame
	verify(not is_instance_valid(previous),"screens released")
	if not open_game("patch_day"):
		quit(1)
		return
	var loaded_screen = world._arcade_layer.get_child(0)
	loaded_screen._start_round()
	world._apply_snapshot(snapshot)
	verify(not paused and not loaded_screen.is_processing() and not world.player.input_blocked,"load during play")
	world.player.global_position=world.interiors.get_exit_point()
	world._toggle_interior()
	verify(not world.interiors.is_inside() and world.player.global_position.distance_to(entrance)<.2,"street return")
	world._apply_snapshot(snapshot)
	if not open_game("neon_rebound"):
		quit(1)
		return
	world.queue_free()
	await process_frame
	verify(not paused and not is_instance_valid(world),"world teardown releases modal pause")
	print("ARCADE VISIT ","PASS" if failures==0 else "FAIL")
	quit(0 if failures==0 else 1)
