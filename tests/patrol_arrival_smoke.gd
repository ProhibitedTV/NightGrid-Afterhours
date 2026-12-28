extends SceneTree
## Real 60 Hz vehicle physics, the live signal clock and the normal clearance
## rays. Only the administrative case clock and a parked obstruction are staged.
const DT = 1.0 / 60.0
var world
var failed := false
var capture := OS.get_environment("NIGHTGRID_PATROL_CAPTURE")
var shot := ""

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		failed = true
		push_error("CURB SERVICE: " + message)
	return ok

func _process(_delta: float) -> bool:
	if not shot.is_empty():
		var label := shot
		shot = ""
		_save(label)
	return false

func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(capture.path_join(label + ".png")) == OK, "save " + label)

func _exercise() -> void:
	var ledger = world.ambient_civic
	var service = world.civic_patrol_service
	for slot in range(1, 201):
		ledger.restore({"minute": slot * ledger.INTERVAL_MINUTES + ledger.QUEUED_MINUTES})
		if ledger.catalog()[-1].site_id == "east_fire":
			break
	world._update_civic_patrols(DT)
	var patrol = world._civic_patrol
	if not check(is_instance_valid(patrol) and service.task.site_id == "east_fire" and service.task.unit_id == "PATROL-01", "real assignment"):
		return
	var goal: Vector3 = service.task.point
	var parked = world.cars[0]
	var original: Transform3D = parked.global_transform
	parked.set_physics_process(false)
	parked.rotation.y = -PI / 2
	parked.global_position = goal - Vector3.UP * .35
	var previous: Vector3 = patrol.global_position
	var stopped := 0
	var servicing := 0
	var max_step := 0.0
	var distance := 0.0
	var departed := false
	var red := false
	var dwell := Vector3.INF
	print("PATROL start ", previous, " goal ", goal)
	for i in 6600:
		await physics_frame
		world._update_civic_patrols(DT)
		var pos: Vector3 = patrol.global_position
		var step := Vector2(pos.x, pos.z).distance_to(Vector2(previous.x, previous.z))
		max_step = maxf(max_step, step)
		distance += step
		previous = pos
		if i % 30 == 0:
			world.city_details.set_focus(pos)
		if i % 300 == 0:
			print("PATROL tick ", i, " at ", pos, " speed ", patrol.speed, " phase ", service.task.get("phase", "RELEASED"))
		if not capture.is_empty():
			world.camera.global_position = pos + Vector3(7.0, 4.5, -8.0)
			world.camera.look_at(pos + Vector3(3.0, .4, 0))
		if i > 180 and pos.x < 0 and patrol.speed < .1:
			red = true
			if i == 900 and not capture.is_empty():
				shot = "signal"
		if service.task.is_empty():
			break
		if not departed:
			if not check(service.task.phase == "EN_ROUTE" and pos.distance_to(goal) > 4.5, "occupied curb"):
				return
			if pos.distance_to(goal) < 12.0 and patrol.speed < .1:
				stopped += 1
				if stopped == 30 and not capture.is_empty():
					shot = "waiting"
				if stopped >= 120:
					# Restore just the obstruction. Never place the responding unit.
					parked.global_transform = original
					departed = true
					print("PATROL cleared bay tick ", i, " gap ", pos.distance_to(goal))
		elif service.task.phase == "SERVICING":
			if servicing == 0:
				dwell = pos
				print("PATROL arrival tick ", i, " at ", pos, " gap ", pos.distance_to(goal))
			servicing += 1
			if servicing == 120 and not capture.is_empty():
				shot = "servicing"
			if not check(pos.distance_to(goal) < 2.0 and patrol.civic_service_hold and absf(patrol.speed) <= 1.0, "actual dwell"):
				return
	check(red and departed and servicing >= 359, "signal, obstruction and service duration")
	check(service.task.is_empty() and service.history().size() == 1 and service.history()[0].outcome == "COMPLETED", "single completion")
	check(world._civic_patrol == null and not patrol.civic_service_hold and not patrol.police_destination.is_finite(), "return to patrol")
	check(distance > 240 and max_step < .17 and patrol.condition == 100.0, "continuous driving")
	check(world.heat == 0 and world.dispatch.active.is_empty() and world.officers.is_empty() and world.routine_patrols.size() == 2, "unchanged player fleet")
	for i in 240:
		await physics_frame
	check(dwell.is_finite() and patrol.global_position.distance_to(dwell) > 2.0, "depart from curb")
	print("PATROL travel ", distance, " max_step ", max_step, " wait_ticks ", stopped, " hold_ticks ", servicing, " returned ", patrol.global_position)

func _run() -> void:
	if not capture.is_empty() and (DisplayServer.get_name() == "headless" or not capture.is_absolute_path() or DirAccess.make_dir_recursive_absolute(capture) != OK):
		quit(1)
		return
	root.get_node("GameSession").boot_menu_shown = true
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.game_menu.hide_for_game()
	world.set_physics_process(false)
	world.set_process(false)
	world.day_night.paused = false
	world.get_node("HUD").hide()
	await _exercise()
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	if not failed:
		print("PATROL ARRIVAL PASS")
	quit(1 if failed else 0)
