extends "res://tests/first_shift_smoke.gd"
## Production scene. Shorten travel between venues and supply fixed 60 Hz
## position samples to the race owner. See the driveway QA for stock controls.
const Trial = preload("res://scripts/driving_trial.gd")
const Bank = preload("res://scripts/progression_ledger.gd")
var capture := ""
var session
var failures := 0
var samples: Array[float] = []
var previous_frame := 0

func verify(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error("SHIFT ACTIVITIES: "+label)

func sample() -> void:
	var now := Time.get_ticks_usec()
	if previous_frame:
		samples.append((now-previous_frame)/1000.)
	previous_frame = now

func still(label: String) -> void:
	if capture.is_empty():
		return
	for i in 8:
		await RenderingServer.frame_post_draw
	verify(root.get_texture().get_image().save_png(capture.path_join(label+".png"))==OK,label)

func service(button: int) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	world._unhandled_input(event)

func cafe() -> void:
	world.day_night.paused = true
	world.day_night.set_hour(14.)
	world.venue_system.set_hour(14.)
	world.civic_services.set_hour(14.)
	world._accept_opening()
	if not talk_to_mara():
		return
	world.player.global_position = world.venue_system.venue_position("moon_noodles")
	world._use_nearby()
	world.player.global_position = world.civic_services.position_for("freight_control")
	world._use_nearby()
	if not talk_to_mara():
		return
	world.game_menu.open_journal(world._journal_context())
	world._on_menu_action("payroll_offer_start")
	world._on_menu_action("payroll_waybill_route")
	var pin: Vector2 = world.navigation_waypoint
	var price := int(world.venue_system.venue_by_id("lantern_cup").price)
	var original: int = world.cash
	world.player.global_position = world.venue_system.venue_position("lantern_cup")
	world._use_nearby()
	world.player.global_position = world.interiors.get_counter_point()+Vector3(0,0,2.2)
	world.yaw=0.
	world._snap_camera()
	if not capture.is_empty():
		for i in 10:
			await RenderingServer.frame_post_draw
		RenderingServer.frame_post_draw.connect(sample)
		for i in 120:
			await RenderingServer.frame_post_draw
		RenderingServer.frame_post_draw.disconnect(sample)
		samples.sort()
		print("LANTERN_CAFE_MS n=%d median=%.2f p95=%.2f worst=%.2f"%[samples.size(),samples[samples.size()>>1],samples[floori(samples.size()*.95)],samples[-1]])
	for i in 5:
		await process_frame
	var atlas := world.find_child("CascadiaAtlas",true,false) as Control
	if is_instance_valid(atlas):
		atlas.refresh()
		verify(atlas.marker==atlas.project(world.venue_system.venue_position("lantern_cup")) and world.assembly_area=="","atlas uses the entrance")
	var bed := world.interiors.find_child("OriginalAtmosphere",true,false) as AudioStreamPlayer3D
	verify(is_instance_valid(bed) and bed.playing and bed.stream != null,"room ambience playback")
	verify(world.world_audio.get("_indoors") and world.world_audio.get("_room_kind")=="CAFE","indoor mix")
	world._use_nearby()
	service(JOY_BUTTON_X)
	verify(world._lantern_quote==price and world.cash==original,"real quote")
	await still("offer")
	service(JOY_BUTTON_A)
	verify(world._lantern_quote==0 and world.cash==original,"cancelled")
	service(JOY_BUTTON_X)
	world.venue_system.set_hour(23.)
	service(JOY_BUTTON_X)
	verify(world.cash==original and world._lantern_quote==0,"closed after quote")
	world.venue_system.set_hour(14.)
	service(JOY_BUTTON_X)
	world.player.global_position = world.interiors.get_exit_point()
	service(JOY_BUTTON_X)
	verify(world.cash==original,"out of reach")
	world.player.global_position = world.interiors.get_counter_point()+Vector3(0,0,2.2)
	service(JOY_BUTTON_X)
	service(JOY_BUTTON_X)
	service(JOY_BUTTON_X)
	verify(world.cash==original-price and world.progression.has_receipt(Bank.LANTERN_TAB) and world.venue_job_button.disabled,"once only")
	verify(world.world_audio.get("_last_event")=="PICKUP","tab cue")
	await still("receipt")
	world.health = 58.
	service(JOY_BUTTON_A)
	verify(world.cash==original-2*price and world.health>58.,"own espresso still available")
	world._close_venue()
	world.player.global_position=world.interiors.get_exit_point()
	world._use_nearby()
	await process_frame
	verify(not is_instance_valid(bed),"ambience released")
	verify(not world.interiors.is_inside() and world.payroll.step=="waybill" and world.navigation_waypoint==pin,"return to mission")
	var saved: Dictionary = session.make_snapshot(world._capture_snapshot())
	verify(session.is_valid_snapshot(saved),"coffee and case save")
	world._apply_snapshot(saved)
	world.player.global_position=world.venue_system.venue_position("lantern_cup")
	world._use_nearby()
	verify(world.interiors.mara_greeting(world._mara_context()).contains("blue ticket"),"persistent tab")
	world.player.global_position=world.interiors.get_exit_point()
	world._use_nearby()
	verify(world.cash==original-2*price and not world.progression.sponsor_next_shift(price),"restore cannot pay twice")
	world.player.global_position=world.civic_services.position_for("freight_control")
	world.game_menu.open_journal(world._journal_context())
	world._on_menu_action("payroll_waybill_collect")
	verify(world.payroll.step=="ledger","next mission action")
	world.game_menu.hide_for_game()

func drive(course: String) -> void:
	var origin := Trial.BRICK_START if course==Trial.BRICK else Trial.START
	var car: CharacterBody3D = world.cars[0]
	var trial = world._driving_trial
	car.set_physics_process(false)
	car.global_position=Vector3(origin.x,.92,origin.y)
	world.city_details.set_focus(car.global_position)
	world.current_car=car
	car.set("occupied",true)
	car.set("speed",0.)
	car.set("condition",100.)
	var balance: int = world.cash
	world._toggle_driving_trial()
	verify(trial.active and trial.course_id==course,"start")
	world._toggle_driving_trial()
	verify(not trial.active and trial.result=="ABANDONED","abandon")
	world._toggle_driving_trial()
	car.global_position.x+=29.
	world._update_driving_trial(1./60.)
	verify(not trial.active and trial.result=="ROUTE RESET" and world.cash==balance,"gate skip")
	car.global_position.x=origin.x
	world._toggle_driving_trial()
	car.set("condition",18.)
	world._update_driving_trial(1./60.)
	verify(not trial.active and world.cash==balance,"damaged")
	car.set("condition",100.)
	for run in 3:
		car.global_position=Vector3(origin.x,.92,origin.y)
		if run==0:
			world.cash=Bank.MAX_CASH
		if run==1:
			world.cash=balance
		world._toggle_driving_trial()
		verify(trial.active and world.notification.contains("Practice")== (run==2),"start terms")
		var at := origin
		for gate in trial.gates():
			while trial.active and at != gate:
				at=at.move_toward(gate,.45)
				car.global_position=Vector3(at.x,.92,at.y)
				world._update_driving_trial(1./60.)
		verify(not trial.active and trial.result=="COMPLETE" and trial.index==trial.gates().size(),"all gates")
		if run==0:
			verify(not world.progression.has_receipt(trial.receipt()) and world.notification.contains("Unpaid") and world.cash==Bank.MAX_CASH,"unpaid without receipt")
		else:
			verify(world.cash==balance+trial.reward() and world.progression.has_receipt(trial.receipt()),"one prize")
			verify(world.notification.contains("practice finish")== (run==2),"replay terms")
			if run==1:
				verify(world.world_audio.get("_last_event")=="DELIVERY","prize cue")
				var record: Dictionary = world.progression.snapshot()
				verify(world.progression.restore(world.cash,record),"restore before replay")
		world._sync_trial_ghost(1./60.)
		verify(not world._circuit_rival.active,"opponent stops")
	print("TRIAL ",course," best attempt ",trial.elapsed," s, gates ",trial.index," payout ",world.cash-balance)
	world.current_car=null
	car.set("occupied",false)

func _run() -> void:
	capture=OS.get_environment("NIGHTGRID_CAFE_CAPTURE")
	if not capture.is_empty() and (DisplayServer.get_name()=="headless" or not capture.is_absolute_path() or DirAccess.make_dir_recursive_absolute(capture)!=OK):
		quit(1)
		return
	session=root.get_node("GameSession")
	session.boot_menu_shown=true
	world=load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.game_menu.hide_for_game()
	var wallet := Bank.new()
	wallet.credit_once("story:night_shift_contact",1)
	verify(not wallet.sponsor_next_shift(18) and wallet.balance==1 and not wallet.has_receipt(Bank.LANTERN_TAB),"unaffordable")
	await cafe()
	drive(Trial.SOUTH)
	drive(Trial.BRICK)
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	print("SHIFT ACTIVITIES ","PASS" if failures==0 else "FAIL")
	quit(0 if failures==0 else 1)
