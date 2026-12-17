extends SceneTree
## Native paired camera test. Enter via the project's actual launch scene.
## Timings include first sight of the quay. PNG readbacks happen after timing.
const A = preload("res://scripts/tideway_alignment.gd")
var camera: Camera3D
var folder: String
var pilot := false

func _initialize() -> void:
	call_deferred("_review")

func _review() -> void:
	folder = OS.get_environment("TIDEWAY_OUT")
	if folder.is_empty() or DisplayServer.get_name() == "headless" or not OS.get_user_data_dir().replace("\\","/").contains("quay-placement-audit"):
		quit(2)
		return
	pilot = "--tideway-pilot" in OS.get_cmdline_user_args()
	root.get_node("GameSession").set("boot_menu_shown",true)
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(3)
		return
	# An uncapped intro can draw thousands of frames during the threaded load.
	var deadline := Time.get_ticks_msec()+120000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == "res://scenes/main.tscn":
			break
	var world := current_scene
	if world == null or (world.get_node_or_null("MorrowBayPerimeter/Tideway") != null) != pilot or not world.has_node("CityDetails"):
		push_error("Main handoff or pilot state mismatch after launch")
		quit(4)
		return
	world.set_process(false)
	world.set_physics_process(false)
	var city := world.get_node("CityDetails")
	city.set_process(false)
	var actor: CharacterBody3D = world.get("player")
	actor.global_position = Vector3(-5.4,1.15,-203)
	city.call("set_focus",actor.global_position)
	for layer in ["HUD","GameMenus"]:
		world.get_node(layer).hide()
	world.get("day_night").set("paused",true)
	world.get("day_night").call("set_hour",12.5)
	camera = world.get("camera")
	camera.current = true
	camera.fov = 62.0
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var size := root.size
	print("TIDEWAY pilot=",pilot," viewport=",size," seed=",root.get_node("GameSession").get("world_seed")," renderer=",RenderingServer.get_current_rendering_method())
	var rows := FileAccess.open(folder.path_join("frames.csv"),FileAccess.WRITE)
	rows.store_line("pass,frame,wall_ms,gpu_ms,render_cpu_ms,draws,focused")
	var runs := ["approach_first","approach_repeat"]
	if pilot:
		runs.append_array(["loop_first","loop_repeat"])
	for run: String in runs:
		var samples: Array[float] = []
		var gpu: Array[float] = []
		var above := 0
		var hitch := 0
		var previous := Time.get_ticks_usec()
		for i in 150:
			var u := i/149.0
			if run.begins_with("approach"):
				var eye := Vector3(2,2.25,lerpf(-192,-240,u))
				_look(eye,eye+Vector3(0,-1.45,-16))
			else:
				var s := A.LENGTH*u
				_look(A.point(s,2)+Vector3.UP*2.25,A.point(s+12,2)+Vector3.UP*.8)
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			var ms := (now-previous)*.001
			previous = now
			samples.append(ms)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			above += int(ms > 16.67)
			hitch += int(ms > 33.3)
			rows.store_line("%s,%d,%.3f,%.3f,%.3f,%d,%d" % [run,i,ms,gpu[-1],RenderingServer.viewport_get_measured_render_time_cpu(rid),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),int(DisplayServer.window_is_focused())])
		samples.sort()
		gpu.sort()
		print("TIDEWAY ",run," p50 p95 p99 max >16.67 >33.3 gpu_p95 = ",[samples[74],samples[142],samples[148],samples[149],above,hitch,gpu[142]])
	rows.close()
	var cameras := [
		["market",Vector3(-12,2.1,-203),Vector3(-36,2,-203)],
		["approach",Vector3(2,2.25,-224),Vector3(0,1.45,-255)],
		["overview",Vector3(25,46,-207),Vector3(-29,0,-277)]]
	if pilot:
		cameras.append_array([
			["bend",Vector3(1,4.46,-310),Vector3(-13,4,-329)],
			["landing",Vector3(-26.3,4.35,-322.5),Vector3(-29,5,-340)],
			["shed",Vector3(-31,4.35,-342.7),Vector3(-24,4.2,-338)]])
	for shot: Array in cameras:
		_look(shot[1],shot[2])
		for i in 6:
			await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		print("SHOT ",shot[0]," ",image.get_size())
		if image.save_png(folder.path_join(shot[0]+".png")) != OK:
			quit(5)
			return
	quit(0)

func _look(eye: Vector3, target: Vector3) -> void:
	camera.global_position = eye
	camera.look_at(target)
