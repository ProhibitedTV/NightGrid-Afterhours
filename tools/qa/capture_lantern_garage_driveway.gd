extends SceneTree
const GARAGE = preload("res://scripts/starter_garage.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fail(why: String) -> void:
	push_error("LANTERN_DRIVEWAY_CAPTURE: "+why)
	quit(1)

func _run() -> void:
	var out := OS.get_environment("LANTERN_DRIVEWAY_OUT")
	if not OS.get_user_data_dir().contains("lantern-garage-driveway") or DisplayServer.get_name()=="headless" or (
			not out.is_absolute_path() or DirAccess.make_dir_recursive_absolute(out)!=OK):
		_fail("Use graphical mode, an isolated lantern-garage-driveway profile, and absolute output")
		return
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	await process_frame
	world.get_node("GameMenus").call("hide_for_game")
	(world.get_node("HUD") as CanvasLayer).visible = false
	world.set_process(false)
	world.set_physics_process(false)
	(world.get("player") as CharacterBody3D).set_physics_process(false)
	var city: Node3D = world.get("city_details")
	city.call("set_focus",GARAGE.entry())
	var garage := city.call("starter_garage",GARAGE.entry()) as StaticBody3D
	if garage == null:
		_fail("Actual garage not streamed")
		return
	var clock: Node = world.get("day_night")
	clock.call("set_hour",12.0)
	var car: CharacterBody3D = world.call("_garage_vehicle","street:kestrel_01")
	car.global_position = Vector3(-41.85,.745,-165.17)
	car.rotation.y = PI
	car.set_physics_process(false)
	var camera: Camera3D = world.get("camera")
	camera.fov = 62.0
	for view in [
		["approach",Vector3(-43.93,1.76,-168.40),Vector3(-42,0.72,-158.95)],
		["crossing",Vector3(-46.0,3.8,-171.25),Vector3(-39.5,.65,-162.0)],
		["throat",Vector3(-44.10,1.51,-164.0),Vector3(-39.60,0.20,-159.69)]]:
		camera.global_position = view[1]
		camera.look_at(view[2])
		for i in range(4):
			await process_frame
			await RenderingServer.frame_post_draw
		if view[0] == "approach":
			await _measure(out)
		var file := out.path_join("stock-%s.png" % view[0])
		if root.get_texture().get_image().save_png(file)!=OK:
			_fail("Framebuffer save failed")
			return
		print("LANTERN_DRIVEWAY_FRAME ",file," ",FileAccess.get_sha256(file))
	quit(0)

func _measure(out: String) -> void:
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var data := FileAccess.open(out.path_join("frame.csv"),FileAccess.WRITE)
	if data == null:
		_fail("Cannot save timing samples")
		return
	data.store_line("ms,cpu,gpu,draws,vram")
	var last := Time.get_ticks_usec()
	for i in 255:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		if i>=75:
			data.store_line("%.3f,%.3f,%.3f,%d,%d"%[(now-last)*.001,
				RenderingServer.viewport_get_measured_render_time_cpu(viewport),
				RenderingServer.viewport_get_measured_render_time_gpu(viewport),
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)])
		last = now
	data.close()
	RenderingServer.viewport_set_measure_render_time(viewport,false)
