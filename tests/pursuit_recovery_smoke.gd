extends SceneTree
## Own the stock vehicle, drive under an active search, then force a health
## loss and verify the clinic, impound and release through real scene owners.
const Home = preload("res://scripts/starter_home.gd")
const Garage = preload("res://scripts/starter_garage.gd")
const Catalog = preload("res://scripts/road_car_catalog.gd")
const Wanted = preload("res://scripts/wanted_system.gd")
var world
var session
var errors := 0
var capture := ""

func _initialize() -> void:
	call_deferred("_run")

func verify(ok: bool,what: String) -> void:
	if not ok:
		errors+=1
		push_error("RECOVERY: "+what)

func still(name: String) -> void:
	if capture.is_empty():
		return
	for i in 4:
		await RenderingServer.frame_post_draw
	verify(root.get_texture().get_image().save_png(capture.path_join(name+".png"))==OK,"capture")

func roundtrip(label: String) -> Dictionary:
	var path := "user://tests/%s-%d.json"%[label,OS.get_process_id()]
	if not session.save_snapshot_to(world._capture_snapshot(),path):
		push_error("Could not write "+label)
		quit(1)
		return {}
	var record: Dictionary=session.read_snapshot_from(path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	return record

func _run() -> void:
	capture=OS.get_environment("NIGHTGRID_PURSUIT_CAPTURE")
	if not capture.is_empty() and (DisplayServer.get_name()=="headless" or not capture.is_absolute_path() or DirAccess.make_dir_recursive_absolute(capture)!=OK):
		quit(1)
		return
	session=root.get_node("GameSession")
	session.boot_menu_shown=true
	world=load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.game_menu.hide_for_game()
	var ledger=world.progression
	var id: String=Garage.IDS[0]
	var car: CharacterBody3D=world._garage_vehicle(id)
	ledger.credit_once(Home.ACCESS_RECEIPT,100)
	world.story_mission.restore({"version":1,"id":Home.ACCESS_RECEIPT,"status":"complete","step":3})
	world.cash=Home.move_in_price()+Catalog.title_price(id)+192
	verify(ledger.activate_home_tenancy() and ledger.grant_starter_vehicle() and world.cash==192,"legal title fixture")
	var before := roundtrip("safe")
	var start := Vector3(78,.85,-110.75)
	world.city_details.set_focus(start)
	car.global_position=start
	car.rotation.y=-PI*.5
	world.player.global_position=start+Vector3.BACK*2.6
	world._toggle_car()
	if world.current_car!=car:
		push_error("No driver")
		quit(1)
		return
	world.yaw=-PI*.5
	world.pitch=.20
	world._snap_camera()
	var camera: Camera3D=world.camera
	var visible_point := camera.global_position-camera.global_basis.z*35.
	verify(world._launch_in_view(visible_point) and not world._launch_in_view(camera.global_position+camera.global_basis.z*10.),"launch visibility")
	world._report_incident("THEFT",car.global_position,true)
	var first: float=world.heat
	world._report_incident("SHOT",car.global_position,true)
	verify(world.heat>first and world.heat<=Wanted.MAX_HEAT,"escalation")
	world._spawn_police()
	if not world.officers.is_empty():
		verify(not world._launch_in_view(world.officers[0].global_position),"offscreen dispatch")
	var wanted := roundtrip("wanted")
	verify(wanted.heat>0 and wanted.wanted_last_known.size()==3,"wanted saved")
	if not capture.is_empty():
		world.frame_time_recorder.begin_capture(world.city_details.get_streaming_stats().loads)
	var trace: Array=[]
	var peak := 0
	Input.action_press("drive_accelerate")
	for tick in 156:
		await physics_frame
		peak=maxi(peak,world.officers.size())
		if tick%6==0:
			trace.append([tick,car.global_position.x,car.global_position.z,car.speed_kph(),world.heat,world.officers.size(),world.returning_units.size()])
	Input.action_release("drive_accelerate")
	verify(peak>0 and peak<=5 and car.global_position.distance_to(start)>1.,"live search and drive")
	if not capture.is_empty():
		world.frame_time_recorder.end_capture()
		verify(not world.frame_time_recorder.export_csv(capture.path_join("frames.csv")).is_empty(),"frame report")
		var log:=FileAccess.open(capture.path_join("search.json"),FileAccess.WRITE)
		log.store_string(JSON.stringify({"columns":["tick","x","z","km_h","heat","active","returning"],"rows":trace}))
		log.close()
	await still("search")
	print("PURSUIT distance=",car.global_position.distance_to(start)," peak_units=",peak," heat=",world.heat)
	world.health=0.
	await physics_frame
	await physics_frame
	var clinic: Vector3=world.civic_services.position_for("tide_clinic")
	verify(world.player.global_position.distance_to(clinic)<3. and world.health==100. and world.current_car==null and world.player.visible and not world.player.driving,"clinic return")
	verify(world.heat==0 and world.dispatch.active.is_empty() and world.officers.is_empty() and world.returning_units.is_empty(),"search retired")
	verify(world.cash==92 and ledger.is_impounded(id) and not ledger.sell_vehicle(id,100.) and not ledger.impound_vehicle(id),"single hold, no sale")
	verify(world.camera.global_position.z < world.player.global_position.z and world.camera.global_position.distance_to(world._camera_focus())>.9,"recovery camera on street side")
	await still("clinic")
	var held:=roundtrip("held")
	var malformed:=held.duplicate(true)
	malformed.occupied_car=0
	verify(not session.is_valid_snapshot(malformed),"held vehicle occupied")
	for invalid in [[id,id],[Garage.IDS[1]],[55],true]:
		malformed=held.duplicate(true)
		malformed.progression.impounded=invalid
		verify(not session.is_valid_snapshot(malformed),"invalid hold")
	var old:=before.duplicate(true)
	old.progression.erase("impounded")
	verify(session.is_valid_snapshot(old),"prior version")
	world._apply_snapshot(old)
	verify(not ledger.is_impounded(id),"no cross-slot leak")
	world._apply_snapshot(wanted)
	verify(world.heat>0 and not world.dispatch.active.is_empty() and world.officers.is_empty() and world.current_car==car,"wanted restored without stale units")
	world.health=0.
	world._respawn()
	world._apply_snapshot(held)
	car=world._garage_vehicle(id)
	verify(ledger.is_impounded(id) and world.cash==92 and world.heat==0,"hold restored")
	world.player.global_position=car.global_position+Vector3.BACK*2.
	world._toggle_car()
	verify(world.current_car==null and world.notification.contains("Impounded"),"entry refused")
	world.city_details.set_focus(Garage.entry())
	var garage: Node3D=world.city_details.starter_garage(Garage.entry())
	world.player.global_position=garage.desk_point()
	world._use_nearby()
	for i in 4:
		await process_frame
	verify(world.venue_panel.visible and world._garage_panel,"desk open across frames")
	world._venue_action(1)
	for i in 4:
		await process_frame
	verify(world.venue_label.text.contains("impounded"),"release quote")
	await still("release")
	world.cash=74
	world._venue_action(3)
	verify(world.cash==74 and ledger.is_impounded(id),"insufficient funds")
	world.cash=92
	var blocker: CharacterBody3D=world.cars[1]
	blocker.set_physics_process(false)
	var original:=blocker.global_position
	blocker.global_position=garage.bay_point(0)+Vector3.UP
	verify(garage.parked_at(blocker.global_position,0),"second car in bay")
	world._update_venue_panel()
	world._venue_action(1)
	world._venue_action(3)
	verify(world.cash==92 and ledger.is_impounded(id) and world.notification.contains("blocked"),"blocked bay: "+str([world.cash,world.notification,world.venue_service_button.text,world.venue_panel.visible,world._garage_quote_bay,car.speed]))
	blocker.global_position=original
	blocker.set_physics_process(true)
	await physics_frame
	await physics_frame
	world._venue_action(1)
	world._venue_action(3)
	world._venue_action(3)
	verify(world.cash==17 and not ledger.is_impounded(id) and garage.parked_at(car.global_position,0),"same car, single recovery charge")
	world._close_venue()
	world.player.global_position=car.global_position+Vector3.RIGHT*2.
	world._toggle_car()
	verify(world.current_car==car,"usable after release")
	world.health=0.
	world._respawn()
	verify(world.cash==0 and not ledger.is_impounded(id),"no debt and no hold outside pursuit")
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	print("PURSUIT RECOVERY ","PASS" if errors==0 else "FAIL")
	quit(0 if errors==0 else 1)
