extends Node
## Only started in the export harness's isolated profile.
const Graph = preload("res://scripts/cascadia_graph.gd")
var tour: Control
var graph: Graph
var car: CharacterBody3D
var output: String
var wall := PackedFloat64Array()
var engine := PackedFloat64Array()
var xs := PackedFloat32Array()
var last := 0
var driving := false
const Profile = preload("res://scripts/streaming_profile.gd")
var _tracing := false
var _phase: Array = []
var _first_tick := 0
var _tick_count := 0

func _on_tick() -> void:
	if not _tick_count:
		_first_tick = Time.get_ticks_usec()
	_tick_count += 1

func _probe(start: bool) -> void:
	if OS.get_environment("CASCADIA_TRACE") != "1":
		return
	_tracing = start
	Profile.enabled = start
	if start:
		Profile.take_frame_totals()
		Profile.events.clear()
		get_tree().physics_frame.connect(_on_tick)
	else:
		get_tree().physics_frame.disconnect(_on_tick)
		var file := FileAccess.open(output+"phase.json",FileAccess.WRITE)
		if file == null:
			_fail("Could not write route profile")
			return
		file.store_string(JSON.stringify({"columns":["x","wall_us","ticks","physics_to_idle_us","layers_us"],
			"rows":_phase,"events":Profile.events}))
		file.close()
		Profile.take_frame_totals()
		Profile.events.clear()

func run(controller: Control,restored: bool) -> void:
	tour = controller
	graph = tour.graph
	car = tour.world.current_car
	output = OS.get_environment("CASCADIA_OUT")+"/"
	var mode := OS.get_environment("CASCADIA_MODE")
	if not tour.world.assembly:
		var game: Node = tour.world
		if game.harbor == null or game.harbor.boats.size()!=4 or game.crews == null or game.charging == null \
				or game.city_fleet.size()!=7 or game.session.assembly_slot or game.session.active_save_path() != game.session.SAVE_PATH:
			_fail("Missing campaign systems in regional world")
			return
		if mode == "payroll":
			await _payroll_visit(game,restored)
			return
		if mode == "story":
			if game.game_menu.screen == "title":
				await _still("title")
				game.game_menu.get_buttons()["new"].pressed.emit()
				await get_tree().process_frame
				game.game_menu.get_buttons()["confirm_new"].pressed.emit()
				return
			for i in 45:
				await get_tree().process_frame
			if not is_instance_valid(game._opening_office) or game.current_car != null:
				_fail("Story did not start at Synaxis")
				return
			await _still("synaxis")
			print("STORY WORLD PASS")
			get_tree().quit()
			return
		if mode == "restore":
			if not restored:
				if not game.session.is_valid_snapshot(game.session.read_snapshot()):
					_fail("Missing saved campaign drive")
					return
				game._load_game()
				return
			if not game.progression.has_receipt(game.Opening.RECEIPT) or game.cash != 413:
				_fail("Story progress lost on the road")
				return
		else:
			# Fixture for the existing 3.2 km driving proof only. This is
			# never part of New Game or of a player's save.
			game.game_menu.hide_for_game()
			game._accept_opening()
			game.cash = 413
			tour._seat_preview_driver()
			car = game.current_car
			tour.refresh()
	for i in 45:
		await get_tree().physics_frame
	if car == null or not car.is_on_floor():
		_fail("No occupied grounded car")
		return
	print("PROOF ",mode," start=",car.global_position," renderer=",RenderingServer.get_current_rendering_method()," adapter=",RenderingServer.get_video_adapter_name()," viewport=",get_viewport().size," ticks=",Engine.physics_ticks_per_second)
	if mode in ["fleet","proving","recall"]:
		await _fleet(mode,restored)
		return
	if mode == "habitat":
		await _habitat_views()
		return
	if mode == "boot":
		print("BOOT PASS")
		get_tree().quit()
		return
	if mode == "audit":
		var habitat := tour.world.get_node("MorrowBayPerimeter/Cascadia/Habitat") as Node3D
		if habitat.stats.is_empty() or habitat.stats.counts.size()!=habitat.SPECIES.size() or 0 in habitat.stats.counts:
			_fail("Missing survey data or habitat meshes")
			return
		await _audit()
		return
	if mode == "restore":
		if not restored or car.global_position.distance_to(graph.sites[Graph.PORT]) > 15:
			_fail("Arrival did not restore")
			return
		print("RESTORE PASS ",car.global_position)
		if DisplayServer.get_name() != "headless":
			await _still("restored")
		tour.world.call("_toggle_car")
		for tick in 12:
			await get_tree().physics_frame
		if tour.world.current_car != null or not tour.world.player.is_on_floor():
			_fail("No supported exit at port")
			return
		if DisplayServer.get_name() != "headless":
			await _still("on-foot")
		tour.world.call("_toggle_car")
		if tour.world.current_car != car:
			_fail("Could not re-enter")
			return
		print("PORT EXIT AND REENTRY PASS")
		get_tree().quit()
		return
	if restored or car.global_position.x > 235:
		_fail("Expected fresh run")
		return
	if mode in ["road","cockpit"]:
		await _press(KEY_F1)
		await _press(KEY_ENTER)
		for tick in 14:
			await get_tree().physics_frame
		car = tour.world.current_car
		if car.get("model_id") != "kite_rs":
			_fail("Expected the hatchback")
			return
	if mode == "cockpit":
		await _press(KEY_V)
		for frame in 12:
			await get_tree().physics_frame
		if not tour.world._cockpit_camera_active:
			_fail("Expected the driver view")
			return
	if mode == "capture":
		await _still("departure")
		await _map("atlas-start")
	await _drive(mode)

# Export-only proof in the isolated campaign profile. Shorten travel between
# addresses, use the actual menu choices and normal save eligibility. No cash
# injection. The Synaxis opening is exercised separately in story mode.
func _payroll_visit(game: Node,restored: bool) -> void:
	const Home = preload("res://scripts/starter_home.gd")
	game.game_menu.hide_for_game()
	game.day_night.paused = true
	game.day_night.set_hour(14.)
	game.civic_services.set_hour(14.)
	game.venue_system.set_hour(14.)
	if not restored:
		game._accept_opening()
		for visit in 2:
			game.player.global_position = game.venue_system.venue_position("lantern_cup")
			game._use_nearby()
			game.player.global_position = game.interiors.get_counter_point()+Vector3(0,0,2.2)
			game._use_nearby()
			game._venue_action(3)
			if visit == 1:
				game._venue_action(2)
				game._venue_action(2)
			game._close_venue()
			game.player.global_position = game.interiors.get_exit_point()
			game._use_nearby()
			if visit == 0:
				game.player.global_position = game.venue_system.venue_position("moon_noodles")
				game._use_nearby()
				game.player.global_position = game.civic_services.position_for("freight_control")
				game._use_nearby()
		if game.cash != 177 or game.story_mission.status != "complete":
			_fail("Order, referral or coffee receipt missing")
			return
		if not await _case_stops(game,["start","collect","read","music","route"]):
			return
		game.player.global_position = Home.entry()
		game.city_details.set_focus(Home.entry())
		if game.cash != 247 or not game._save_game():
			_fail("Free entrance save failed")
			return
		game._load_game()
		return
	if game.cash != 247 or game.payroll.partner!="music" or not game.payroll.guided or game.payroll.step!="commission":
		_fail("Missing signed case after campaign reload")
		return
	if not await _case_stops(game,["accept","verify","stamp","pickup","deliver"]):
		return
	if game.cash!=367 or game.payroll.step!="complete":
		_fail("Missing certified delivery")
		return
	game.game_menu.hide_for_game()
	game.city_details.set_focus(Home.entry())
	game.player.global_position = Home.entry()
	game._toggle_interior()
	await _still("rent-offer")
	game._venue_action(3)
	game._toggle_interior()
	for i in 55:
		await get_tree().physics_frame
	var lot: Node3D=game.city_details.nearby_walk_in(Home.entry())
	if game.cash!=71 or not game.progression.owns_home() or not is_instance_valid(lot) or not lot.door.is_requested_open():
		_fail("Tenancy or entry failed")
		return
	game.player.global_position=lot.home_action_point("save")
	if not game._save_game() or not game.session.read_snapshot().get("home_door_open",false):
		_fail("Rented desk checkpoint failed")
		return
	print("PAYROLL VISIT PASS cash=",game.cash," alliance=",game.payroll.partner," chapter=",game.payroll.step)
	get_tree().quit()

func _case_stops(game: Node,actions: Array) -> bool:
	for action in actions:
		game.game_menu.hide_for_game()
		var site: String=game.payroll.site()
		if not site.is_empty():
			game.player.global_position=game.civic_services.position_for(site)
			game.city_details.set_focus(game.player.global_position)
		game.game_menu.open_journal(game._journal_context())
		var key: String="payroll_"+game.payroll.step+"_"+action
		var button:=game.game_menu.get_buttons().get(key) as Button
		if not is_instance_valid(button) or button.disabled:
			_fail("Unavailable journal action "+key)
			return false
		button.pressed.emit()
		if action in ["read","accept","deliver"]:
			await _still("journal-"+action)
	return true

func _street_audit(space: PhysicsDirectSpaceState3D) -> int:
	var network = tour.world.get_node("MorrowBayPerimeter/Cascadia")
	var habitat = network.habitat
	var bad := 0
	var tower_count := 0
	var segments := 0
	var strips := 0
	var samples := 0
	var water := 0
	# Independent coverage checks against the actual terrain triangles.
	for index in graph.roads.size():
		var line: PackedVector3Array = graph.roads[index].line
		var spans: Array = network.crossings[index]
		segments += spans.size()
		for i in line.size():
			if habitat.surface_y(line[i]) >= habitat.SEA:
				continue
			water += 1
			var bridged: bool = i==0 and index in network.bank_returns
			for span: Vector2i in spans:
				bridged = bridged or (i >= span.x and i <= span.y)
			if not bridged:
				bad += 1
		for station: int in network.tower_stations[index]:
			tower_count += 1
			for i in range(station-16,station+17):
				for lateral: float in [-6.7,0.,6.7]:
					if habitat.surface_y(line[i]+graph.right(line,i)*lateral) >= habitat.SEA:
						bad += 1
	var body := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = .32
	capsule.height = 1.8
	body.shape = capsule
	body.collision_mask = 1
	var walkers = network.promenades
	for key: String in walkers.routes:
		for strip: Array in walkers.routes[key]:
			strips += 1
			for i in 33:
				var pos: Vector3 = strip[0].lerp(strip[1],float(i)/32)
				var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.3,pos-Vector3.UP*.3,1))
				body.transform = Transform3D(Basis.IDENTITY,pos+Vector3.UP*.95)
				if ground.is_empty() or absf(ground.position.y-pos.y)>.024 or ground.normal.y<.98 or not space.intersect_shape(body,1).is_empty():
					if bad < 6:
						print("BLOCKED WALK ",key," ",pos)
					bad += 1
				samples += 1
	# Exercise normal activation, both physical actors and release on departure.
	var camera := tour.world.camera as Camera3D
	var original := camera.global_transform
	camera.set_process(false)
	var origin: Vector3 = walkers.routes["redwood-heights"][0][0]
	var starts: Array[Vector3] = []
	for tick in 95:
		camera.global_position = origin+Vector3.UP*2
		await get_tree().physics_frame
		if tick == 34:
			for person: CharacterBody3D in walkers.people:
				starts.append(person.global_position)
	for i in walkers.people.size():
		var person: CharacterBody3D = walkers.people[i]
		if not person.is_on_floor() or not person.visible or starts[i].distance_to(person.global_position)<.82:
			print("INACTIVE WALKER ",i," ",walkers.active," ",person.global_position)
			bad += 1
	camera.global_transform = original
	camera.set_process(true)
	for tick in 29:
		await get_tree().physics_frame
	for person: CharacterBody3D in walkers.people:
		if person.visible or person.collision_layer!=0:
			bad += 1
	print("STREET spans=",segments," bank_returns=",network.bank_returns," wet_samples=",water," towers=",tower_count," paths=",strips," clearances=",samples," walkers=",walkers.people.size()," failures=",bad)
	if segments!=3 or network.bank_returns!=PackedInt32Array([2]) or tower_count!=4 or strips!=12 or walkers.people.size()!=2:
		bad += 1
	return bad

func _audit() -> void:
	var routes := 0
	var directed := 0
	var bad := 0
	var rays := 0
	var clearance := 0
	var grade := 0.0
	var max_seam := 0.0
	var turns := 0
	var space := car.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.35,2.1,5.8)
	query.shape = box
	query.collision_mask = 1
	for a: String in graph.sites:
		for b: String in graph.sites:
			if a==b:
				continue
			var path := graph.route(a,b)
			var current := a
			for id in path:
				var edge := graph.roads[id]
				if current not in [edge.a,edge.b]:
					_fail("Broken path")
					return
				current = edge.b if current == edge.a else edge.a
			if current == b:
				routes += 1
				if path.size() == 1:
					directed += 1
	# Sweep a 12 m radius inside each non-city apron. The real vehicle is
	# still required for the showcase. These are static turning envelopes.
	for id: String in graph.sites:
		if id == Graph.HOME:
			continue
		for i in 72:
			var theta := TAU*i/72
			var p: Vector3 = graph.sites[id]+Vector3.RIGHT.rotated(Vector3.UP,theta)*12
			query.transform = Transform3D(Basis(Vector3.UP,theta),p+Vector3.UP*1.29)
			if not space.intersect_shape(query,1).is_empty():
				bad += 1
			turns += 1
	for road in graph.roads:
		var line: PackedVector3Array = road.line
		var initial := bad
		for i in range(-2,line.size()+2):
			var k := clampi(i,0,line.size()-1)
			var r := graph.right(line,k)
			var f := Vector3.UP.cross(r)
			var p := line[k]+f*float(i-k)*3
			if i > 0 and i < line.size():
				grade = maxf(grade,absf(p.y-line[i-1].y)/Graph.xy(p-line[i-1]).length())
			for lane: float in [-2.28,2.28]:
				var center := p+r*lane
				query.transform = Transform3D(Basis.looking_at(f),center+Vector3.UP*1.29)
				var obstacles := space.intersect_shape(query,1)
				clearance += 1
				if not obstacles.is_empty():
					if bad < 8:
						print("BLOCK ",center," ",obstacles[0].collider.get_path())
					bad += 1
				for wheel: float in [-.89,.89]:
					var tire := center+r*wheel
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(tire+Vector3.UP*.4,tire-Vector3.UP*.4,1))
					rays += 1
					if hit.is_empty() or hit.normal.y < .98:
						if bad < 8:
							print("MISS ",tire,hit)
						bad += 1
					else:
						max_seam = maxf(max_seam,absf(hit.position.y-p.y))
		print("LINK ",road.a," <> ",road.b," metres=",road.length," problems=",bad-initial)
	var terrain := 0
	for hill in graph.hills:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(hill+Vector3.UP*3,hill-Vector3.UP*5,1))
		if not hit.is_empty() and hit.collider.get_parent().name=="Habitat" and absf(hit.position.y-hill.y)<3.0:
			terrain += 1
	bad += await _street_audit(space)
	print("AUDIT pairs=",routes," directed=",directed," grade=",grade," max_vertical_error=",max_seam," rays=",rays," envelopes=",clearance," failures=",bad," turn_samples=",turns," terrain=",terrain)
	get_tree().quit(0 if routes==42 and directed==16 and bad==0 and grade<.065 and max_seam<.03 and terrain==graph.hills.size() else 1)

func _process(delta: float) -> void:
	if driving:
		var now := Time.get_ticks_usec()
		if last != 0:
			wall.append((now-last)*.001)
			engine.append(delta*1000)
			xs.append(car.global_position.x)
		if _tracing:
			var totals := Profile.take_frame_totals()
			if last != 0 and _phase.size() < 12400:
				_phase.append([car.global_position.x,now-last,_tick_count,
					now-_first_tick if _tick_count else 0,totals])
			_tick_count = 0
		last = now

func _drive(mode: String) -> void:
	var line: PackedVector3Array = graph.roads[0].line
	var i := 0
	var phase := 0
	var grounded := 0
	var error := 0.0
	var max_offset := 0.0
	var start := Time.get_ticks_msec()
	var finish: Vector3 = graph.sites[Graph.PORT]
	var road_test := mode in ["road","cockpit"]
	var stopping := false
	driving = mode in ["time","road","cockpit"]
	_probe(true)
	for tick in 11000:
		await get_tree().physics_frame
		var p := car.global_position
		while i < line.size()-1 and line[i+1].x < p.x:
			i += 1
		var to := mini(i+3,line.size()-1)
		var goal := line[to]+graph.right(line,to)*2.25
		if to == line.size()-1:
			goal = finish+Vector3.BACK*2.25
		var d := goal-p
		var yaw := atan2(-d.x,-d.z)
		var turn := clampf(wrapf(yaw-car.rotation.y,-PI,PI)*3.6,-1,1)
		_axis("move_left",turn)
		_axis("move_right",-turn)
		var remaining := finish.x-p.x
		if road_test:
			# Ordinary inputs, cruising at ~115 km/h. Stop with the
			# hatchback's service brakes, taking surface film into account.
			var decel := 9.5*(1.0-.24*float(car.road_wetness))
			stopping = stopping or remaining <= car.speed*car.speed/(2.0*decel)+2.0
			_axis("drive_accelerate",0 if stopping else clampf((32.0-car.speed)*2.0,0,1))
			_axis("drive_brake",1 if stopping else 0)
		else:
			_axis("drive_accelerate",1 if remaining>18 else 0)
			_axis("drive_brake",1 if remaining<=18 else 0)
		if car.is_on_floor():
			grounded += 1
		if p.x > line[0].x and p.x < line[-1].x:
			max_offset = maxf(max_offset,absf((p-line[i]).dot(graph.right(line,i))-2.25))
		if tick%60 == 0:
			tour.refresh()
			error = maxf(error,((tour.marker-tour.ORIGIN)/tour.SCALE).distance_to(Graph.xy(p)))
		if tick%600 == 0:
			print("DRIVE ",tick," ",p," kph=",car.speed_kph()," hp=",car.condition)
		if mode == "capture":
			if phase==0 and p.x > 760:
				await _still("span")
				phase += 1
			elif phase==1 and p.x > 1690:
				await _map("atlas-span")
				phase += 1
			elif phase==2 and p.x > 3260:
				await _still("port")
				phase += 1
		if remaining<18 and absf(car.speed)<.1:
			driving = false
			_probe(false)
			for action in ["move_left","move_right","drive_accelerate","drive_brake"]:
				Input.action_release(action)
			print("ARRIVAL ",p," ticks=",tick+1," grounded=",grounded," wall_ms=",Time.get_ticks_msec()-start," lateral_m=",max_offset," marker_m=",error," condition=",car.condition)
			if mode == "cockpit":
				print("DRIVER MIRROR frames=",car.driver_station.mirror_frames)
			if mode in ["time","road","cockpit"]:
				var trace := FileAccess.open(output+"frames.csv",FileAccess.WRITE)
				trace.store_line("frame,x,wall_ms,engine_ms")
				for j in wall.size():
					trace.store_line("%d,%.3f,%.3f,%.3f" % [j,xs[j],wall[j],engine[j]])
				trace.close()
			var save_key := InputEventKey.new()
			save_key.physical_keycode = KEY_F5
			save_key.keycode = KEY_F5
			save_key.pressed = true
			Input.parse_input_event(save_key)
			await get_tree().process_frame
			await get_tree().process_frame
			var saved: Dictionary = tour.world.session.read_snapshot()
			var identity_ok: bool = saved.get("driving_loan")=="kite_rs" if road_test else saved.get("occupied_car")==0
			if p.distance_to(finish)>15 or max_offset>1.6 or error>.01 or car.condition<99 or not identity_ok:
				_fail("Drive/save")
				return
			if mode == "capture":
				for frame in 15:
					await get_tree().physics_frame
				await _still("arrival")
				await _map("atlas-arrival")
			print("DRIVE SAVE PASS")
			get_tree().quit()
			return
		if tick > 200 and remaining > 18 and absf(car.speed)<.3:
			break
	for contact in car.get_slide_collision_count():
		var collision := car.get_slide_collision(contact)
		print("CONTACT ",collision.get_collider().get_path()," normal=",collision.get_normal())
	_fail("Drive failed "+str(car.global_position))

func _axis(action: String,value: float) -> void:
	if value > 0:
		Input.action_press(action,value)
	else:
		Input.action_release(action)

func _map(label: String) -> void:
	for opened in [true,false]:
		var key := InputEventKey.new()
		key.keycode = KEY_M
		key.physical_keycode = KEY_M
		key.pressed = true
		Input.parse_input_event(key)
		await get_tree().process_frame
		var release := key.duplicate() as InputEventKey
		release.pressed = false
		Input.parse_input_event(release)
		await get_tree().process_frame
		if tour.opened != opened:
			_fail("Map key failed")
			return
		if opened:
			await _still(label)

func _still(label: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	print("STILL ",label," ",tour.actor().global_position," ",image.save_png(output+label+".png"))

# Fixed-station landscape review only. Never used in drive or timing mode.
func _habitat_views() -> void:
	var world: Node3D = tour.world
	world.day_night.paused = true
	for spec in [
		["departure",0,-1,17.35,.0,.21],
		["foreshore",0,.019,16.2,-.44,.19],
		["sound",0,.164,17.55,.28,.26],
		["inlet",0,.805,16.8,-.14,.255],
		["freight",0,.961,18.76,.0,.21],
		["north",1,.865,15.8,.03,.21],
		["redwood",1,.989,17.55,.0,.21],
		["saltmere",2,.946,17.8,.45,.24],
		["pass",6,.36,16.4,.08,.195],
		["viaduct",5,.58,17.4,.14,.2],
		["orchard",5,.925,17.65,-.13,.21],
		["bank",0,.023,17.6,-1.29,.24]]:
		var line: PackedVector3Array = graph.roads[spec[1]].line
		var i := roundi(float(spec[2])*(line.size()-1))
		if i >= 0:
			var right := Graph.right(line,i)
			var f := Vector3.UP.cross(right)
			car.global_position = line[i]+right*2.25+Vector3.UP*.88
			car.rotation.y = atan2(-f.x,-f.z)
		world.day_night.set_hour(float(spec[3]))
		world.yaw = car.rotation.y+float(spec[4])
		world.pitch = float(spec[5])
		world._snap_camera()
		for frame in 40:
			await get_tree().physics_frame
		tour.refresh()
		world._snap_camera()
		print("VIEW ",spec[0]," hour=",world.day_night.hour," camera=",world.camera.global_position," calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," VRAM=",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
		await _still(spec[0])
	print("HABITAT PASS")
	get_tree().quit()

func _press(key: Key, pad := -1) -> void:
	for down in [true,false]:
		if pad >= 0:
			var button := InputEventJoypadButton.new()
			button.button_index = pad as JoyButton
			button.pressed = down
			Input.parse_input_event(button)
		else:
			var event := InputEventKey.new()
			event.keycode = key
			event.physical_keycode = key
			event.pressed = down
			Input.parse_input_event(event)
		await get_tree().process_frame

func _fleet(mode: String, restored: bool) -> void:
	var pool: Control = tour.motor_pool
	var world: Node3D = tour.world
	var cars := preload("res://scripts/road_car_catalog.gd").POOL.keys()
	if mode == "recall":
		if not restored or car.get("model_id") != cars[-1] or not car.get("occupied"):
			_fail("Loan identity on restore")
			return
		var snapshot: Dictionary = world.session.read_snapshot()
		for id: String in ["starter"]+cars:
			var stored: Array = snapshot.cars[0].position if id=="starter" else snapshot.motor_pool[id].position
			var vehicle: CharacterBody3D = world.cars[0] if id=="starter" else pool.pool[id]
			if not vehicle.is_on_floor() or vehicle.global_position.distance_to(Vector3(stored[0],stored[1],stored[2]))>.15:
				_fail("Displaced on load "+id+" "+str(vehicle.global_position))
				return
		await _press(KEY_E)
		for i in 14:
			await get_tree().physics_frame
		if world.current_car != null or not world.player.is_on_floor() or car.driver_station.first_person or not world.player.visual.visible:
			_fail("Exit after restore")
			return
		await _press(KEY_E)
		if world.current_car != car:
			_fail("Re-entry after restore")
			return
		await _press(KEY_F1)
		var starter: CharacterBody3D = world.cars[0]
		print("RECALL check visible=",pool.visible," floor=",starter.is_on_floor()," pos=",starter.global_position," ready=",pool._can_change()," fits=",pool._fits(starter,car)," parked=",pool._fits(car,starter)," health=",starter.condition)
		await _press(KEY_G)
		for tick in 6:
			await get_tree().physics_frame
		if world.current_car!=world.cars[0] or not world.cars[0].is_on_floor():
			print("RECALL current=",world.current_car," starter=",starter," floor=",starter.is_on_floor()," visible=",pool.visible," pending=",pool.pending)
			_fail("Return starter")
			return
		print("RECALL PASS ",car.get("model_id")," returned starter at ",world.current_car.global_position)
		get_tree().quit()
		return
	if restored or pool.pool.size()!=7 or world.cars.size()!=19:
		_fail("Use a fresh QA profile with the complete fleet")
		return
	world.day_night.paused = true
	world.day_night.set_hour(16.15)
	var here := car.global_transform
	var camera: Camera3D
	if mode=="proving":
		# A close neighbour must prevent a swap without moving either car.
		# The short hatch fits 4.48 m ahead of the starter, but overlaps
		# the longer van's nose. Wait for the physics server to sync it.
		var obstruction: CharacterBody3D = pool.pool[cars[0]]
		var parked := obstruction.global_transform
		obstruction.global_transform = here.translated_local(Vector3(0,0,-4.48))
		for i in 4:
			await get_tree().physics_frame
		if pool._fits(pool.pool[cars[-1]],car):
			_fail("Exchange through neighbour")
			return
		await _press(KEY_F1)
		await _press(KEY_UP)
		await _press(KEY_ENTER)
		for i in 4:
			await get_tree().physics_frame
		if world.current_car != car or pool.pool[cars[-1]].global_position.distance_to(here.origin)<100:
			_fail("Blocked exchange moved a car")
			return
		obstruction.global_transform = parked
		for i in 4:
			await get_tree().physics_frame
		var legacy: Dictionary = world._capture_snapshot()
		legacy.erase("motor_pool")
		if not world.session.is_valid_snapshot(world.session.make_snapshot(legacy)):
			_fail("Pre-fleet Assembly save")
			return
		await _press(KEY_F1)
		await _press(KEY_DOWN)
		await _press(KEY_ESCAPE)
		if pool.visible or world.current_car != car or car.global_position.distance_to(here.origin)>.05:
			_fail("Cancel changed the world")
			return
	if mode=="fleet":
		camera = Camera3D.new()
		camera.fov = 39
		world.add_child(camera)
		camera.make_current()
	for id: String in cars:
		var pad: bool = id == cars[1]
		await _press(KEY_F1,JOY_BUTTON_RIGHT_STICK if pad else -1)
		if not pool.visible:
			_fail("Showroom did not open for "+id)
			return
		if id!=cars[0]:
			await _press(KEY_DOWN,JOY_BUTTON_DPAD_DOWN if pad else -1)
		if mode=="fleet" and id==cars[1]:
			await _still("showroom")
		await _press(KEY_ENTER,JOY_BUTTON_A if pad else -1)
		for tick in 12:
			await get_tree().physics_frame
		car = world.current_car
		if car==null or car.get("model_id")!=id or not car.is_on_floor() or car.global_position.distance_to(here.origin)>.25:
			print("POOL ",pool.index," ",pool.visible," here=",car.global_position," model=",car.get("model_id")," msg=",world.get("message"))
			_fail("Exchange failed "+id)
			return
		var finish := car.get_node_or_null("RoadCarVisual/Coachwork/FinishPack") as MeshInstance3D
		if not finish or not finish.mesh or not finish.mesh.get_surface_count():
			_fail("Missing fitted hardware "+id)
			return
		if id!="cinder_r9" and not car.has_node("RoadCarVisual/RoadContactOcclusion"):
			_fail("No supported contact patch "+id)
			return
		var rig: Skeleton3D = world.player.visual.skeleton
		for bone in rig.get_bone_count():
			if "head" in rig.get_bone_name(bone).to_lower():
				var local := car.to_local(rig.to_global(rig.get_bone_global_pose(bone).origin))
				if id != "vesper_v2" and local.y+.825+.227 > float(car.specification.body.y):
					_fail("Driver above roof on "+id)
					return
				print("RIDER ",id," head=",local," height_m=",local.y+.825," roof_m=",car.specification.body.y)
				break
		var state: Dictionary = world._capture_snapshot()
		var unknown := state.duplicate(true)
		unknown.driving_loan = "forged_id"
		if world.session.is_valid_snapshot(world.session.make_snapshot(unknown)):
			_fail("Accepted missing loaner")
			return
		if state.occupied_car!=-1 or state.driving_loan!=id or state.cars.size()!=12 or state.motor_pool.size()!=7 or not world.session.is_valid_snapshot(world.session.make_snapshot(state)):
			_fail("Snapshot "+id)
			return
		if mode=="fleet":
			world.day_night.set_hour(15.3)
			world.camera.make_current()
			await _press(KEY_V,JOY_BUTTON_DPAD_LEFT if pad else -1)
			for tick in 8:
				await get_tree().physics_frame
			if not world._cockpit_camera_active or not car.driver_station.first_person:
				_fail("Driver camera "+id)
				return
			await _still(id+"-cabin")
			world.day_night.set_hour(22.25)
			for tick in 16:
				await get_tree().physics_frame
			await _still(id+"-dash")
			if car.driver_station.mirror_frames<1:
				_fail("No mirror update for "+id)
				return
			await _press(KEY_V)
			if car.driver_station.first_person or not world.player.visual.visible:
				_fail("Chase restore "+id)
				return
			camera.make_current()
			for view in ["front","rear","night"]:
				var front: bool = view!="rear"
				world.day_night.set_hour(22.25 if view=="night" else (15.3 if front else 19.52))
				var dimensions: Vector3 = car.get("specification").body
				var offset := Vector3(-.765,.235,-.92) if front else Vector3(.68,.25,.97)
				camera.global_position = car.to_global(offset*(dimensions.z*1.06))
				camera.look_at(car.to_global(Vector3.UP*(dimensions.y*.48-.825)))
				for tick in 12:
					await get_tree().physics_frame
				await _still(id+"-"+view)
				print("REVIEW ",id," ",world.day_night.hour," VRAM=",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
		else:
			await _press(KEY_V,JOY_BUTTON_DPAD_LEFT if pad else -1)
			if not car.driver_station.first_person or world.player.visual.visible:
				_fail("Cabin toggle "+id)
				return
			await _press(KEY_E)
			for i in 14:
				await get_tree().physics_frame
			if world.current_car != null or not world.player.is_on_floor() or car.driver_station.first_person or not world.player.visual.visible:
				_fail("Grounded exit "+id)
				return
			await _press(KEY_E)
			if world.current_car!=car:
				_fail("Reenter "+id)
				return
			await _press(KEY_V)
			Input.action_press("drive_accelerate")
			for tick in 120:
				await get_tree().physics_frame
			Input.action_release("drive_accelerate")
			var top: float = car.speed
			var display: Vector4 = car.driver_station.readout
			print("DISPLAY ",id," km/h RPM gear minute=",display)
			if absf(top*3.6-display.x)>2.0 or display.y<=850 or display.z<1 or display.z>9:
				_fail("Instruments under load "+id)
				return
			var brake_point := car.global_position
			Input.action_press("drive_brake")
			for tick in 180:
				await get_tree().physics_frame
				if absf(car.speed)<.01:
					break
			Input.action_release("drive_brake")
			print("TEST ",id," 120_ticks_mps=",top," brake_m=",car.global_position.distance_to(brake_point)," condition=",car.condition)
			if top<5 or absf(car.speed)>.1 or car.condition<99:
				_fail("Acceleration/braking "+id)
				return
			Input.action_press("drive_reverse")
			for tick in 28:
				await get_tree().physics_frame
			Input.action_release("drive_reverse")
			if car.speed>=-.18 or car.driver_station.readout.z!=10:
				_fail("Reverse indicator "+id)
				return
			Input.action_press("drive_brake")
			for tick in 90:
				await get_tree().physics_frame
				if absf(car.speed)<.01:
					break
			Input.action_release("drive_brake")
			await _press(KEY_V)
			if car.driver_station.first_person or car.driver_station._feed!=null:
				_fail("Driver mirror still active "+id)
				return
			car.global_transform = here
			car.velocity = Vector3.ZERO
			car.reset_physics_interpolation()
			for tick in 8:
				await get_tree().physics_frame
	if mode=="proving":
		await _press(KEY_F5)
		var saved: Dictionary = world.session.read_snapshot()
		if saved.get("driving_loan","")!=cars[-1]:
			_fail("Loan save")
			return
		print("PROVING PASS")
	else:
		# Test the game weather transition, including the normal film ramp.
		world.day_night.set_hour(22.25)
		if not world.day_night.set_weather("rain"):
			_fail("Rain preset unavailable")
			return
		for tick in 135:
			await get_tree().physics_frame
		for id in cars:
			await _press(KEY_F1)
			await _press(KEY_DOWN)
			await _press(KEY_ENTER)
			for tick in 10:
				await get_tree().physics_frame
			car = world.current_car
			if car.model_id!=id or car.road_wetness<.70 or car.hero_visual.get_motion_state().live_beams!=2:
				_fail("Wet headlight check "+str(id))
				return
			var bounds: Vector3 = car.specification.body
			camera.global_position = car.to_global(Vector3(.93,.136,-.85)*bounds.z*1.08)
			camera.look_at(car.to_global(Vector3(0,bounds.y*.44-.825,-.24)))
			await _still(id+"-rain")
			world.camera.make_current()
			await _press(KEY_V)
			for step in 75:
				await get_tree().physics_frame
				if car.driver_station.sweep>.48:
					break
			if car.driver_station.sweep<=.48:
				_fail("Wiper parked in rain "+str(id))
				return
			await _still(id+"-sweep")
			await _press(KEY_V)
			camera.make_current()
			print("WET ",id," film=",car.road_wetness)
		world.camera.make_current()
		await _press(KEY_V)
		Input.action_press("drive_accelerate")
		for tick in 128:
			await get_tree().physics_frame
		Input.action_release("drive_accelerate")
		await _still(str(car.model_id)+"-drive")
		print("FLEET PASS")
	get_tree().quit()

func _fail(reason: String) -> void:
	push_error(reason)
	get_tree().quit(1)
