extends SceneTree
## Deterministic contract lifecycle on the actual navigation polylines.
## The fixture supplies transforms, not a driving or performance benchmark.
const Taxi = preload("res://scripts/taxi_job.gd")
const Freight = preload("res://scripts/freight_job.gd")
const Trial = preload("res://scripts/driving_trial.gd")
const Roads = preload("res://scripts/street_route.gd")
const DT = 1.0 / 60.0
var world
var car
var failed := false
var capture := OS.get_environment("NIGHTGRID_ROAD_CAPTURE")

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, what: String) -> bool:
	if not ok:
		push_error("ROAD CONTRACTS: " + what)
		failed = true
	return ok

func _view(label: String) -> void:
	if capture.is_empty():
		return
	world.city_details.set_focus(car.global_position)
	world._sync_trial_beacon()
	world._sync_trial_ghost(DT)
	world._update_hud()
	var camera: Camera3D = world.camera
	camera.global_position = car.global_position + Vector3(4, 2.5, 6.5)
	camera.look_at(car.global_position + Vector3(0, .3, 1.8))
	for frame in 14:
		await RenderingServer.frame_post_draw
	if world.ambient_caption.visible:
		check(world.ambient_caption.size.y < root.get_visible_rect().size.y * .3, "bounded short caption " + label)
	check(root.get_texture().get_image().save_png(capture.path_join(label + ".png")) == OK, label)

func _press() -> void:
	var event := InputEventAction.new()
	event.action = "interact"
	event.pressed = true
	world._unhandled_input(event)

func _park(action: String, at: Vector2) -> bool:
	world.ambient_caption.clear()
	var menu = world.game_menu
	menu.open_pause()
	menu._choice("phone")
	menu._choice("phone_app_opportunities")
	if not check(menu.get_buttons().has(action), "listing " + action):
		return false
	menu._choice(action)
	if not check(not paused and world.navigation_waypoint == at, "exact road stop " + action):
		return false
	car.global_position = Vector3(at.x, .8, at.y)
	car.rotation.y = -PI / 2
	car.speed = 0.0
	car.condition = 100.0
	world.city_details.set_focus(car.global_position)
	world.player.global_position = car.to_global(Vector3(-2.1, -.65, -.18))
	world._toggle_car()
	return check(world.current_car == car and car.occupied, "enter at " + str(at))

func _passenger(board: bool, offer: Dictionary, label: String) -> bool:
	var last: Vector3 = Taxi.waiting_point(offer) if board else world._taxi_rider.global_position
	var peak := 0.0
	var curb := false
	for i in 1250:
		car.hero_visual.update_motion(0., 0., false, true, false, DT)
		world._update_taxi(DT)
		world._update_taxi_waiting_rider(DT)
		if not board and not world._taxi_rider.is_departing():
			break
		var at: Vector3 = world._taxi_rider.global_position
		peak = maxf(peak, last.distance_to(at))
		last = at
		curb = curb or at.distance_to(Taxi.arrival_point(offer)) < .05
		if i == (190 if board else 80) and not label.is_empty():
			await _view(label)
		if board and world._taxi_rider.is_seated():
			break
	var arrived: bool = world._taxi_rider.is_seated() if board else curb and not world._taxi_rider.visible
	return check(peak < .1 and arrived, "continuous rider " + label + " peak " + str(peak))

func _job(kind: String, run: int) -> void:
	var taxi := kind == "taxi"
	var offer := Taxi.offer(run) if taxi else Freight.offer(run)
	var trip = world.get("_" + kind)
	var prefix := kind + str(run + 1)
	var before: int = world.cash
	if not _park("phone_route_contract:" + kind + ":current", offer.pickup):
		return
	await physics_frame
	world._update_taxi_waiting_rider(DT)
	world._update_hud()
	check(world.hud_jobs.text.contains("pick up passenger" if taxi else "load freight"), "pickup prompt " + prefix)
	await _view(prefix + "-pickup")
	if run == 0:
		for cause in ["cancel", "pursuit", "damage", "exit"]:
			_press()
			if not check(trip.active, "retry " + cause):
				return
			if taxi and not await _passenger(true, offer, ""):
				return
			match cause:
				"cancel":
					_press()
				"exit":
					world._toggle_car()
					check(world.current_car == null and not car.occupied, "free controls")
				"damage":
					car.condition = 18.0
					world.call("_update_" + kind, DT)
					await _view(prefix + "-damage")
					car.condition = 100.0
				"pursuit":
					world.heat = 100.0
					world.call("_update_" + kind, DT)
					world.heat = 0.0
			check(not trip.active and world.cash == before and world.navigation_waypoint == null, "cancel " + cause)
			if cause == "exit" and not _park("phone_route_contract:" + kind + ":current", offer.pickup):
				return
	_press()
	if not check(trip.active and trip.failure_reason.is_empty(), "begin " + prefix):
		return
	if taxi and not await _passenger(true, offer, prefix + "-board"):
		return
	if not check(world.navigation_waypoint == offer.drop, "exact destination " + prefix):
		return
	world._update_hud()
	check(world.hud_objective.text.begins_with("DROP OFF" if taxi else "UNLOAD"), "driving objective " + prefix)
	await _view(prefix + "-loaded")
	var at: Vector2 = offer.pickup
	var route: Array = Roads.plan(at, world.navigation_waypoint).points
	route.append(offer.drop)
	car.speed = 18.0
	for point in route:
		while at != point:
			at = at.move_toward(point, car.speed * DT)
			car.global_position = Vector3(at.x, .8, at.y)
			world.call("_update_" + kind, DT)
			if not check(trip.active, "premature end " + prefix):
				return
	# Supply the time elapsed by the scripted traversal to transient UI.
	world.ambient_caption.clear()
	world.notification_time = 0.0
	car.speed = 0.0
	world.city_details.set_focus(car.global_position)
	await physics_frame
	world._update_hud()
	check(world.hud_jobs.text.contains("drop off passenger" if taxi else "unload freight"), "destination prompt " + prefix)
	await _view(prefix + "-drop")
	_press()
	if not check(not trip.active and world.cash == before + int(offer.reward) and world.navigation_waypoint == null, "settle " + prefix):
		return
	if taxi and not await _passenger(false, offer, prefix + "-exit"):
		return
	check(not world.progression.call("settle_" + kind, run + 1) and world.cash == before + int(offer.reward), "no duplicate " + prefix)
	world._toggle_car()
	check(world.current_car == null and not car.occupied, "exit " + prefix)
	print("ROAD ", prefix, " ", offer.pickup, " to ", offer.drop, " meters ", trip.meters, " paid ", offer.reward)

func _race(brick: bool) -> void:
	var start := Trial.BRICK_START if brick else Trial.START
	var prefix := "brickwater" if brick else "southworks"
	if not _park("phone_route_brickwater" if brick else "phone_route_circuit", start):
		return
	var trial = world._driving_trial
	var before: int = world.cash
	world._sync_trial_beacon()
	check(world._trial_beacon.position == Vector3(start.x, 0, start.y), "beacon")
	await _view(prefix + "-start")
	_press()
	if not check(trial.active, "race start"):
		return
	check(world.navigation_waypoint == trial.gates()[0], "start switches to first gate")
	check(world._capture_snapshot().navigation_waypoint.is_empty(), "no stale gate in save")
	var manual := Vector2(58, 0)
	world.set_navigation_waypoint(manual, false)
	world._update_hud()
	check(world.hud_objective.text.begins_with("GATE 1/") and world.hud_objective.text.ends_with("29m E"),"next gate independent of custom pin")
	_press()
	world._update_hud()
	check(not world.hud_objective.text.begins_with("GATE"), "restore normal objective")
	check(not trial.active and world.navigation_waypoint == manual, "manual route after abandon")
	world.clear_navigation_waypoint()
	_press()
	trial.elapsed = trial.time_limit() - DT * .5
	world._update_driving_trial(DT)
	check(not trial.active and trial.result == "TIME EXPIRED" and world.cash == before, "timeout")
	check(world.navigation_waypoint == null, "timeout clears gate")
	await _view(prefix + "-timeout")
	_press()
	var at := start
	for point in trial.gates():
		check(world.navigation_waypoint == point, "waypoint follows next gate")
		car.speed = 27.0
		while at != point and trial.active:
			at = at.move_toward(point, car.speed * DT)
			car.global_position = Vector3(at.x, .8, at.y)
			world._update_driving_trial(DT)
		car.speed = 0.0
		if trial.index == 1:
			world._update_hud()
			check(world.hud_objective.text.begins_with("GATE 2/"),"advance objective on first split")
			var split: float = trial.pace_split()
			for i in 120:
				world._update_driving_trial(DT)
			check(is_equal_approx(split, trial.pace_split()), "frozen split")
			await _view(prefix + "-split")
	check(trial.result == "COMPLETE" and world.cash == before + trial.reward(), "finish")
	check(world.navigation_waypoint == null, "clear on finish")
	await _view(prefix + "-finish")
	world._toggle_car()
	print("ROAD ", prefix, " gates ", trial.index, " elapsed ", trial.elapsed)

func _run() -> void:
	if not capture.is_empty() and (DisplayServer.get_name() == "headless" or not capture.is_absolute_path() or DirAccess.make_dir_recursive_absolute(capture) != OK):
		quit(1)
		return
	root.get_node("GameSession").boot_menu_shown = true
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.game_menu.hide_for_game()
	world.day_night.paused = true
	world.set_physics_process(false)
	world.set_process(false)
	world.player.set_physics_process(false)
	car = world.cars[0]
	car.set_physics_process(false)
	await process_frame
	for kind in ["taxi", "freight"]:
		for run in 3:
			if not failed:
				await _job(kind, run)
	for brick in [false, true]:
		if not failed:
			await _race(brick)
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	if not failed:
		print("ROAD CONTRACTS PASS")
	quit(1 if failed else 0)
