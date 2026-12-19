extends SceneTree
## Native, isolated campaign or Assembly review. No camera overrides during the
## input-driven laps. Readback and fixed stepping are confined to views/film.
const Plan = preload("res://scripts/world_plan.gd")
const PORT = "ironhaven"
# Block x, z and lot index. Select real walk-in lots, including public rooms.
const CITY = {
	"brickwater":[-3,1,1,"Second Signal"],
	"glassline":[0,-3,1,"Helix Espresso"],
	"vesper-market":[-3,-2,1,"Threadline"],
	"north-quay":[0,-4,0,"Quay Standard"],
	"west-docks":[-4,1,0,"Nine Logistics"],
	"afterhours":[0,2,0,"Nocturne"],
	"horizon-gardens":[3,-1,0,"Eastside Fire 4"],
	"southworks":[-1,3,0,"Municipal Works"]
}
# Inward axis of the first street wall and the real sign at the center bay.
const TOWNS = {
	"ironhaven":[Vector3.BACK,"Port Dispatch"],
	"silica-valley":[Vector3.RIGHT,"Night Clinic"],
	"redwood-heights":[Vector3.FORWARD,"Trail Supply"],
	"ashford":[Vector3.FORWARD,"Campus Books"],
	"saltmere":[Vector3.BACK,"Tide Office"],
	"delta-junction":[Vector3.FORWARD,"Union Hall"]
}
var world
var lens: Camera3D
var out := OS.get_environment("URBAN_OUTPUT")
var records := {}
var regional := "--cascadia-assembly" in OS.get_cmdline_user_args()
var sites: Dictionary
var info := {}

func _initialize() -> void:
	call_deferred("_review")

func _review(in_game := false) -> void:
	var user_dir := OS.get_user_data_dir().replace("\\","/").to_lower()
	if not out.is_absolute_path() or not user_dir.begins_with(out.replace("\\","/").to_lower()+"/roaming/") or not "/qa-output/urban/" in user_dir:
		push_error("Use an isolated urban review profile")
		quit(1)
		return
	var driver := RenderingServer.get_current_rendering_driver_name()
	var method := RenderingServer.get_current_rendering_method()
	if driver != "vulkan" or method != "forward_plus" or DisplayServer.get_name() == "headless":
		push_error("Forward+ Vulkan is required")
		quit(1)
		return
	var started := Time.get_ticks_msec()
	root.borderless = true
	root.size = Vector2i(1920,1080)
	root.get_node("GameSession").set("boot_menu_shown",true)
	if not in_game and change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(2)
		return
	if not in_game:
		await scene_changed
	while current_scene == null or not current_scene.has_node("GameMenus"):
		if Time.get_ticks_msec()-started > 120000:
			quit(3)
			return
		await process_frame
	world = current_scene
	if world.assembly != regional or world.scene_file_path != "res://scenes/main.tscn":
		quit(4)
		return
	if regional:
		sites = world.get_node("MorrowBayPerimeter/Cascadia").graph.sites
	world.game_menu.hide_for_game()
	world.day_night.paused = true
	for node in world.get_children():
		if node is CanvasLayer:
			node.hide()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var env: Environment = world.world_environment.environment
	info = {"ready_ms":Time.get_ticks_msec()-started, "engine":Engine.get_version_info().string,
		"gpu":RenderingServer.get_video_adapter_name(), "driver":driver,"method":method,
		"seed":root.get_node("GameSession").get("world_seed"), "size":str(root.size),
		"scale":root.scaling_3d_scale, "physics_hz":Engine.physics_ticks_per_second,
		"ssr":env.ssr_enabled, "ssao":env.ssao_enabled, "fog":env.fog_enabled,
		"glow":env.glow_enabled, "args":OS.get_cmdline_user_args(), "shots":records}
	if root.size != Vector2i(1920,1080) or not is_equal_approx(root.scaling_3d_scale,1.):
		push_error("Native 1080p required")
		quit(5)
		return
	print("URBAN ",info)
	var ok := false
	if "--urban-views" in OS.get_cmdline_user_args():
		info["jpg_quality"] = .95
		ok = await _views()
	else:
		ok = await _drive("--urban-film" in OS.get_cmdline_user_args())
	var report := FileAccess.open(out.path_join("review.json"),FileAccess.WRITE)
	if not ok or report == null:
		push_error("Urban review incomplete")
		quit(6)
		return
	report.store_string(JSON.stringify(info,"  "))
	report.close()
	print("URBAN REVIEW CAPTURED shots=",records.size())
	quit()

func _rain() -> bool:
	world.day_night.set_hour(22.1 if "--urban-night" in OS.get_cmdline_user_args() else 18.5)
	world.day_night.set_weather("rain")
	for i in 640:
		await RenderingServer.frame_post_draw
		if absf(world.day_night.surface_film()-.74)<.002:
			return true
	return false

func _views() -> bool:
	lens = Camera3D.new()
	world.add_child(lens)
	lens.near = .045
	lens.far = world.camera.far
	lens.make_current()
	# Group wet shots last to use the normal accumulation ramp once per run.
	for wet: bool in [false,true]:
		if wet and not await _rain():
			return false
		for key: String in (TOWNS if regional else CITY):
			var front: Vector3
			var f := Vector3.BACK
			if regional:
				f = TOWNS[key][0]
				front = sites[key] + f*26.52
				if key == PORT:
					front += Vector3(17.21,0,.60)
				var car: CharacterBody3D = world.current_car
				car.global_position = sites[key]-f*10.
				car.global_position.y = 1.
				car.velocity = Vector3.ZERO
				car.set("speed",0.)
			else:
				var a: Array = CITY[key]
				front = Vector3((a[0]+.5)*Plan.BLOCK_SIZE+(-10.5 if a[2]==0 else 10.5),0,
					(a[1]+.5)*Plan.BLOCK_SIZE-Plan.PUBLIC_FACADE_SETBACK)
				var stage := front+Vector3(0,1.15,-1.5)
				world.player.global_position = stage+Vector3(3.25,0,-.7)
				world.player.velocity = Vector3.ZERO
				world.city_details.set_focus(stage)
				if world.city_details.nearby_walk_in(stage)==null or Plan.district_at(front).to_lower().replace(" ","-") != key:
					push_error("Missing physical shop "+key)
					return false
			var s := f.cross(Vector3.UP)
			var eye := front-f*(18. if regional else 16.)+Vector3.UP*1.68
			var aim := front+Vector3.UP*5.2
			if wet:
				if not await _shot(key,"wet",eye,aim,18.5):
					return false
				continue
			for pose: Array in [
				["day",eye,aim,12.5], ["dusk",eye,aim,18.5], ["night",eye,aim,22.1],
				["detail",front-f*3.4+s*1.4+Vector3.UP*1.72,front+Vector3.UP*2.12,12.5],
				["walk",front-f*2.7-s*7.+Vector3.UP*1.73,front-f*1.6+s*6.+Vector3.UP*2.13,16.],
				["driver-height",front-f*(20. if regional else 12.)+s*17.+Vector3.UP*1.34,front-f*8.-s*7.+Vector3.UP*2.,16.],
				["skyline",front-f*37.+s*18.+Vector3.UP*(27. if regional else 68.),front+f*16.+Vector3.UP*5.,16.]]:
				if not await _shot(key,pose[0],pose[1],pose[2],pose[3]):
					return false
			if regional:
				if not await _shot(key,"display",front-f*1.18-s*2.5+Vector3.UP*1.68,front+f*1.6+Vector3.UP*1.50,16.):
					return false
			else:
				world.player.global_position = front+Vector3(0,1.15,3.9)
				world.player.velocity = Vector3.ZERO
				if not await _shot(key,"interior",front+Vector3(1.7,1.78,.68),front+Vector3(-2.3,1.42,3.25),16.):
					return false
			print("URBAN completed dry views ",key)
		if not regional:
			var at := Vector3(9.4,1.15,-12.)
			world.player.global_position = at
			world.player.velocity = Vector3.ZERO
			world.city_details.set_focus(at)
			var suffix := "-wet" if wet else "-dry"
			if not await _shot("exchange","avenue"+suffix,Vector3(0,1.63,11.),Vector3(0,1.,-34.),18.5):
				return false
			if not await _shot("exchange","curb"+suffix,Vector3(6.55,.55,-10.3),Vector3(7.1,.18,-17.),18.5):
				return false
	return records.size() == (54 if regional else 76)

func _shot(key: String,label: String,eye: Vector3,aim: Vector3,hour: float) -> bool:
	world.day_night.set_hour(hour)
	lens.global_position = eye
	lens.look_at(aim)
	lens.fov = 56.
	for i in 16:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var file := key+"-"+label+".jpg"
	if root.get_camera_3d() != lens or image.get_size() != Vector2i(1920,1080) or image.save_jpg(out.path_join(file),.95) != OK:
		return false
	var tag: String = "Central Exchange" if key=="exchange" else (TOWNS[key][1] if regional else CITY[key][3])
	records[file] = {"subject":tag,"eye":[eye.x,eye.y,eye.z],"aim":[aim.x,aim.y,aim.z],
		"fov":lens.fov,"hour":world.day_night.hour,"weather":world.day_night.get_weather(),
		"film":world.day_night.surface_film(),"sky":world.day_night.active_sky_preset()}
	return true

func _drive(film: bool) -> bool:
	# Campaign north through Central Exchange or east into Ironhaven. Teleport
	# only to the start of each lap. Occupied car and camera remain live.
	var car: CharacterBody3D = world.cars[0]
	var start := Vector3(1.85,.86,91.)
	var direction := Vector3.FORWARD
	if regional:
		start = sites[PORT]+Vector3(-88.,1.,2.25)
		direction = Vector3.RIGHT
	var length := 98. if regional else 127.
	var target_speed := 30. if regional and "--urban-fast" in OS.get_cmdline_user_args() else 15.
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,not film)
	if film:
		info["jpg_quality"] = .93
		info["film_fps"] = 30
	for lap in (1 if film else 2):
		world.city_details.set_focus(start)
		car.global_position = start
		car.rotation = Vector3(0,-PI*.5 if regional else 0.,0)
		car.velocity = Vector3.ZERO
		car.set("speed",0.)
		car.call("repair")
		if world.current_car == null:
			world.player.global_position = start+Vector3.RIGHT*2.8
			car.set_meta("claimed",true)
			world._toggle_car()
		if world.current_car != car:
			return false
		world.yaw = car.rotation.y
		world.pitch = .21
		world._snap_camera()
		if lap==0 and not await _rain():
			return false
		for i in 20:
			await physics_frame
		var recorder: RefCounted = world.frame_time_recorder
		var stream: Dictionary = world.city_details.get_streaming_stats()
		var trace := PackedStringArray(["wall_ms,render_cpu_ms,gpu_ms,static_bytes,video_bytes,draws,pipelines,focus,x,z,visible_draws,shadow_draws,visible_objects,shadow_objects,primitives,nodes,process_ms,physics_ms"])
		if not film:
			recorder.call("begin_capture",stream.loads,stream.stage_steps,stream.total_build_usec)
		var frame := 0
		var peak := 0.
		var t0 := Engine.get_physics_frames()
		_lap_started(lap)
		var previous := Time.get_ticks_usec()
		while (car.global_position-start).dot(direction)<length and Engine.get_physics_frames()-t0<780:
			peak = maxf(peak,car.speed)
			if car.get("speed") < target_speed:
				Input.action_press("drive_accelerate")
			else:
				Input.action_release("drive_accelerate")
			await RenderingServer.frame_post_draw
			if film:
				if root.get_texture().get_image().save_jpg(out.path_join("frame%04d.jpg"%frame),.93)!=OK:
					return false
			else:
				var now := Time.get_ticks_usec()
				trace.append("%.3f,%.3f,%.3f,%d,%d,%d,%d,%d,%.3f,%.3f,%d,%d,%d,%d,%d,%d,%.3f,%.3f"%[(now-previous)*.001,
					RenderingServer.viewport_get_measured_render_time_cpu(viewport),
					RenderingServer.viewport_get_measured_render_time_gpu(viewport),
					Performance.get_monitor(Performance.MEMORY_STATIC),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
					Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),
					int(DisplayServer.window_is_focused()),car.global_position.x,car.global_position.z,
					RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
					RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
					RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
					RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
					Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),get_node_count(),
					Performance.get_monitor(Performance.TIME_PROCESS)*1000.,Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.])
				previous = now
			frame += 1
		Input.action_release("drive_accelerate")
		_lap_finished(lap)
		if not film:
			recorder.call("end_capture")
			if str(recorder.call("export_csv",out.path_join("stream%d.csv"%lap))).is_empty():
				return false
			var csv := FileAccess.open(out.path_join("lap%d.csv"%lap),FileAccess.WRITE)
			if csv==null:
				return false
			csv.store_string("\n".join(trace))
			csv.close()
		var travelled := (car.global_position-start).dot(direction)
		info["peak_speed_kph%d"%lap] = peak * 3.6
		info["hour%d"%lap] = world.day_night.hour
		info["lap%d"%lap] = {"frames":frame,"distance_m":travelled,"end":str(car.global_position),
			"condition":car.get("condition"),"weather":world.day_night.get_weather(),"film":world.day_night.surface_film()}
		print("URBAN drive ",info["lap%d"%lap])
		if not film:
			_census(lap)
		if travelled<length or world.current_car!=car:
			return false
	return true

func _lap_started(_lap:int) -> void:
	pass

func _lap_finished(_lap:int) -> void:
	pass

# Sample the live tree outside the recorder. Active material identities are
# an inventory, not a count of GPU descriptor changes.
func _census(lap:int) -> void:
	var materials := {}
	var meshes := 0
	var rooms := 0
	var room_batches := 0
	for node in world.find_children("*","GeometryInstance3D",true,false):
		if node is MeshInstance3D and node.mesh:
			meshes += 1
			for i in node.mesh.get_surface_count():
				var mat = node.get_active_material(i)
				if mat: materials[mat.get_instance_id()] = true
		elif node is MultiMeshInstance3D and str(node.name).begins_with("InteriorBatch"):
			room_batches += 1
			rooms += node.multimesh.instance_count
	info["residency%d"%lap] = {"mesh_nodes":meshes,"mesh_materials":materials.size(),
		"interior_batches":room_batches,"furnishings":rooms}
