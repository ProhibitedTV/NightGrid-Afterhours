extends SceneTree
const Garage = preload("res://scripts/starter_garage.gd")
const Home = preload("res://scripts/starter_home.gd")
const RoadCars = preload("res://scripts/road_car_catalog.gd")
func _initialize() -> void:
	call_deferred("_verify")
func check(ok: bool,reason: String) -> bool:
	if not ok:
		push_error("GARAGE_SMOKE: "+reason)
		quit(1)
	return ok
func _verify() -> void:
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	world.get_node("GameMenus").call("hide_for_game")
	world.set_process(false)
	world.set_physics_process(false)
	var city: Node3D = world.get("city_details")
	var player: CharacterBody3D = world.get("player")
	player.set_physics_process(false)
	var cars: Array = world.get("cars")
	for car in cars:
		car.set_physics_process(false)
	city.call("set_focus",Garage.entry())
	var garage: Node3D = city.call("starter_garage",Garage.entry())
	if not check(is_instance_valid(garage) and garage.find_children("*","CollisionShape3D",true,false).size()>=6,"physical streamed shell"):
		return
	player.global_position = garage.call("desk_point")
	# Stage a vehicle beside the player within the front-door reach zone.
	var near_car := cars[0] as CharacterBody3D
	var original_pose := near_car.global_transform
	near_car.global_transform = Transform3D(Basis.IDENTITY,player.global_position+Vector3(-1.75,-.3,.18))
	var use := InputEventJoypadButton.new()
	use.button_index = JOY_BUTTON_Y
	use.pressed = true
	var ledger = world.get("progression")
	world.call("_unhandled_input",use)
	if not check(world.get("current_car")==null and not world.get("venue_panel").visible and not ledger.owns_vehicle(Garage.IDS[0]),"locked services do not accidentally board the car"):
		return
	ledger.credit_once(Home.ACCESS_RECEIPT,100)
	world.get("story_mission").restore({"version":1,"id":Home.ACCESS_RECEIPT,"status":"complete","step":3})
	world.set("cash",Home.move_in_price())
	if not check(ledger.activate_home_tenancy(),"paid tenancy"):
		return
	world.set("cash",RoadCars.title_price(Garage.IDS[0])+200)
	world.set("heat",0.0)
	await physics_frame
	world.call("_unhandled_input",use)
	if not check(world.get("current_car")==null and world.get("venue_panel").visible and world.get("_garage_panel"),"primary action at the desk takes priority over car entry"):
		return
	near_car.global_transform = original_pose
	var car: CharacterBody3D = cars[0]
	var title_button:Button=world.get("venue_service_button")
	var title_cash:int=world.get("cash")
	world.set("heat",1.0)
	world.call("_update_venue_panel")
	world.call("_venue_action",1)
	if not check(title_button.disabled and not ledger.owns_vehicle(Garage.IDS[0]) and world.get("cash")==title_cash,"wanted player cannot register starter title"):
		return
	world.set("heat",0.0)
	car.set("occupied",true)
	world.call("_update_venue_panel")
	world.call("_venue_action",1)
	if not check(title_button.disabled and title_button.text.contains("UNAVAILABLE") and not ledger.owns_vehicle(Garage.IDS[0]) and world.get("cash")==title_cash,"occupied starter title cannot be purchased or relocated"):
		return
	car.set("occupied",false)
	world.call("_update_venue_panel")
	if not check(not title_button.disabled,"eligible starter purchase re-enabled"):
		return
	world.call("_recover_garage_vehicle",garage,-1)
	world.call("_recover_garage_vehicle",garage,Garage.IDS.size())
	if not check(world.get("cash")==title_cash and not ledger.owns_vehicle(Garage.IDS[0]),"invalid bay indices cannot transact"):
		return
	world.call("_venue_action",1)
	var confirm: Button = world.get("venue_talk_button")
	if not check(confirm.visible and confirm.text.contains("$%d" % RoadCars.title_price(Garage.IDS[0])) and world.get("cash")==title_cash,"title quote before debit"):
		return
	world.call("_venue_action",1)
	world.call("_venue_action",3)
	if not check(not ledger.owns_vehicle(Garage.IDS[0]) and world.get("cash")==title_cash,"cancelled offer cannot be paid"):
		return
	world.call("_venue_action",1)
	world.call("_venue_action",3)
	if not check(ledger.owns_vehicle(Garage.IDS[0]) and garage.call("parked_at",car.global_position,0) and world.get("cash")==200 and cars.size()==12,"paid starter title uses original car, no duplicate spawn"):
		return
	var button: Button = world.get("venue_service_button")
	if not check(button.disabled and button.text.contains("PARKED") and button.text.contains("NO FEE"),"parked vehicle status is explicit"):
		return
	world.call("_venue_action",1)
	if not check(world.get("cash")==200,"already parked costs nothing"):
		return
	car.global_position = Garage.entry()+Vector3(0,0,-8)
	car.set("condition",45.0)
	world.call("_update_venue_panel")
	if not check(not button.disabled and button.text.contains("$75"),"recoverable vehicle shows fee"):
		return
	car.set("occupied",true)
	world.call("_update_venue_panel")
	if not check(button.disabled and button.text.contains("UNAVAILABLE"),"occupied vehicle cannot be requested"):
		return
	car.set("occupied",false)
	world.call("_update_venue_panel")
	var blocker: CharacterBody3D = cars[1]
	var previous := blocker.global_position
	var bay: Vector3 = garage.call("bay_point",0)
	blocker.global_position = bay+Vector3.UP
	await physics_frame
	world.call("_venue_action",1)
	if not check(confirm.visible and confirm.text.contains("$75") and world.get("cash")==200,"recovery quote before debit"):
		return
	world.call("_venue_action",3)
	if not check(world.get("cash")==200 and not garage.call("parked_at",car.global_position,0),"blocked bay cannot debit or relocate"):
		return
	blocker.global_position = previous
	await physics_frame
	world.call("_venue_action",1)
	car.set("occupied",true)
	world.call("_venue_action",3)
	if not check(world.get("cash")==200,"occupancy rechecked at confirmation"):
		return
	car.set("occupied",false)
	world.call("_update_venue_panel")
	world.call("_venue_action",1)
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	if not check(world.get("cash")==125 and garage.call("parked_at",car.global_position,0) and car.get("condition")==45.0,"recovery preserves condition and debits once"):
		return
	world.call("_close_venue")
	var saved: Dictionary = world.call("_capture_snapshot")
	var session := root.get_node("GameSession")
	if not check(session.call("is_valid_snapshot",session.call("make_snapshot",saved)),"garage state uses existing save"):
		return
	car.global_position = Garage.entry()
	world.call("_apply_snapshot",saved)
	if not check(garage.call("parked_at",car.global_position,0) and car.get("condition")==45.0 and ledger.owns_vehicle(Garage.IDS[0]) and cars.size()==12,"same vehicle and damage restore"):
		return
	var cinder: CharacterBody3D = world.call("_garage_vehicle",Garage.IDS[1])
	if not check(is_instance_valid(cinder) and cinder != car,"original alternate"):
		return
	world.set("cash",RoadCars.title_price(Garage.IDS[1])+200)
	world.call("_unhandled_input",use)
	if not check(world.get("venue_job_button").disabled and not ledger.owns_vehicle(Garage.IDS[1]),"garage cannot grant alternate title"):
		return
	world.call("_close_venue")
	# Place the buyer beside the stationary stock car for the title quote.
	player.global_position=cinder.global_position+Vector3(2,0,0)
	world.set("_title_offer_id",Garage.IDS[1])
	world.call("_open_title_quote")
	world.call("_confirm_title_quote")
	world.call("_confirm_title_quote")
	if not check(ledger.owns_vehicle(Garage.IDS[1]) and world.get("cash")==200,"alternate title paid once"):
		return
	cinder.set("condition",63.0)
	cinder.call("restore_damage",[.5,.25,0,0])
	player.global_position=garage.call("desk_point")
	await physics_frame
	world.call("_unhandled_input",use)
	world.call("_venue_action",2)
	world.call("_venue_action",3)
	world.call("_close_venue")
	if not check(world.get("cash")==125 and garage.call("parked_at",cinder.global_position,1) and garage.call("parked_at",car.global_position,0),"second bay recovery independent of first"):
		return
	var path := "user://tests/two-bays-%d.json"%OS.get_process_id()
	if not check(session.call("save_snapshot_to",world.call("_capture_snapshot"),path),"two-car disk checkpoint"):
		return
	var both: Dictionary = session.call("read_snapshot_from",path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	player.global_position=Vector3(203,1.15,203)
	city.call("set_focus",player.global_position)
	await process_frame
	if not check(city.call("starter_garage",Garage.entry())==null,"garage unloaded"):
		return
	cinder.global_position=Garage.entry()
	cinder.call("restore_damage",[])
	world.call("_apply_snapshot",both)
	garage=city.call("starter_garage",Garage.entry())
	if not check(is_instance_valid(garage) and world.call("_garage_vehicle",Garage.IDS[1])==cinder and world.call("_garage_vehicle",Garage.IDS[0])==car and cars.size()==12 and ledger.owned_vehicle_ids().size()==2,"streamed garage keeps original fleet and titles"):
		return
	if not check(garage.call("parked_at",cinder.global_position,1) and garage.call("parked_at",car.global_position,0) and cinder.get("condition")==63.0 and cinder.get("damage_zones")==Vector4(.5,.25,0,0) and car.get("condition")==45.0,"physical condition survives streaming and disk restore"):
		return
	print("GARAGE_SMOKE PASS: both titles, blocked bay, recovery, streaming and physical save")
	await preload("res://tests/retire_fixture.gd").finish(self, world)
