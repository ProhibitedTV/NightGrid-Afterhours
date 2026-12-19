extends "res://tests/north_slip_smoke.gd"
## Native review only. Staged starts, followed by actual fixed-step player input.
const Graph=preload("res://scripts/cascadia_graph.gd")
var lens:=Camera3D.new()
var out:=OS.get_environment("SLIP_OUTPUT")+"/"
var film:bool="--film" in OS.get_cmdline_user_args()
var number:=0

func _run() -> void:
	if not check(OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/north-slip/") and out!="/","isolated profile and SLIP_OUTPUT required"):
		return
	root.borderless=true
	root.size=Vector2i(1920,1080)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	while current_scene==null or not current_scene.has_node("GameMenus"):
		await process_frame
	world=current_scene
	player=world.player
	slip=world.harbor
	world.game_menu.hide_for_game()
	world.day_night.paused=true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await ticks(32)
	print("DISPLAY ",root.size," ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_current_rendering_driver_name()," scale ",root.scaling_3d_scale)
	if not check(root.size==Vector2i(1920,1080) and is_equal_approx(root.scaling_3d_scale,1.),"1080p at native scale required"):
		return
	if "--timing" in OS.get_cmdline_user_args():
		lens.free()
		await timing()
		return
	for node in world.get_children():
		if node is CanvasLayer:
			node.hide()
	world.add_child(lens)
	lens.near=.045
	lens.far=world.camera.far
	lens.current=true
	if world.assembly:
		var line:PackedVector3Array=Graph.new().roads[0].line
		var i:=roundi(.446*(line.size()-1))
		var right:=Graph.right(line,i)
		var eye:=line[i]-right*5.45+Vector3.UP*3.3
		await still("09-bridge",eye,eye+Vector3.UP.cross(right)*34.-right*34.-Vector3.UP*24.,17.55)
		quit()
		return
	await approach(Vector3(43,1.17,-284))
	await ticks(54)
	if not film:
		await still("01-quay",Vector3(45.8,2.0,-283),Vector3(54,-.28,-310),12.)
		await still("02-sunset",Vector3(96,3.4,-328),Vector3(39,2.,-249),18.5)
		await still("03-night",Vector3(65,.76,-311),Vector3(41,1.,-267),22.)
		await still("04-storm",Vector3(88,1.32,-301),Vector3(61,.25,-348),14.,"storm")
		await still("05-ramp",Vector3(47.1,1.72,-260.2),Vector3(53,-.47,-262),15.)
	else:
		world.day_night.set_hour(16.5)
		set_lens(Vector3(70,.84,-312),Vector3(43,.18,-275))
		await clip(132)
		var jet=slip.boats.jet
		var launch:=Vector3(60,Bay.SEA,-292)
		jet.park(launch,-PI*.5)
		await approach(launch+Vector3.BACK*1.57)
		await press(KEY_E)
		if not check(slip.craft==jet,"jet"):
			return
		Input.action_press("drive_accelerate")
		await ticks(64)
		await clip(150,jet,Vector3(-5.8,1.94,3.4))
		Input.action_release("drive_accelerate")
		await press(KEY_H)
		await ticks(12)
	world.day_night.set_hour(16.5)
	var boat=slip.boats.skiff
	var start:=Vector3(61,Bay.SEA,-312)
	boat.park(start,-PI*.5)
	await approach(start+Vector3.BACK*1.8)
	await press(KEY_E)
	if not check(slip.craft==boat,"skiff"):
		return
	slip.basin.time=18.
	Input.action_press("drive_accelerate")
	await ticks(126)
	if film:
		await clip(186,boat,Vector3(-9,3.4,5.3))
	else:
		await ticks(90)
		await shot("06-wake",Vector3(75,2.9,-306.3),Vector3(84,.15,-312))
	Input.action_release("drive_accelerate")
	await press(KEY_H)
	await ticks(10)
	var board=slip.boats.surf
	start=Vector3(93,Bay.SEA,-334)
	board.park(start,PI)
	await approach(start+Vector3.RIGHT*1.3)
	await press(KEY_E)
	if not check(slip.craft==board,"board"):
		return
	slip.basin.time=33.5
	board.speed=2.8
	Input.action_press("move_forward")
	for i in 400:
		await physics_frame
		if slip.catchable():
			break
	print("catch ",board.position," ",slip.basin.time)
	await press(KEY_SPACE)
	Input.action_release("move_forward")
	if not check(slip.craft==board and board.riding,"takeoff"):
		return
	await ticks(14)
	Input.action_press("move_left",.65)
	if film:
		await clip(70,board,Vector3(4.3,1.44,6.4))
	else:
		await ticks(36)
		if not check(slip.craft==board and board.riding,"riding"):
			return
		print("surf ",board.position)
		await shot("07-surf",Vector3(98,1.14,-323.5),Vector3(94,.39,-329.5))
	Input.action_release("move_left")
	if film:
		await clip(98,board,Vector3(4.3,1.44,6.4))
		if not check(slip.craft==board and board.riding,"continuous film carve"):
			return
	await press(KEY_H)
	await ticks(12)
	await approach(Vector3(57,-.7,-262))
	Input.action_press("move_right")
	await ticks(28)
	if not check(slip.swimming,"swim"):
		return
	if film:
		await clip(114,player,Vector3(2.2,.59,2.1))
		world.day_night.set_hour(22.)
		set_lens(Vector3(65,.76,-311),Vector3(41,1.,-267))
		# Let the sky radiance map settle across the staged sunset/night cut.
		await ticks(32)
		await clip(150)
	else:
		await shot("08-swim",Vector3(61,-.24,-259.7),Vector3(58.7,-.45,-262))
		await shot("10-below",Vector3(61,-1.56,-260.4),Vector3(57,-.88,-262))
	Input.action_release("move_right")
	print("SLIP VIEWS PASS ",number)
	quit()

func set_lens(eye:Vector3, aim:Vector3) -> void:
	lens.fov=56.
	lens.global_position=eye
	lens.look_at(aim)

func still(label:String, eye:Vector3, aim:Vector3, hour:float, weather:="clear") -> void:
	world.day_night.set_weather(weather)
	world.day_night.set_hour(hour)
	set_lens(eye,aim)
	if slip:
		slip.basin.time=16.
	await ticks(24)
	await shot(label,eye,aim)

func shot(label:String,eye:Vector3,aim:Vector3) -> void:
	set_lens(eye,aim)
	await RenderingServer.frame_post_draw
	print(label," eye=",eye," aim=",aim," time=",slip.basin.time if slip else 0.," player=",player.position)
	check(root.get_texture().get_image().save_png(out+label+".png")==OK,"save "+label)

func clip(frames:int,subject:Node3D=null,offset:=Vector3.ZERO) -> void:
	var y:float=subject.position.y if subject else 0.
	for i in frames:
		await physics_frame
		if subject:
			y=lerpf(y,subject.position.y,.077)
			var pivot:=Vector3(subject.position.x,y,subject.position.z)
			set_lens(pivot+offset,pivot+Vector3.UP*(.42 if subject!=player else .15))
		await RenderingServer.frame_post_draw
		if not check(root.get_texture().get_image().save_jpg(out+"frame%04d.jpg"%number,.95)==OK,"recording"):
			return
		number+=1

func timing() -> void:
	var viewport:=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	world.day_night.set_hour(16.5)
	for lap in 2:
		var boat=slip.boats.skiff
		var start:=Vector3(61,Bay.SEA,-312)
		boat.park(start,-PI*.5)
		await approach(start+Vector3.BACK*1.8)
		await press(KEY_E)
		if not check(slip.craft==boat,"skiff"):
			return
		await ticks(45)
		slip.basin.time=18.
		var recorder=world.frame_time_recorder
		recorder.begin_capture(0)
		var data:=PackedStringArray(["wall_ms,viewport_cpu_ms,viewport_gpu_ms,video_bytes,calls,pipelines"])
		var t0:=Engine.get_physics_frames()
		var last:=Time.get_ticks_usec()
		Input.action_press("drive_accelerate")
		while Engine.get_physics_frames()-t0<460:
			await process_frame
			if Engine.get_physics_frames()-t0>=365:
				Input.action_release("drive_accelerate")
				Input.action_press("drive_brake")
			var now:=Time.get_ticks_usec()
			data.append("%.3f,%.3f,%.3f,%d,%d,%d"%[(now-last)*.001,RenderingServer.viewport_get_measured_render_time_cpu(viewport),RenderingServer.viewport_get_measured_render_time_gpu(viewport),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW)])
			last=now
		Input.action_release("drive_brake")
		recorder.end_capture()
		recorder.export_csv(out+"recorder%d.csv"%lap)
		var f:=FileAccess.open(out+"lap%d.csv"%lap,FileAccess.WRITE)
		f.store_string("\n".join(data))
		f.close()
		print("lap ",lap," ",data.size()-1," frames ending ",boat.position)
		await press(KEY_H)
		await ticks(15)
	quit()
