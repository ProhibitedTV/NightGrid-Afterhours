extends SceneTree
## Native source QA. Use an isolated profile. No screenshots or disk writes in timed windows.
const Trace = preload("res://tools/qa/tideway_trace.gd")
const Proof = preload("res://scripts/cascadia_proof.gd")
var folder := OS.get_environment("CASCADIA_OUT")
var world: Node
var init := Time.get_ticks_usec()

func _initialize() -> void:
	if not OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/cascadia/people/") or folder.is_empty():
		push_error("Use a private campaign pacing profile")
		quit(1)
		return
	create_timer(210,true,false,true).timeout.connect(func(): quit(1))
	call_deferred("_run")

func _run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	while current_scene == null or not current_scene.has_node("GameMenus"):
		await process_frame
	world = current_scene
	if world.game_menu.is_open():
		world.game_menu.hide_for_game()
	print("ENTRY ",world.scene_file_path," assembly=",world.assembly," profile=",OS.get_user_data_dir(),
		" vsync=",DisplayServer.window_get_vsync_mode()," size=",root.size," max_fps=",Engine.max_fps,
		" scale=",root.scaling_3d_scale," init_ms=",(Time.get_ticks_usec()-init)*.001)
	if world.assembly:
		await _crossing()
		return
	var traffic: Dictionary = world.traffic.snapshot()
	var signals: float = world.signal_controller.elapsed
	world.day_night.paused = true
	world.day_night.set_hour(12.0)
	if "--helix" in OS.get_cmdline_user_args():
		await _helix()
		quit()
		return
	for label in ["first","repeat"]:
		if not await _drive(label,traffic,signals):
			push_error("Campaign route failed")
			quit(1)
			return
	world.queue_free()
	await process_frame
	await process_frame
	quit()

func _helix() -> void:
	var trace := Trace.new()
	trace.initialized = init
	trace.staging = Time.get_ticks_usec()
	world.player.global_position = Vector3(-18.5,1.18,-37)
	world.city_details.set_focus(world.player.global_position)
	world._snap_camera()
	trace.focused = Time.get_ticks_usec()
	trace.start(self,world.player)
	for tick in 245:
		await physics_frame
	trace.input = Time.get_ticks_usec()
	for tick in 600:
		await physics_frame
	print("HELIX walkers=",world.pedestrians.active_positions().size())
	if not trace.finish(folder,Time.get_ticks_usec()):
		push_error("Helix trace truncated")
	world.queue_free()
	await process_frame
	await process_frame

func _crossing() -> void:
	var proof: Proof
	for node in world.find_children("*","Node",true,false):
		if node is Proof:
			proof = node
			break
	if not proof:
		push_error("Start the isolated Cascadia time proof")
		quit(1)
		return
	var trace := Trace.new()
	trace.initialized = init
	trace.staging = Time.get_ticks_usec()
	trace.focused = trace.staging
	trace.start(self,world.current_car)
	while not proof.driving:
		await physics_frame
	trace.input = Time.get_ticks_usec()
	while proof.driving:
		await physics_frame
	if not trace.finish(folder,Time.get_ticks_usec()):
		push_error("Crossing trace truncated")
		quit(1)

func _drive(label: String, traffic: Dictionary, signals: float) -> bool:
	var trace := Trace.new()
	trace.initialized = init
	trace.staging = Time.get_ticks_usec()
	var car: CharacterBody3D = world.cars[0]
	car.global_position = Vector3(1.25,.65,203)
	car.rotation = Vector3.ZERO
	car.velocity = Vector3.ZERO
	car.speed = 0.0
	car.repair()
	if world.current_car == null:
		world.player.global_position = car.global_position + Vector3.RIGHT*2.8
		car.set_meta("claimed",true)
		world._toggle_car()
	if world.current_car != car:
		return false
	world.city_details.set_focus(car.global_position)
	trace.focused = Time.get_ticks_usec()
	world.yaw = 0.0
	world.pitch = .30
	world._snap_camera()
	world.traffic.restore(traffic)
	world.signal_controller.elapsed = signals
	trace.start(self,car)
	for tick in 45:
		await physics_frame
	trace.input = Time.get_ticks_usec()
	Input.action_press("drive_accelerate")
	var districts := {}
	var grounded := 0
	var ticks := 0
	var peak := 0
	while car.global_position.z > -24 and ticks < 1800:
		await physics_frame
		ticks += 1
		grounded += int(car.is_on_floor())
		peak = maxi(peak,car.speed_kph())
		if car.speed_kph() >= 51:
			Input.action_release("drive_accelerate")
		elif car.speed_kph() <= 46:
			Input.action_press("drive_accelerate")
		world.yaw = TAU*clampf((155.0-car.global_position.z)/45.0,0,1)
		districts[world.city_details.get_district_at(car.global_position)] = true
	Input.action_release("drive_accelerate")
	var end := Time.get_ticks_usec()
	var path := folder.path_join(label)
	DirAccess.make_dir_recursive_absolute(path)
	print("DRIVE ",label," end=",car.global_position," peak=",peak," grounded=",grounded,"/",ticks,
		" hp=",car.condition," districts=",districts.keys()," traffic=",world.traffic.get_counts(),
		" walkers=",world.pedestrians.active_positions().size())
	return trace.finish(path,end) and car.global_position.z <= -24 and peak >= 46 and districts.size() >= 3
