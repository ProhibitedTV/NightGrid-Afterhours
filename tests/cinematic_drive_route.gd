extends SceneTree
## Isolated normal-campaign input replay. Only the walker is staged before boarding.
const Mode = preload("res://scripts/daylight_camera.gd")
var world
var car: CharacterBody3D
var route := [Vector2(-237,-220), Vector2(-236,-224), Vector2(-233,-227.5),
	Vector2(-229,-229.2), Vector2(-218,-229.2), Vector2(-196,-229.2)]
var sampling := false
var intervals := PackedFloat64Array()
var last_frame := 0
var footage := false
var capture_tick := -1
var frame_dir := ""

func _initialize() -> void:
	call_deferred("_run")

func fail(reason: String) -> void:
	push_error(reason)
	quit(1)

func clear_body(tick: int) -> bool:
	for j in car.get_slide_collision_count():
		var hit := car.get_slide_collision(j)
		if hit.get_normal().y < .6:
			fail("CONTACT tick %d at %s with %s" % [tick, car.position, hit.get_collider()])
			return false
	return true

func _process(_delta: float) -> bool:
	if sampling:
		var now := Time.get_ticks_usec()
		if last_frame:
			intervals.append((now - last_frame) * .001)
		last_frame = now
	return false

func press(key: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
		await process_frame

func _run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/cinematic/"):
		fail("Use a disposable qa-output/cinematic profile")
		return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	while current_scene == null or not current_scene.has_node("GameMenus"):
		await process_frame
	world = current_scene
	world.game_menu.hide_for_game()
	if DisplayServer.get_name() != "headless":
		root.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
	car = world.cars[8]
	world.player.global_position = car.to_global(Vector3(-2.1,.24,0))
	world.city_details.set_focus(car.global_position)
	world.day_night.set_hour(16.0)
	for i in 45:
		await physics_frame
	await press(KEY_E)
	if world.current_car != car:
		fail("Stock Cinder boarding failed")
		return
	var cinematic := not "--chase" in OS.get_cmdline_user_args()
	footage = "--frames" in OS.get_cmdline_user_args()
	if footage:
		if DisplayServer.get_name() == "headless" or DirAccess.open("res://").get_space_left() < 1073741824:
			fail("Viewport capture needs a renderer and 1 GiB free")
			return
		frame_dir = ProjectSettings.globalize_path("res://").path_join("qa-output/cinematic/%s-%d") % ["director" if cinematic else "chase", OS.get_process_id()]
		if DirAccess.make_dir_recursive_absolute(frame_dir) != OK:
			fail("Cannot create private frame directory")
			return
		print("FRAMES ",frame_dir)
	await press(KEY_O)
	var mode: Mode = world._daylight
	if not is_instance_valid(mode) or mode.state != Mode.State.EDIT:
		fail("Campaign O entry failed")
		return
	if cinematic:
		await press(KEY_DOWN)
		await press(KEY_ENTER)
		if mode.state != Mode.State.DRIVE:
			fail("Director did not start")
			return
	else:
		await press(KEY_O)
	var segment := 0
	var prior_shot := ""
	var since_cut := 0
	var end_tick := 0
	sampling = true
	print("START ", car.position, " ", RenderingServer.get_video_adapter_name(), " ", root.size)
	for tick in 1800:
		await physics_frame
		end_tick = tick
		if not clear_body(tick):
			return
		var at := Vector2(car.position.x, car.position.z)
		if at.distance_to(route[segment]) < (2.4 if segment < 5 else 3.0):
			segment += 1
			if segment >= route.size():
				break
		var toward: Vector2 = route[segment] - at
		var error := wrapf(atan2(-toward.x,-toward.y) - car.rotation.y, -PI, PI)
		var steering := clampf(-error * 3.2, -1, 1)
		Input.action_press("move_left", maxf(0,-steering))
		Input.action_press("move_right", maxf(0,steering))
		var cruise := 3.0 if segment == 0 else (6.2 if segment <= 3 else 6.5)
		if car.get("speed") < cruise:
			Input.action_press("drive_accelerate", .45)
		else:
			Input.action_release("drive_accelerate")
		if cinematic:
			if not is_instance_valid(mode) or mode.state != Mode.State.DRIVE:
				fail("Director closed at tick %d" % tick)
				return
			var id := "%s fallback=%s" % [Mode.Director.Shot.keys()[mode.director.shot],mode.director.fallback]
			if prior_shot != id:
				print("CUT tick ", tick, " ", id, " previous ticks ", tick - since_cut)
				prior_shot = id
				since_cut = tick
		if footage and tick % 6 == 0:
			capture_tick = tick
			_save_frame.call_deferred(tick)
		if tick % 120 == 0:
			print("ROUTE ",tick," ",car.position," segment ",segment)
	sampling = false
	for action in ["drive_accelerate","move_left","move_right"]:
		Input.action_release(action)
	Input.action_press("drive_brake")
	for i in 80:
		await physics_frame
		if not clear_body(i):
			return
		if footage and i % 6 == 0:
			capture_tick = end_tick + 1 + i
			_save_frame.call_deferred(capture_tick)
	Input.action_release("drive_brake")
	if segment < route.size() or car.get("condition") < 100.0:
		fail("Route incomplete or damaged at %s" % car.position)
		return
	if cinematic:
		await press(KEY_E)
		if world.current_car != null or not world.camera.current or is_instance_valid(world._daylight):
			fail("Vehicle exit restore failed")
			return
	if DisplayServer.get_name() != "headless" and not footage:
		intervals.sort()
		print("FRAME INTERVALS ", intervals.size(), " p95/p99 ms ",
			intervals[floori(.95 * (intervals.size()-1))]," ",intervals[floori(.99 * (intervals.size()-1))])
	print("ROUTE PASS ", car.position)
	quit()

func _save_frame(tick: int) -> void:
	await RenderingServer.frame_post_draw
	if capture_tick != tick:
		return
	var frame := root.get_texture().get_image()
	frame.resize(640,360)
	frame.save_jpg(frame_dir.path_join("frame-%05d.jpg" % tick),.72)
