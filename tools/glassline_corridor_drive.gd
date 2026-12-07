extends SceneTree
## Matched local in-game drive. Wall-clock render intervals, not GPU-only timings.
const START := Vector3(78.0, .65, -110.75)
const END_X := 159.0
var collecting := false
var previous_usec := 0
var car: CharacterBody3D
var frames: Array[float] = []
var offsets: Array[float] = []

func _initialize() -> void:
	call_deferred("_run")

func _sample() -> void:
	if not collecting:
		return
	var now := Time.get_ticks_usec()
	if previous_usec != 0:
		frames.append((now - previous_usec) / 1000.0)
		offsets.append(car.global_position.x)
	previous_usec = now

func _percentile(values: Array[float], q: float) -> float:
	var a := values.duplicate()
	a.sort()
	return a[clampi(ceili(a.size() * q) - 1, 0, a.size() - 1)]

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("A graphical game run is required to measure rendered frames")
		quit(2)
		return
	var output := OS.get_environment("NIGHTGRID_GLASSLINE_DRIVE_JSON")
	if not output.is_absolute_path() or FileAccess.file_exists(output):
		push_error("Set a new absolute NIGHTGRID_GLASSLINE_DRIVE_JSON")
		quit(2)
		return
	create_timer(90).timeout.connect(func():
		push_error("Drive timed out")
		quit(2))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	await process_frame
	if not world.has_node("GameMenus"):
		quit(2)
		return
	world.get_node("GameMenus").call("hide_for_game")
	world.get_node("HUD").hide()
	world.get_node("SurfaceTraffic").process_mode = Node.PROCESS_MODE_DISABLED
	var city: Node3D = world.get("city_details")
	var player: CharacterBody3D = world.get("player")
	var clock: Node = world.get("day_night")
	car = world.get("cars")[0]
	player.global_position = START + Vector3(0, 0, 2.6)
	city.call("set_focus", START)
	car.global_position = START
	car.rotation.y = -PI * .5
	car.velocity = Vector3.ZERO
	car.set("speed", 0.0)
	car.set_meta("claimed", true)
	world.call("_toggle_car")
	if world.get("current_car") != car:
		push_error("Must use the real player vehicle")
		quit(1)
		return
	clock.set("paused", true)
	clock.call("set_hour", 15.0)
	RenderingServer.frame_post_draw.connect(_sample)
	var results: Array[Dictionary] = []
	var successful := true
	for run in range(2):
		Input.action_release("drive_accelerate")
		car.call("repair")
		car.global_position = START
		car.rotation.y = -PI * .5
		car.velocity = Vector3.ZERO
		car.set("speed", 0.0)
		player.global_position = START
		city.call("set_focus", START)
		world.set("yaw", -PI * .5)
		world.set("pitch", .20)
		world.call("_snap_camera")
		for frame in range(35):
			await RenderingServer.frame_post_draw
		frames.clear()
		offsets.clear()
		previous_usec = 0
		collecting = true
		car.set("speed", 14.0)
		Input.action_press("drive_accelerate")
		var ticks := 0
		var peak := 0.0
		var max_z_error := 0.0
		while ticks < 250 and car.global_position.x < END_X:
			await physics_frame
			ticks += 1
			peak = maxf(peak, float(car.call("speed_kph")))
			max_z_error = maxf(max_z_error, absf(car.global_position.z - START.z))
		Input.action_release("drive_accelerate")
		collecting = false
		var finish := car.global_position
		var full_health := is_equal_approx(float(car.get("condition")), 100.0)
		var ok := finish.x >= END_X and max_z_error < .75 and full_health and frames.size() >= 30
		successful = successful and ok
		results.append({"run": run+1, "pass": ok, "physics_ticks": ticks, "end": str(finish),
			"peak_kph": peak, "health": car.get("condition"), "max_lateral_error_m": max_z_error,
			"rendered_intervals": frames.size(), "p50_ms": _percentile(frames,.5) if not frames.is_empty() else null,
			"p95_ms": _percentile(frames,.95) if not frames.is_empty() else null,
			"p99_ms": _percentile(frames,.99) if not frames.is_empty() else null,
			"above_33_ms": frames.filter(func(m:float): return m > 33.33).size(),
			"intervals_ms": frames.duplicate(), "car_x_m": offsets.duplicate()})
	var pilot := "--glassline-quay-pilot" in OS.get_cmdline_user_args()
	var report := {"pass":successful,"pilot":pilot,"adapter":RenderingServer.get_video_adapter_name(),
		"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"window":str(root.size),"seed":root.get_node("GameSession").get("world_seed"),
		"physics_hz":Engine.physics_ticks_per_second,"ambient_vehicle_traffic":false,
		"route":{"start":str(START),"end_x":END_X,"snapshot_hour":15.0},"runs":results}
	var f := FileAccess.open(output, FileAccess.WRITE)
	if f == null:
		quit(2)
		return
	f.store_string(JSON.stringify(report, "\t"))
	f.close()
	for run in results:
		print("GLASSLINE_DRIVE ", JSON.stringify({"pilot":pilot,"run":run.run,"pass":run.pass,
			"ticks":run.physics_ticks,"p50_ms":run.p50_ms,"p95_ms":run.p95_ms,"p99_ms":run.p99_ms,"health":run.health}))
	quit(0 if successful else 1)
