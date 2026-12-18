extends SceneTree
## Staged approach and battery fixtures only in the isolated replay profile.
const Home=preload("res://scripts/starter_home.gd")
var world
var car
var ev
var clock
func _initialize() -> void:
	call_deferred("_run")

func check(value: bool,why: String) -> bool:
	if not value:
		push_error("EV FAIL "+why)
		quit(1)
	return value

func ticks(count: int) -> void:
	for tick in count:
		await physics_frame

func press(key: Key,pad: int=-1) -> void:
	for down in [true,false]:
		if pad<0:
			var event:=InputEventKey.new()
			event.keycode=key
			event.physical_keycode=key
			event.pressed=down
			Input.parse_input_event(event)
		else:
			var joy:=InputEventJoypadButton.new()
			joy.button_index=pad as JoyButton
			joy.pressed=down
			Input.parse_input_event(joy)
		await process_frame
		await process_frame

func sightlines() -> bool:
	# Test the actual current camera through the loaded scene in each plaza.
	var camera: Camera3D=world.get_viewport().get_camera_3d()
	var site=ev.bay
	var physics: PhysicsDirectSpaceState3D=world.get_world_3d().direct_space_state
	var cabinet: Vector3=site.position+Vector3(2.65,1.84,0.)
	var hit:=physics.intersect_ray(PhysicsRayQueryParameters3D.create(camera.global_position,cabinet,1))
	var target:=physics.intersect_ray(PhysicsRayQueryParameters3D.create(camera.global_position,car.position,1))
	print("EV sight ",site.name," console ",hit.get("position")," vehicle ",target.get("position"))
	return check(camera==ev._shot and site.is_ancestor_of(hit.collider) and target.collider==car and camera.is_position_in_frustum(cabinet) and camera.is_position_in_frustum(car.position),"camera sightlines")

func drive(site) -> bool:
	var road: Vector3=site.position+Vector3(0,.8,-17)
	world.city_details.set_focus(road)
	car.global_position=road
	car.rotation.y=PI
	world.player.global_position=road+Vector3(2,.35,0)
	world.player.velocity=Vector3.ZERO
	await ticks(25)
	print("at road ",car.position," ",world.player.position," ",car.get_meta("vehicle_id"))
	await press(KEY_E)
	await ticks(35)
	if not check(world.current_car==car,"enter "+world.notification): return false
	car.charge=0.
	Input.action_press("drive_accelerate")
	await ticks(8)
	Input.action_release("drive_accelerate")
	if not check(car.speed==0. and world.hud_drive_energy.visible and world.hud_drive_energy.text.contains("LOW"),"empty stopped and warned"):return false
	await press(KEY_J)
	if not check(is_equal_approx(car.charge*car.ev_miles,2.),"reserve"): return false
	await press(KEY_J)
	if not check(world.navigation_waypoint==site.SITES[site.site],"nearest"): return false
	car.charge=.25
	var start: Vector3=car.position
	var target_speed:=7. if car==world.cars[0] else 4.
	for i in 365:
		if car.position.z>=site.position.z-.4:
			break
		if car.speed<target_speed:Input.action_press("drive_accelerate")
		else:Input.action_release("drive_accelerate")
		if i%60==0:print("approach ",car.position," ",car.speed)
		if i==125 and not check(ev.reason(car,site).begins_with("Stop"),"moving"):return false
		await physics_frame
	Input.action_release("drive_accelerate")
	Input.action_press("drive_brake")
	await ticks(42)
	Input.action_release("drive_brake")
	var metres: float=(.25-car.charge)*car.ev_miles*1609.344
	print("stop ",car.position," speed ",car.speed," delta ",metres," reason ",ev.reason(car,site)," ",world.heat)
	if not check(metres>15. and absf(metres-car.position.distance_to(start))<.25,"metering"):return false
	return check(ev.reason(car,site)=="","eligible")

func _run() -> void:
	if not check(OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/ev-cycle/"),"isolated APPDATA required"):return
	var session=root.get_node("GameSession")
	var restore: bool="--reload" in OS.get_cmdline_user_args()
	if restore:session.prepare_load()
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	while current_scene==null or not current_scene.has_node("GameMenus"):
		await process_frame
	world=current_scene
	car=world.cars[0]
	ev=world.charging
	clock=world.day_night
	if world.game_menu.is_open():world.game_menu.hide_for_game()
	await ticks(40)
	print("EV fleet ",ev.snapshot())
	if restore:
		if not check(car.charge==1. and is_equal_approx(world.cars[1].charge,.35) and is_equal_approx(world.city_fleet["kite_rs"].charge,.67) and clock.day_index==5,"fresh process"):return
		print("EV RESTORE PASS")
		quit()
		return
	var legacy: Dictionary=session.make_snapshot(world._capture_snapshot())
	legacy.erase("ev_charges")
	if not check(session.is_valid_snapshot(legacy) and ev.snapshot().size()==19,"legacy"):return
	legacy.ev_charges={"fake":.4}
	if not check(not session.is_valid_snapshot(legacy),"invalid id"):return
	for bad in [1.1,-.1,NAN,"100",false]:
		legacy.ev_charges={car.get_meta("vehicle_id"):bad}
		if not check(not session.is_valid_snapshot(legacy),"invalid level"):return
	for vehicle in world._drivable:
		if not check(vehicle.ev_miles>=250 and vehicle.ev_miles<=300 and vehicle.charge==1.,"range"):return
	clock.paused=true
	clock.day_index=4
	clock.set_hour(20.5)
	if not check(ev.time_added(.75)==120 and ev.time_added(.9999)==0 and ev.time_added(0.)==480,"curve"):return
	for site in ev.stations:
		var pos: Vector2=site.SITES[site.site]
		if not check(pos in world.get_map_state().chargers and world.set_navigation_waypoint(pos+Vector2.ONE)==pos and world.navigation_text().contains("Relay"),"map"):return
		if not check(ev.reason(car,site).begins_with("Enter"),"on foot"):return
	if not await drive(ev.stations[0]):return
	var bay=ev.stations[0]
	var other=world.cars[1]
	var parked: Transform3D=other.global_transform
	other.global_position=car.position+Vector3(0,.12,5.4)
	await ticks(5)
	await press(KEY_J)
	if not check(not paused and ev.reason(car,bay).begins_with("Bay occupied"),"occupied "+ev.reason(car,bay)):return
	other.global_transform=parked
	await ticks(4)
	car.rotation.y+=.3
	if not check(ev.reason(car,bay).begins_with("Center"),"alignment"):return
	car.rotation.y=PI
	world.venue_job_active="soundcheck_pass"
	if not check(ev.reason(car,bay).begins_with("Clear"),"job lock"):return
	world.venue_job_active=""
	world.heat=1.
	if not check(ev.reason(car,bay).begins_with("Clear"),"heat lock"):return
	world.heat=0.
	await ticks(3)
	car.charge=.75
	await press(KEY_J)
	await press(KEY_ENTER)
	if not check(paused and ev.minutes==120,"third battery"):return
	clock.paused=false
	for tick in 15:await process_frame
	if not check(clock.hour==20.5 and not world._save_game(),"no partial save or clock drift"):return
	clock.paused=true
	var baseline: Dictionary=ev.snapshot()
	ev.restore(baseline)
	await ticks(5)
	if not check(not paused and not ev.active() and car.charge==.75 and clock.hour==20.5 and clock.day_index==4,"interrupt"):return
	print("EV GUARDS PASS")
	car.charge=.25
	var original: Transform3D=car.global_transform
	var camera=world.get_viewport().get_camera_3d()
	await press(KEY_J)
	print("quote ",ev._detail.text)
	if not check(paused and ev.minutes==360 and not world.save_availability().allowed,"quote"):return
	await press(KEY_ESCAPE,JOY_BUTTON_B)
	if not check(not paused and car.charge==.25 and clock.hour==20.5,"cancel"):return
	if not check(world.road_restrictions.add(Vector2i.ZERO,Vector2i.RIGHT,"qa","event",120),"closure fixture"):return
	await press(KEY_J,JOY_BUTTON_RIGHT_STICK)
	await press(KEY_ENTER,JOY_BUTTON_A)
	print("shot ",ev.phase," ",ev.elapsed)
	if not check(ev.phase==ev.Phase.LAPSE and ev._shot.current,"shot"):return
	if not sightlines():return
	await press(KEY_ESCAPE)
	var hold: float=ev.elapsed
	for tick in 15:await process_frame
	if not check(world.game_menu.is_open() and paused and ev.elapsed==hold and clock.hour==20.5 and car.charge==.25,"pause"):return
	await press(KEY_ESCAPE)
	if not check(paused and not world.game_menu.is_open(),"modal resume"):return
	await press(KEY_ENTER)
	ev._close(true)
	print("settled ",clock.hour," day ",clock.day_index," ",car.charge," ",car.position)
	if not check(not paused and not ev.active() and camera.current and world.current_car==car and car.global_transform.is_equal_approx(original) and car.charge==1. and clock.day_index==5 and clock.hour==2.5 and not world.road_restrictions.is_closed(Vector2i.ZERO,Vector2i.RIGHT),"settle once"):return
	await press(KEY_J)
	if not check(not paused and clock.hour==2.5,"full refusal"):return
	await press(KEY_E)
	await ticks(40)
	if not check(world.current_car==null,"exit"):return
	car=world.city_fleet["kite_rs"]
	if not await drive(ev.stations[1]):return
	await press(KEY_V)
	if not check(world._cinder_cockpit and world._driver_view_station!=null,"driver view"):return
	if not check(not world.venue_system.is_open("copper_cup"),"closed cafe"):return
	car.charge=0.
	await press(KEY_J)
	await press(KEY_ENTER)
	if not check(ev.minutes==480 and ev.phase==ev.Phase.LAPSE,"cap"):return
	if not sightlines():return
	var lamp: float=ev.bay.lamps[0].light_energy
	var shot: Vector3=ev._shot.global_position
	var sun: Vector3=clock._sun.rotation_degrees
	for tick in 215:await process_frame
	print("EV dawn ",ev._detail.text," lamps ",lamp," -> ",ev.bay.lamps[0].light_energy)
	if not check(ev._shot.global_position==shot and not world.get_node("HUD").visible and clock._sun.rotation_degrees!=sun and ev.bay.lamps[0].light_energy<lamp and clock.hour==2.5 and car.charge==0.,"preview"):return
	for tick in 95:await process_frame
	if not check(world.venue_system.is_open("copper_cup") and world.get_node("HUD").visible and world._driver_view_station.first_person and camera.current,"reopen and restore"):return
	if not check(not paused and clock.hour==10.5 and car.charge==1. and clock.day_index==5,"natural finish"):return
	var stopped: Vector3=car.position
	Input.action_press("drive_reverse")
	await ticks(32)
	Input.action_release("drive_reverse")
	Input.action_press("drive_brake")
	await ticks(36)
	Input.action_release("drive_brake")
	if not check(car.charge<1. and car.position.distance_to(stopped)>.25 and absf(car.speed)<.08,"resume and reverse"):return
	await press(KEY_E)
	await ticks(40)
	if not check(world.current_car==null,"second exit"):return
	world.cars[1].charge=.35
	world.city_fleet["kite_rs"].charge=.67
	world.city_details.set_focus(Home.entry())
	world.player.global_position=Home.entry()
	world.player.velocity=Vector3.ZERO
	await ticks(10)
	if not check(world._save_game(),"hotel save "+str(world.save_availability())):return
	print("EV CAMPAIGN PASS")
	quit()
