extends SceneTree
const Service = preload("res://scripts/civic_patrol_service.gd")

func _initialize() -> void:
	create_timer(35.0, true, false, true).timeout.connect(func() -> void: quit(1))
	call_deferred("_verify")

func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error("CIVIC_PATROL: " + message)
		quit(1)
	return ok

func _verify() -> void:
	var s = Service.new()
	var request := {"id":"CIV-000001", "state":"ACTIVE", "point":Vector3.ONE}
	if not _check(s.claim(request,"PATROL-01") and not s.claim(request,"PATROL-02"), "single claim"):
		return
	s.tick(5.0,false)
	if not _check(s.task["phase"] == "EN_ROUTE", "no fabricated arrival"):
		return
	s.tick(1.0,true)
	s.tick(6.0,true)
	if not _check(s.task.is_empty() and s.history()[0]["outcome"] == "COMPLETED" and not s.claim(request,"PATROL-01"), "service dwell and deduplication"):
		return
	request["id"] = "CIV-000002"
	s.claim(request,"PATROL-02")
	s.tick(Service.MAX_TRAVEL_SECONDS,false)
	if not _check(s.history()[-1]["outcome"] == "EXPIRED", "travel timeout"):
		return
	s.restore(JSON.parse_string(JSON.stringify(s.snapshot())))
	if not _check(not s.claim(request,"PATROL-02") and s.task.is_empty(), "safe reload"):
		return
	request["id"] = "CIV-000003"
	if not _check(s.claim(request,"PATROL-01"), "new incident after reload"):
		return
	s.tick(1.0,true)
	s.tick(2.0,true)
	s.tick(0.1,false)
	s.tick(6.0,true)
	if not _check(s.task.is_empty() and s.history()[-1]["outcome"] == "INTERRUPTED" and not s.claim(request,"PATROL-02"), "departure interrupts dwell immediately; no false completion"):
		return
	var late = Service.new()
	request["id"] = "CIV-000004"
	if not _check(late.claim(request,"PATROL-01"), "late arrival fixture claim"):
		return
	late.tick(Service.MAX_TRAVEL_SECONDS - 1.0,false)
	late.tick(2.0,true)
	if not _check(late.task.is_empty() and late.history()[-1]["outcome"] == "EXPIRED" and not late.claim(request,"PATROL-02"), "late arrival cannot resurrect expired service"):
		return
	request["id"] = "CIV-000005"
	if not _check(late.claim(request,"PATROL-01"), "deadline boundary fixture claim"):
		return
	late.tick(Service.MAX_TRAVEL_SECONDS,true)
	if not _check(late.task.is_empty() and late.history()[-1]["outcome"] == "EXPIRED", "exact deadline expires before arrival"):
		return
	request["id"] = "CIV-000006"
	if not _check(late.claim(request,"PATROL-01"), "timely arrival fixture claim"):
		return
	late.tick(Service.MAX_TRAVEL_SECONDS - 0.5,true)
	if not _check(late.task.get("phase") == "SERVICING", "arrival before deadline remains valid"):
		return
	late.tick(Service.SERVICE_SECONDS,true)
	if not _check(late.task.is_empty() and late.history()[-1]["outcome"] == "COMPLETED", "timely arrival receives full service dwell"):
		return
	var scene: PackedScene = load("res://scenes/main.tscn")
	var world: Node3D = scene.instantiate()
	root.add_child(world)
	await process_frame
	world.set_physics_process(false)
	var ledger = world.get("ambient_civic")
	var dispatch = world.get("dispatch")
	var service = world.get("civic_patrol_service")
	# Check the final lane from both directions at every registered curb.
	var planner = preload("res://scripts/police_drive.gd").new()
	var sites: Array = ledger.get("_sites")
	if not _check(not sites.is_empty(), "civic sites"):
		return
	for site in sites:
		var target := Vector2(site.point.x, site.point.z)
		for start in [Vector2(-54.75, -54.75), Vector2(170.75, 170.75), target + Vector2.RIGHT * 8, target - Vector2.RIGHT * 8]:
			planner.route_to_civic_curb(start, target)
			if not _check(planner.path.size() > 1 and planner.path[-1].is_equal_approx(target) and planner.path[-2].x < target.x, "wrong side at " + str(site.site_id)):
				return
	ledger.restore({})
	ledger.advance(25.0)
	world.call("_update_civic_patrols",1.0)
	var patrol: CharacterBody3D = world.get("_civic_patrol")
	if not _check(is_instance_valid(patrol) and service.task["phase"] == "EN_ROUTE" and patrol.get("police_destination") == service.task["point"] and not bool(patrol.get("police_priority")), "real existing cruiser assignment"):
		return
	var goal: Vector3 = service.task["point"]
	# Controlled fixture, not proof of native driving to the location.
	patrol.set_physics_process(false)
	# A stationary unit on the opposite lane cannot serve the address.
	patrol.global_position = goal - Vector3(0,0,6.5)
	patrol.set("speed", 0.0)
	var opposite: Array[Vector2] = [Vector2(goal.x, goal.z - 6.5)]
	patrol.get("drive_policy").path = opposite
	world.call("_update_civic_patrols", 0.1)
	if not _check(service.task["phase"] == "EN_ROUTE" and not patrol.get("civic_service_hold"), "wrong curb arrival"):
		return
	patrol.global_position = goal
	patrol.set("speed",0.0)
	var policy = patrol.get("drive_policy")
	var fixture_path: Array[Vector2] = [Vector2(goal.x,goal.z)]
	policy.path = fixture_path
	policy.destination = Vector2(goal.x,goal.z)
	policy.index = 0
	world.call("_update_civic_patrols",0.1)
	if not _check(service.task["phase"] == "SERVICING" and bool(patrol.get("civic_service_hold")), "observed arrival and dwell"):
		return
	world.call("_update_civic_patrols",6.0)
	if not _check(service.task.is_empty() and not bool(patrol.get("civic_service_hold")) and not (patrol.get("police_destination") as Vector3).is_finite(), "return to routine path"):
		return
	if not _check(float(world.get("heat")) == 0.0 and dispatch.active.is_empty() and (world.get("officers") as Array).is_empty() and (world.get("routine_patrols") as Array).size() == 2, "independent heat and stable fleet"):
		return
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	print("CIVIC_PATROL_SMOKE PASS: assignment, observed arrival fixture, dwell, timeout, reload and unchanged player dispatch")
	quit(0)
