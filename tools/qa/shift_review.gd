extends "res://tools/qa/surface_review.gd"
## Local-only Forward+ probe. Same campaign, clock, weather and doorway for each variant.
const SITE = Vector3(-87,0,87)
const APPROACH = Vector3(.12,1.72,-10.8)
const LOOK = Vector3(.4,2.32,1.5)
const FRAMES = [
	["noon",12.5,"clear",APPROACH,LOOK],
	["cloud",12.5,"overcast",APPROACH,LOOK],
	["gold",17.65,"clear",APPROACH,LOOK],
	["blue",19.15,"clear",APPROACH,LOOK],
	["night",22.1,"clear",APPROACH,LOOK],
	["shop",22.1,"clear",Vector3(.8,1.65,-4.45),Vector3(-2.65,1.56,-1.75)],
	["door",22.1,"clear",Vector3(.68,1.65,-.64),Vector3(-3.2,1.52,.8)],
	["upper",22.1,"clear",Vector3(.4,1.7,-7.8),Vector3(-.8,5.6,-2.85)],
	["reverse",22.1,"clear",Vector3(-.2,1.66,6.4),Vector3(-.4,2.,-4.3)],
	["detail",14.0,"overcast",Vector3(.2,1.7,-3.9),Vector3(-2.6,2.9,-3.25)],
	["rain",22.1,"rain",APPROACH,LOOK],
	["drain",22.1,"rain",Vector3(.46,.84,-6.8),Vector3(-.44,.3,-2.25)]]

func _drive(film: bool) -> bool:
	var args := OS.get_cmdline_user_args()
	var start := SITE + Vector3(.20,.85,-13.5)
	world.city_details.set_focus(SITE)
	world.player.global_position = start
	world.player.velocity = Vector3.ZERO
	world.yaw = PI
	world.pitch = .21
	world._snap_camera()
	world.day_night.set_hour(22.1)
	world.day_night.set_weather("clear")
	for i in 36: await physics_frame
	var alley := world.city_details.find_child("BrickwaterServiceAlley",true,false) as Node3D
	if not alley or not alley.has_node("BusinessFrontage"): return false
	info["walls"] = [alley.get("left_wall"),alley.get("right_wall")]
	info["vsync"] = DisplayServer.window_get_vsync_mode()
	env = world.world_environment.environment
	viewport = root.get_viewport_rid()
	info["exposure"] = env.tonemap_exposure
	info["tonemap"] = env.tonemap_mode
	info["ssil"] = env.ssil_enabled
	info["shadow_distance"] = world.sun_light.directional_shadow_max_distance
	print("NIGHT SHIFT ",info)
	if film:
		var begin: Vector3 = world.player.global_position
		var frame := 0
		Input.action_press("move_forward",.76)
		while frame < 180 and world.player.global_position.z < SITE.z+6.:
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			if img.save_jpg(out.path_join("frame%04d.jpg"%frame),.93)!=OK: return false
			frame += 1
		Input.action_release("move_forward")
		info["walk"] = [str(begin),str(world.player.global_position),frame]
		print("NIGHT SHIFT WALK ",info["walk"])
		return world.player.global_position.z > SITE.z+2.
	lens = Camera3D.new()
	world.add_child(lens)
	lens.fov = 65.
	lens.far = world.camera.far
	lens.make_current()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	for shot in FRAMES:
		if "--quick-shift" in args and not shot[0] in ["night","shop","rain"]: continue
		world.day_night.set_hour(shot[1])
		if not world.day_night.set_weather(shot[2]): return false
		lens.global_position = SITE+shot[3]
		lens.look_at(SITE+shot[4])
		if shot[2] == "rain":
			for i in 660:
				if absf(world.day_night.surface_film()-.74)<.002: break
				await RenderingServer.frame_post_draw
		if not await _collect(shot[0],true): return false
		if shot[0]=="night" and "--survey-shift" in args:
			preload("res://tools/qa/receiver_survey.gd").capture(alley,out)
		if shot[0]=="night" and "--optics-shift" in args:
			var original := env.tonemap_mode
			for mode in ["TONE_MAPPER_ACES","TONE_MAPPER_AGX"]:
				if not ClassDB.class_has_integer_constant("Environment",mode): continue
				env.tonemap_mode = ClassDB.class_get_integer_constant("Environment",mode)
				if not await _collect(mode.to_lower(),true): return false
			env.tonemap_mode = original
			env.ssil_enabled = true
			if not await _collect("ssil",true): return false
			env.ssil_enabled = info["ssil"]
			if not await _collect("control",true): return false
	return true
