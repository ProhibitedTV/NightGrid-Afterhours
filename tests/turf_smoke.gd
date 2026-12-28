extends SceneTree
## Run only with APPDATA inside this checkout's qa-output/turf/ directory.
const Ledger = preload("res://scripts/turf_ledger.gd")
const Member = preload("res://scripts/crew_member.gd")
const Wallet = preload("res://scripts/progression_ledger.gd")
const Home = preload("res://scripts/starter_home.gd")
const Plan = preload("res://scripts/world_plan.gd")
const DOCKS = "WEST DOCKS"
const MARKET = "VESPER MARKET"
const YARD = "BRICKWATER"
var game
var street
var session
var peak := 0
var errors := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, label: String) -> bool:
	if not ok:
		push_error("TURF FAIL / "+label)
		errors += 1
	return ok

func _ledger_tests() -> void:
	var graph = preload("res://scripts/cascadia_graph.gd").new()
	check(graph.sites.size() == Ledger.REGIONS.size(),"survey count")
	for key in graph.sites:
		check(Ledger.REGIONS[key][0] == graph.names[key],key)
	var book := Ledger.new()
	var wallet := Wallet.new()
	var pack := {}
	check(book.region("delta-junction").state == "contested" and book.region("redwood-heights").state == "neutral","regional states")
	check(not book.challenge(DOCKS) and not book.pledge(DOCKS),"neutral player")
	check(not book.accept(DOCKS,"veil",wallet,pack) and pack.is_empty(),"insufficient cash")
	wallet.credit(20)
	check(not book.accept(DOCKS,"veil",wallet,{"water":12}) and wallet.balance == 20,"capacity")
	check(book.accept(DOCKS,"veil",wallet,pack) and wallet.balance == 0 and Ledger.Pack.best_item(pack,0,0) == "","sealed")
	check(book.deliver(DOCKS,wallet,pack) == 0,"no same-site sale")
	var data: Dictionary = JSON.parse_string(JSON.stringify({"turf":book.snapshot(),"consumables":pack}))
	check(Ledger.valid(data),"in flight")
	data.consumables.veil = 2
	check(not Ledger.valid(data),"duplicate cargo")
	data.consumables.veil = 1
	book.restore(data)
	wallet.credit(Wallet.MAX_CASH)
	check(book.deliver(MARKET,wallet,pack) == 0 and pack.has("veil"),"wallet overflow")
	wallet.spend(Wallet.MAX_CASH)
	check(book.deliver(MARKET,wallet,pack) == 100 and pack.is_empty(),"sale")
	data = JSON.parse_string(JSON.stringify({"turf":book.snapshot(),"consumables":pack}))
	book.restore(data)
	check(book.deliver(MARKET,wallet,pack) == 0 and not book.accept(MARKET,"coil",wallet,pack),"replay and cooldown")
	check(book.pledge(DOCKS) and not book.pledge(MARKET),"one alliance")
	check(not book.challenge(DOCKS) and not book.challenge("GLASSLINE"),"neutral and friendly districts")
	check(book.challenge(YARD) and book.state(YARD) == "contested","challenge")
	book.resolve(false)
	check(not book.challenge(YARD) and book.owner(YARD) == "relay","truce")
	book.tick(75)
	check(book.challenge(YARD),"rematch")
	book.resolve(true)
	check(book.can_supply(YARD) and not book.can_supply(MARKET),"access flipped")
	check(book.accept(YARD,"coil",wallet,pack) and book.deliver(DOCKS,wallet,pack) == 45 and book.cooldown == 60,"allied restock")
	var lines := {}
	for id in Ledger.CREWS:
		var crew: Dictionary = Ledger.CREWS[id]
		check(not lines.has(crew.cue) and not crew.line.is_empty(),"unique trader caption")
		lines[crew.cue] = crew.line
	data = {"turf":book.snapshot(),"consumables":{}}
	data.turf.taken.append(YARD)
	check(not Ledger.valid(data),"duplicate transfer")
	data.turf = book.snapshot()
	data.turf.alliance = ""
	check(not Ledger.valid(data),"unpledged transfer")
	for district in Ledger.DISTRICTS:
		var bounds: Rect2 = Ledger.DISTRICTS[district]
		var p := bounds.get_center()
		check(Plan.district_at(Vector3(p.x,0,p.y)) == district,"atlas "+district)

func wait_ticks(n: int) -> void:
	for i in n:
		await physics_frame
		peak = maxi(peak,street.members.size())

func press(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.shift_pressed = key == KEY_M and preload("res://scripts/cascadia_mode.gd").connected
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame

func move(at: Vector3, frames := 8) -> void:
	game.city_details.set_focus(at)
	game.player.global_position = at
	game.player.velocity = Vector3.ZERO
	await wait_ticks(frames)

func visit(area: String) -> bool:
	var pin := Ledger.pin(area)
	var at := Vector3(pin.x,1.15,pin.y)
	check(Plan.district_at(at) == area,"district "+area)
	check(game.set_navigation_waypoint(pin+Vector2.ONE) == pin and game.navigation_text().contains(Ledger.SITES[area].name),"waypoint "+area)
	game.clear_navigation_waypoint()
	var site: String = Ledger.SITES[area].business
	var door: Vector3 = game.civic_services.position_for(site) if area == DOCKS else game.venue_system.venue_position(site)
	check(door.distance_to(at) > 8 and door.distance_to(at) < 40 and Plan.district_at(door) == area,"business "+area)
	await move(at+Vector3.BACK*32,48)
	if not check(street.district == area and street.members.size() == 4,"admit "+area+" got "+street.district+" "+str(street.members.size())):
		return false
	check(street._goods.get_child_count() >= 2,"site dressing "+area)
	for member in street.members:
		check(member.rig.is_pedestrian_visual_ready() and member.rig._resident_jacket and member.rig._model in Ledger.Cast.MODELS,"MakeHuman")
		check(member.armed() == is_instance_valid(member.gear) and member.crew_id == street.ledger.owner(area),"gear and owner")
		check(member.global_position.distance_to(game.player.global_position) >= street.MIN_SPAWN,"spawn space")
	await move(at+Vector3.RIGHT*(1.6 if area != YARD else -1.6),14)
	print("VISIT ",area," actor=",game.player.global_position," center=",street.center," crew=",street.ledger.owner(area))
	return check(game.player.is_on_floor() and street.can_talk(),"grounded trader reach "+area)

func talk() -> bool:
	await press(KEY_G)
	var crew: Dictionary = Ledger.CREWS[street.ledger.owner(street.district)]
	return check(street.panel and game.venue_panel.visible and game.venue_label.text.contains(Ledger.SITES[street.district].name) and game.venue_label.text.contains(crew.line),"G trader "+crew.cue)

func atlas() -> void:
	await press(KEY_M)
	await process_frame
	check(game.game_menu.screen == "map" and game.game_menu.find_child("CrewDirectory",true,false) != null,"atlas through M")
	var map: Dictionary = game.get_map_state()
	check(map.turf == street.ledger and map.turf.DISTRICTS.size() == 8,"shared map")
	if DisplayServer.get_name() != "headless":
		await still("atlas" if street.ledger.alliance.is_empty() else "atlas_after")
	game.game_menu.hide_for_game()
	await process_frame

func hit(index: int) -> void:
	var member = street.members[index]
	game.weapons.equip("pulse")
	while game.weapons.cooldown > 0:
		await physics_frame
	game.weapon_aiming = true
	game.camera.global_position = game.player.global_position+Vector3.UP*.65
	game.camera.look_at(member.global_position+Vector3.UP*1.2,Vector3.UP)
	check(game._fire_weapon(),"player fire")
	print("TAG ",index," at=",game.player.global_position," target=",member.global_position," resolve=",member.resolve," challenge=",street.ledger.contest)
	await wait_ticks(2)

func still(label: String) -> void:
	await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	check(shot.save_jpg("user://turf-"+label+".jpg",.88) == OK,"local still")

func _window(label: String) -> void:
	var intervals: Array[float] = []
	var start := Time.get_ticks_usec()
	for i in 180:
		await process_frame
		var stamp := Time.get_ticks_usec()
		intervals.append(float(stamp-start)/1000.0)
		start = stamp
	intervals.sort()
	print("TURF NATIVE ",label," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name()," ",root.size," count=",street.members.size()," p50/p95/p99 ms ",intervals[89]," ",intervals[170]," ",intervals[178])

func _native() -> void:
	game.yaw = PI*.5
	game.pitch = .22
	await move(street.center+Vector3(1.6,1.0,0),90)
	await _window("arrival")
	# Only the isolated replay removes this local group. Same street and
	# camera throughout. Traffic, weather and other simulation continue.
	var anchor: Vector3 = street.center
	game.crews = null
	street._clear()
	await wait_ticks(90)
	await _window("empty")
	game.crews = street
	await move(anchor+Vector3.BACK*32+Vector3.UP,48)
	await move(anchor+Vector3(1.6,1.0,0),90)
	await _window("return")
	check(root.size == Vector2i(1920,1080) and street.members.size() == 4,"native sample")
	await still("whistle")
	if await talk():
		await still("trader")
		await press(KEY_2)
		check(game.cash == 55 and game.consumable_inventory.has("veil"),"native purchase")
		await press(KEY_G)
	await atlas()

func _native_takeover() -> void:
	if not await visit(DOCKS) or not await talk():
		return
	await press(KEY_3)
	await press(KEY_3)
	await press(KEY_G)
	if not check(street.ledger.alliance == "union","native pledge") or not await visit(MARKET):
		return
	game.yaw = PI*.5
	game._snap_camera()
	for index in [Member.GUARD,Member.RESPONDER]:
		await hit(index)
		await hit(index)
	if not check(street.members[1].yielding and street.members[3].yielding,"native surrender"):
		return
	game.weapons.holster()
	await wait_ticks(70)
	await still("hold")
	await wait_ticks(1030)
	check(street.ledger.owner(MARKET) == "union" and street.members.size() == 4 and street.members[0].crew_id == "union","native turnover")
	await still("takeover")
	await atlas()

func _run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/turf/"):
		push_error("Set private APPDATA under qa-output/turf")
		quit(1)
		return
	_ledger_tests()
	session = root.get_node("GameSession")
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	while current_scene == null or not current_scene.has_node("GameMenus"):
		await process_frame
	game = current_scene
	street = game.crews
	if DisplayServer.get_name() != "headless":
		check(game.game_menu.screen == "title","studio handoff to title")
		game.game_menu.get_buttons().new.pressed.emit()
		game.game_menu.get_buttons().confirm_new.pressed.emit()
		await scene_changed
		game = current_scene
		street = game.crews
		check(is_instance_valid(game._opening_office),"New Game starts Synaxis")
		# Skip the dialogue and lift traversal for this street benchmark.
		game.game_menu.hide_for_game()
		game._opening_interact()
		game._finish_opening_office()
		game._accept_opening()
		check(game.cash == 75,"new game severance")
	await wait_ticks(28)
	print("TURF BOOT ",game.scene_file_path," ",session.world_seed," unaligned=",street.ledger.alliance.is_empty())
	await atlas()
	if DisplayServer.get_name() != "headless":
		if await visit(DOCKS):
			await _native()
		for area in [MARKET,YARD]:
			if await visit(area):
				game.yaw = PI*.5 if area == MARKET else -PI*.5
				game._snap_camera()
				await wait_ticks(18)
				await still(Ledger.SITES[area].home)
				if area == MARKET and await talk():
					await press(KEY_1)
					await press(KEY_1)
					check(game.cash == 155 and game.heat > 0 and not game.consumable_inventory.has("veil"),"native heat and sale")
					await press(KEY_G)
		if errors == 0:
			await _native_takeover()
		print("TURF NATIVE COMPLETE peak=",peak," errors=",errors)
		await preload("res://tests/retire_fixture.gd").finish(self, game, int(errors>0))
		return
	var legacy: Dictionary = game._capture_snapshot()
	legacy.erase("turf")
	legacy = session.make_snapshot(legacy)
	check(session.is_valid_snapshot(legacy),"legacy slot")
	var initial: Dictionary = game._capture_snapshot()
	for pair in [[YARD,DOCKS],[MARKET,YARD],[DOCKS,MARKET]]:
		game._apply_snapshot(initial.duplicate(true))
		var start_cash: int = game.cash
		if not await visit(pair[0]) or not await talk():
			quit(1)
			return
		await press(KEY_1)
		await press(KEY_G)
		check(game.consumable_inventory.has("coil"),"accepted")
		if not await visit(pair[1]) or not await talk():
			quit(1)
			return
		await press(KEY_1)
		await press(KEY_1)
		await press(KEY_G)
		check(game.cash == start_cash+45 and not game.consumable_inventory.has("coil"),"one payout")
		if not await visit(pair[0]) or not await talk():
			quit(1)
			return
		await press(KEY_3)
		check(street.confirming and street.ledger.alliance == "","pledge warning")
		await press(KEY_3)
		await press(KEY_G)
		check(street.ledger.alliance == Ledger.SITES[pair[0]].home,"joined "+pair[0])
		print("JOIN ",street.ledger.alliance," paid=",game.cash-start_cash)
	if not await visit(MARKET):
		quit(1)
		return
	await move(street.center+Vector3(5,1,0))
	await hit(Member.GUARD)
	check(street.ledger.contest == MARKET and street.ledger.owner(MARKET) == "choir" and not game.save_availability().allowed,"first hit")
	await move(street.center+Vector3.BACK*32+Vector3.UP)
	check(street.ledger.contest == "" and street.ledger.truce > 0 and street.ledger.owner(MARKET) == "choir","retreat")
	# Advance the same simulation timer without a 15-second idle.
	street.ledger.tick(Ledger.REARM)
	await move(street.center+Vector3(1.6,1,0),40)
	for index in [Member.GUARD,Member.RESPONDER]:
		await hit(index)
		await hit(index)
	check(street.members[1].yielding and street.members[3].yielding and street.ledger.owner(MARKET) == "choir","both surrendered, still held")
	game.weapons.holster()
	await move(street.center+Vector3(1.7,1,0),325)
	check(street.ledger.owner(MARKET) == "union" and street.ledger.contest == "","capture")
	print("CONTROL ",street.ledger.snapshot())
	await atlas()
	await wait_ticks(1200)
	print("HANDOVER ",street.district," count=",street.members.size()," health=",game.health," at=",game.player.global_position)
	check(street.members.size() == 4 and street.members[0].crew_id == "union" and street.can_talk(),"visible handover")
	game.heat = 0
	await move(Home.entry(),12)
	check(game._save_game(),"hotel slot")
	game._load_game()
	await scene_changed
	game = current_scene
	street = game.crews
	await wait_ticks(20)
	check(game.cash == initial.cash+45 and street.ledger.owner(MARKET) == "union" and street.ledger.alliance == "union","reload")
	if await visit(MARKET) and await talk():
		check(game.venue_label.text.contains("Breakwater Union"),"new trader")
		await press(KEY_G)
	game._apply_snapshot(legacy)
	check(street.ledger.alliance == "" and street.ledger.owner(MARKET) == "choir" and street.members.is_empty(),"legacy defaults")
	await move(game.venue_system.venue_position("moon_noodles"))
	await press(KEY_G)
	check(game.venue_selected_id == "moon_noodles" and game.venue_panel.visible,"civilian counter")
	check(peak == 4,"actor cap")
	print("TURF COMPLETE peak=",peak," errors=",errors)
	await preload("res://tests/retire_fixture.gd").finish(self, game, int(errors>0))
