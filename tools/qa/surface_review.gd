extends "res://tools/qa/urban_review.gd"
## Native stills and uncapped dwell samples. Keep readback outside timed windows.
const B = Vector3(-145,0,87)
const V = Vector3(-145,0,-87)
const A = Vector3(29,0,145)
const Q = Vector3(29,0,-203)
const H = Vector3(203,0,29)
const STATIONS = [
	["feed",B,Vector3(.55,1.61,-12.35),Vector3(2.1,1.73,-10.94),12.5],
	["bridge",B,Vector3(-.5,1.67,-13.7),Vector3(.25,5.44,-8),12.5],
	["coil",B,Vector3(.12,1.61,-8.66),Vector3(-1.26,1.68,-4.72),22.1],
	["supper",V,Vector3(-.28,1.64,-12.7),Vector3(1.56,1.71,-8.72),22.1],
	["porcelain",V,Vector3(1.18,1.53,-8.23),Vector3(2.85,1.56,-7.5),18.5],
	["street",V,Vector3(5.2,1.68,-21.4),Vector3(10.4,2.9,-14.2),12.5],
	["street-night",V,Vector3(5.2,1.68,-21.4),Vector3(10.4,2.9,-14.2),22.1],
	["refuge",V,Vector3(-.44,1.65,-6.),Vector3(.28,1.8,-14.),22.1],
	["exit",V,Vector3(-.44,1.65,-12.7),Vector3(4.85,1.8,-18.8),22.1],
	["pickup",A,Vector3(.14,1.68,-8.9),Vector3(-.78,1.95,-3.3),22.1],
	["rooms",A,Vector3(.21,1.64,-9),Vector3(1.55,5.4,-4.13),22.1],
	["shelter",Q,Vector3(-.29,1.65,-13.6),Vector3(.96,1.69,-9),22.1],
	["court",H,Vector3(-2,1.63,1.65),Vector3(-9,2.09,-7),18.5],
	["quay-rain",Q,Vector3(-.29,1.65,-13.6),Vector3(.96,1.69,-9),22.1],
	["street-rain",V,Vector3(5.2,1.68,-21.4),Vector3(10.4,2.9,-14.2),12.5],
	["supper-rain",V,Vector3(-.28,1.64,-12.7),Vector3(1.56,1.71,-8.72),22.1],
	["drain-rain",B,Vector3(.35,1.57,-12.7),Vector3(.73,.55,-8.08),18.5]
]
const TIMED = ["coil","supper","pickup","shelter","supper-rain","drain-rain"]
const WALLS = [
	["market-day",V,Vector3(-.28,1.64,-12.7),Vector3(1.56,1.71,-8.72),12.5],
	["menu",V,Vector3(1.92,1.63,-11.33),Vector3(3.25,1.62,-10.54),18.5],
	["late-day",A,Vector3(.14,1.68,-8.9),Vector3(-.78,1.95,-3.3),12.5],
	["show",A,Vector3(-.82,1.64,-6.3),Vector3(-2.5,1.74,-5.49),22.1],
	["harbor-day",Q,Vector3(.72,1.68,-13.3),Vector3(-2.22,1.66,-8.42),12.5],
	["wake",Q,Vector3(-1.58,1.61,-10.16),Vector3(-3.05,1.58,-9.38),22.1],
	["wake-rain",Q,Vector3(-1.58,1.61,-10.16),Vector3(-3.05,1.58,-9.38),22.1]
]
var viewport:RID
var env:Environment

func _drive(film:bool)->bool:
	if film or regional: return false
	lens=Camera3D.new()
	world.add_child(lens)
	lens.make_current()
	lens.fov=63.
	lens.far=world.camera.far
	viewport=root.get_viewport_rid()
	env=world.world_environment.environment
	info["exposure"]=env.tonemap_exposure
	info["tonemap"]=env.tonemap_mode
	info["ssil"]=env.ssil_enabled
	info["sdfgi"]=env.sdfgi_enabled
	info["occlusion"]=root.use_occlusion_culling
	info["volumetric"]=env.volumetric_fog_enabled
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	world.day_night.set_weather("clear")
	var last := Vector3.ZERO
	var walls := "--lining-detail" in OS.get_cmdline_user_args()
	for pose in (WALLS if walls else STATIONS):
		var key:String=pose[0]
		if key in ["quay-rain","wake-rain"] and not await _rain(): return false
		var c:Vector3=pose[1]
		world.day_night.set_hour(pose[4])
		world.player.global_position=c+Vector3(0,1.2,-16.8)
		if key=="exit" or key=="refuge": world.player.global_position=c+Vector3(0,1.2,-3)
		world.player.velocity=Vector3.ZERO
		if c!=last:
			world.city_details.set_focus(c)
			last=c
		lens.global_position=c+pose[2]
		lens.look_at(c+pose[3])
		if not await _collect(key,walls or key in TIMED): return false
		if key=="supper" and not info.ssil:
			env.ssil_enabled=true
			if not await _collect("supper-ssil",true): return false
			env.ssil_enabled=false
	return true

func _collect(key:String,timed:bool)->bool:
	for i in 28: await RenderingServer.frame_post_draw
	if root.get_camera_3d()!=lens: return false
	var rows:=PackedStringArray(["wall,cpu,gpu,draws,objects,static,video,texture,shadow"])
	if timed:
		var then:=Time.get_ticks_usec()
		for i in 120:
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			rows.append("%.3f,%.3f,%.3f,%d,%d,%d,%d,%d,%d"%[(now-then)*.001,
				RenderingServer.viewport_get_measured_render_time_cpu(viewport),RenderingServer.viewport_get_measured_render_time_gpu(viewport),
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),Performance.get_monitor(Performance.MEMORY_STATIC),
				Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
				RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
			then=now
		var stream:=FileAccess.open(out.path_join(key+".csv"),FileAccess.WRITE)
		if not stream: return false
		stream.store_string("\n".join(rows)+"\n")
		stream.close()
	var shot:=root.get_texture().get_image()
	if shot.get_size()!=Vector2i(1920,1080) or shot.save_jpg(out.path_join(key+".jpg"),.975)!=OK: return false
	records[key]={"camera":str(lens.global_transform),"hour":world.day_night.hour,"sky":world.day_night.active_sky_preset(),
		"weather":world.day_night.get_weather(),"film":world.day_night.surface_film(),"ssil":env.ssil_enabled,
		"exposure":env.tonemap_exposure,"fov":lens.fov}
	print("SURFACE ",key," ",records[key])
	return true
