extends SceneTree
## Native storyboard from the actual production arrival timeline and camera.
## Fixed timeline steps are for visual evidence, NOT a frame-time benchmark.
const Arrival = preload("res://scripts/synaxis_arrival.gd")
const Office = preload("res://scripts/synaxis_office.gd")
const Menu = preload("res://scripts/game_menu.gd")
const STEP = 1.0 / 30.0
const NAMES = ["street-approach","employee-access","surveillance-ingress","vestibule-turn","aisle-track","ip-security","desk-04","desk-approach","desk-beat"]
var _failed := false
var _records: Array[Dictionary] = []

func _initialize() -> void:
	call_deferred("_capture")

func _fail(reason: String) -> void:
	if _failed:
		return
	_failed = true
	push_error("OPENING_CAPTURE: " + reason)
	quit(1)

func _frame(output: String, filename: String, time: float, office: Node3D, camera: Camera3D, player: Node3D) -> bool:
	await RenderingServer.frame_post_draw
	if _failed:
		return false
	var image := root.get_texture().get_image()
	if image == null or image.get_size() != Vector2i(1920,1080):
		_fail("Capture requires actual 1920x1080 framebuffer")
		return false
	var unique := {}
	for x in range(20):
		for y in range(12):
			unique[image.get_pixel(int(x*1919.0/19.0),int(y*1079.0/11.0)).to_html(false)] = true
	if unique.size() < 20:
		_fail("Nearly blank framebuffer: " + filename)
		return false
	var path := output.path_join(filename)
	if image.save_png(path) != OK:
		_fail("Cannot save " + filename)
		return false
	var camera_at := office.to_local(camera.global_position)
	var actor_at := office.to_local(player.global_position)
	_records.append({"file":filename,"timeline_seconds":time,"width":1920,"height":1080,
		"sha256":FileAccess.get_sha256(path),"bytes":FileAccess.get_file_as_bytes(path).size(),
		"camera_local":[camera_at.x,camera_at.y,camera_at.z],"camera_fov":camera.fov,
		"actor_local":[actor_at.x,actor_at.y,actor_at.z],"gate_open":office.get("_gate_open"),
		"gate_fraction":office.get("_gate_fraction"),"walk_speed_mps":office.call("arrival_walk_speed"),
		"arrival_active":office.call("arrival_active"),"input_blocked":player.get("input_blocked")})
	print("OPENING_CAPTURE FRAME: ", filename)
	return true

func _capture() -> void:
	var output := OS.get_environment("NIGHTGRID_OPENING_CAPTURE_DIR")
	var revision := OS.get_environment("NIGHTGRID_SOURCE_REVISION")
	var adapter := RenderingServer.get_video_adapter_name()
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name().to_lower()!="vulkan" or not adapter.to_lower().contains("nvidia") or not adapter.contains("3060"):
		_fail("Use native RTX 3060 Forward+ Vulkan")
		return
	var sha := RegEx.new()
	sha.compile("^[a-f0-9]{40}$")
	if sha.search(revision)==null or not output.is_absolute_path() or DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output)!=OK:
		_fail("Set exact source revision and new absolute capture directory")
		return
	create_timer(900.0,true,false,true).timeout.connect(func() -> void: _fail("Timed out"))
	var session := root.get_node("GameSession")
	session.set("boot_menu_shown",true)
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	world.set_process(false)
	world.set_physics_process(false)
	var player := world.get("player") as CharacterBody3D
	var camera := world.get("camera") as Camera3D
	var menu := world.get_node("GameMenus")
	var settings: Dictionary = Menu.DEFAULT_SETTINGS.duplicate(true)
	menu.set("settings",settings)
	world.call("_apply_game_settings",settings)
	world.set("gamepad_active",false)
	player.set_physics_process(false)
	world.call("_start_opening_office")
	var office := world.get("_opening_office") as Node3D
	if not is_instance_valid(office) or not office.call("arrival_active") or not player.get("input_blocked"):
		_fail("Actual physical Chapter One arrival failed to start")
		return
	var clock: Node = world.get("day_night")
	clock.set("paused",true)
	camera.make_current()
	if Arrival.SHOTS.size()!=NAMES.size():
		_fail("Storyboard inventory must follow the authored shots")
		return
	var time := 0.0
	var boundary := 0.0
	for i in range(NAMES.size()):
		var duration := float(Arrival.SHOTS[i]["duration"])
		# Capture before the final fade, rather than at a nearly black frame.
		var target := boundary + duration * .5
		while time < target - .000001:
			var delta := minf(STEP,target-time)
			if not office.call("tick_arrival",delta,player,camera,false):
				_fail("Arrival ended before storyboard was complete")
				return
			time += delta
			await process_frame
			if _failed:
				return
		var name := "%02d-%s.png" % [i+1,NAMES[i]]
		if not await _frame(output,name,time,office,camera,player):
			return
		boundary += duration
	# Complete the remaining authored timeline; no custom camera pose.
	while office.call("arrival_active"):
		world.call("_process",STEP)
		time += STEP
		await process_frame
		if _failed or time > boundary+1.0:
			_fail("Arrival failed to complete normally")
			return
	for frame in range(30):
		await process_frame
		await RenderingServer.frame_post_draw
		if _failed:
			return
	# Allow any cinematic reveal to finish before the playable-state frame.
	await create_timer(.65).timeout
	if _failed:
		return
	world.call("_process",0.0)
	if player.get("input_blocked") or player.global_position.distance_to(office.to_global(Office.CUBICLE_POINT))>.05 or int(office.call("objective_stage",0))!=-2:
		_fail("Gameplay handoff did not restore the actual cubicle objective")
		return
	if not await _frame(output,"10-playable-handoff.png",boundary,office,camera,player):
		return
	var report := FileAccess.open(output.path_join("capture.json"),FileAccess.WRITE)
	if report==null:
		_fail("Cannot write provenance")
		return
	report.store_string(JSON.stringify({"source_revision":revision,"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":adapter,"engine":Engine.get_version_info().get("string"),"resolution":[1920,1080],"timeline_step_seconds":STEP,"mode":"storyboard-not-performance","campus_preview":office.has_meta("retained_campus_review"),"campus_shell_sha256":office.get_node("RetainedCampusReview").get_meta("shell_sha256","") if office.has_meta("retained_campus_review") else "","campus_baked_sha256":office.get_meta("baked_campus_review_sha256",""),"hour":clock.get("hour"),"shots":_records},"\t"))
	report.close()
	print("OPENING_CAPTURE PASS: ",_records.size()," production framebuffer captures")
	quit(0)
