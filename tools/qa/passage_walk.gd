extends "res://tools/qa/urban_review.gd"
## Four real character traversals. The inspection lens rides ahead of the avatar.
const LANES = ["brickwater", "vesper-market", "afterhours", "north-quay"]
const HOURS = {"day":12.5, "dusk":18.5, "night":22.1, "wet":18.5}
const COUNTERS = {"brickwater":Vector2(-1.7,-4.5),"vesper-market":Vector2(2.62,-7.5),
	"afterhours":Vector2(-1.96,-2.5),"north-quay":Vector2(1.92,-9.)}

func _stage(key:String) -> Vector3:
	var site:Array = CITY[key]
	var center := Vector3(site[0]+.5,0,site[1]+.5)*Plan.BLOCK_SIZE
	print(key," ",center," ",Plan.lot_profile(site[0],site[1],0)," ",Plan.lot_profile(site[0],site[1],1))
	world.city_details.set_focus(center)
	world.player.global_position = center+Vector3(0,1.2,-16.6)
	world.player.velocity = Vector3.ZERO
	world.yaw = PI
	world._snap_camera()
	for i in 25: await RenderingServer.frame_post_draw
	return center

func _views() -> bool:
	lens = Camera3D.new()
	world.add_child(lens)
	lens.make_current()
	world.day_night.set_weather("clear")
	for key in LANES:
		var c := await _stage(key)
		for z in [-14,-6,2]:
			if not await _shot(key,str(z),c+Vector3(0,1.77,z),c+Vector3(0,2.98,z+7),12.5):
				return false
	return true

func _drive(film:bool) -> bool:
	lens = Camera3D.new()
	world.add_child(lens)
	lens.make_current()
	lens.fov = 65.
	var viewport := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,not film)
	var index := 0
	world.day_night.set_weather("clear")
	for phase in HOURS:
		if not film and phase != "day": continue
		if phase == "wet" and not await _rain(): return false
		world.day_night.set_hour(HOURS[phase])
		for key in LANES:
			var c := await _stage(key)
			var start:Vector3 = world.player.global_position
			lens.global_position = start+Vector3(0,.66,.74)
			lens.look_at(lens.global_position+Vector3(0,.135,1))
			for i in 15: await RenderingServer.frame_post_draw
			var trace := PackedStringArray(["ms,cpu,gpu,draws,objects,static,video,z,stream_us"])
			var initial := index
			var previous := Time.get_ticks_usec()
			var tick := Engine.get_physics_frames()
			Input.action_press("move_forward",.78)
			while world.player.global_position.z < c.z+4.5 and Engine.get_physics_frames()-tick < 600:
				await process_frame
				lens.global_position = world.player.global_position+Vector3(0,.66,.74)
				if film:
					var target:Vector2 = COUNTERS[key]
					var distance := c.z+target.y-lens.global_position.z
					var turn := smoothstep(-3.,1.,distance)*(1.-smoothstep(1.,6.,distance))
					var rise := smoothstep(-2.,3.7,lens.global_position.z-c.z)
					lens.look_at(lens.global_position+Vector3(signf(target.x)*turn*.84,.135-.19*turn+.55*rise,1.))
				await RenderingServer.frame_post_draw
				if film:
					if root.get_texture().get_image().save_jpg(out.path_join("frame%04d.jpg"%index),.91)!=OK: return false
				else:
					var now := Time.get_ticks_usec()
					trace.append("%.3f,%.3f,%.3f,%d,%d,%d,%d,%.3f,%d"%[(now-previous)*.001,
						RenderingServer.viewport_get_measured_render_time_cpu(viewport),
						RenderingServer.viewport_get_measured_render_time_gpu(viewport),
						Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
						Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
						Performance.get_monitor(Performance.MEMORY_STATIC),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
						world.player.global_position.z,world.city_details.get_streaming_stats().total_build_usec])
					previous = now
				index += 1
			Input.action_release("move_forward")
			var finish:Vector3 = world.player.global_position
			records[phase+key] = {"start":str(start),"end":str(finish),"first":initial,"frames":index-initial,
				"hour":world.day_night.hour,"film":world.day_night.surface_film(),"weather":world.day_night.get_weather()}
			print("WALK ",key," ",records[phase+key])
			if finish.z < c.z+4.5 or absf(finish.x-c.x)>.3 or root.get_camera_3d()!=lens: return false
			if not film:
				var file := FileAccess.open(out.path_join(key+".csv"),FileAccess.WRITE)
				if not file: return false
				file.store_string("\n".join(trace)+"\n")
				file.close()
	return true
