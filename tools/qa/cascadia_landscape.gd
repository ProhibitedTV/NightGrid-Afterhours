extends SceneTree
## QA only. Load the regular title scene, Assembly road graph and car.
const Graph=preload("res://scripts/cascadia_graph.gd")
const Proof=preload("res://scripts/cascadia_proof.gd")
var world
var net
var lens:=Camera3D.new()
var root_dir:=OS.get_environment("CASCADIA_OUT")+"/"
var mode:=OS.get_environment("LAND_PASS")
var viewport:RID
var profile:=PackedStringArray(["frame_ms,cpu_ms,gpu_ms,video_bytes,draws,triangles,pipelines,x,z"])
var poses:Dictionary={}
var pose_path:=ProjectSettings.globalize_path("res://").path_join("qa-output/cascadia/stations.json")
var record:=false
var started:=Time.get_ticks_usec()
var filming:=false
var proof:Proof
var frames:=0
var last:=0

func _initialize() -> void:
	call_deferred("_start")

func _start() -> void:
	if not OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/cascadia/") or root_dir=="/":
		push_error("Use the isolated landscape profile")
		quit(1)
		return
	if DisplayServer.get_name()!="headless":
		root.borderless=true
		root.size=Vector2i(1920,1080)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	while current_scene==null or not current_scene.has_node("MorrowBayPerimeter/Cascadia"):
		await process_frame
	world=current_scene
	net=world.get_node("MorrowBayPerimeter/Cascadia")
	print("LAND READY ms=", (Time.get_ticks_usec()-started)*.001," memory=",OS.get_static_memory_usage()," landscape=",net.habitat.stats)
	if mode=="return":
		lens.free()
		await _return_from_port()
		return
	if mode=="probe":
		lens.free()
		await physics_frame
		await physics_frame
		probe()
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	print("RENDER ",root.size," ",RenderingServer.get_video_adapter_name()," ",RenderingServer.get_current_rendering_driver_name()," ",RenderingServer.get_current_rendering_method()," scale=",root.scaling_3d_scale)
	if root.size!=Vector2i(1920,1080) or root.scaling_3d_scale!=1.:
		quit(1)
		return
	viewport=root.get_viewport_rid()
	world.day_night.paused=true
	if mode=="drive" or mode=="film":
		lens.free()
		var tour=world.find_child("Assembly",true,false)
		for child in tour.get_children():
			if child is Proof:
				proof=child
		if proof==null:
			push_error("Missing active drive")
			quit(1)
			return
		if mode=="film":
			filming=true
			RenderingServer.frame_post_draw.connect(movie)
		else:
			RenderingServer.viewport_set_measure_render_time(viewport,true)
			process_frame.connect(trace)
		return
	for layer in world.find_children("*","CanvasLayer",true,false):
		layer.hide()
	world.add_child(lens)
	lens.make_current()
	lens.near=.07
	lens.far=16000.
	lens.fov=60.
	record=not FileAccess.file_exists(pose_path)
	if not record:
		poses=JSON.parse_string(FileAccess.get_file_as_string(pose_path))
	# Survey plate only. Disable atmospheric extinction for this one 8 km view.
	var env:Environment=world.world_environment.environment
	var fog:=env.fog_enabled
	env.fog_enabled=false
	lens.near=5.
	lens.fov=83.
	await shot("00-state",Vector3(3000,8100,3010),Vector3(3000,0,1280),12.0)
	lens.near=.07
	lens.fov=60.
	env.fog_enabled=fog
	for spec in [
		["01-morrow",0,.046,-1],["02-ironhaven",0,.977,1],
		["03-redwood",1,.975,1],["04-saltmere",2,.978,1],
		["05-silica",3,.978,1],["06-ashford",4,.966,1],["07-delta",7,.981,1]]:
		await road_view(spec[0],spec[1],spec[2],spec[3],13.,0.,15.6)
	await road_view("08-headland",0,.061,1,19.,.91,17.45)
	await road_view("09-port-bank",0,.805,1,18.,-.86,16.7)
	await road_view("10-forest",1,.82,1,3.1,.15,8.4)
	await shot("11-marsh",Vector3(165,10,3285),Vector3(106,-.8,3340),16.6)
	await road_view("12-alluvial",3,.81,1,14.,.45,13.5)
	await road_view("13-foothills",4,.754,1,12.,-.44,17.5)
	await road_view("14-freight",6,.89,1,15.,.42,17.7)
	await road_view("15-bay-span",0,.347,1,5.,-.19,17.6)
	await road_view("16-north-span",1,.297,1,4.,.2,12.2)
	await road_view("17-viaduct",5,.506,1,8.,.24,16.75)
	await road_view("18-cut",6,.36,1,3.,.24,16.)
	await road_view("19-fog",1,.851,1,3.1,-.22,6.9,"rain")
	await road_view("20-iron-night",0,.94,1,4.,-.1,21.)
	await road_view("21-forest-floor",1,.848,1,1.65,1.39,14.2)
	await road_view("22-shoulder",3,.36,1,1.65,-1.49,11.5)
	await shot("23-silt",Vector3(142,1.34,3274),Vector3(109,-.45,3313),13.8)
	await road_view("24-face",7,.42,1,2.25,-.49,16.4)
	await shot("25-estuary",Vector3(7018,79,-668),Vector3(7230,-1,-504),16.2)
	await shot("26-west-quay",Vector3(-260,9,-79),Vector3(-316,.3,-164),18.6)
	await shot("27-breakwater",Vector3(530,8,50),Vector3(637,6,107),15.7)
	if record:
		var file:=FileAccess.open(pose_path,FileAccess.WRITE)
		file.store_string(JSON.stringify(poses,"  ",true,true))
		file.close()
	print("LAND VIEWS PASS ",poses.size())
	quit()

func road_view(label:String,road:int,t:float,sign_f:float,up:float,turn:float,hour:float,weather:="clear") -> void:
	var line:PackedVector3Array=net.graph.roads[road].line
	var i:=roundi((line.size()-1)*t)
	var normal:=Graph.right(line,i)*sign_f
	var f:=Vector3.UP.cross(normal)
	var eye:=line[i]+normal*(4.25 if turn>=0. else -4.25)+Vector3.UP*up
	if up<2.:
		eye+=normal*signf(turn)*7.3
		eye.y=net.habitat.surface_y(eye)+up if record else float(poses[label][1])
	var sight:=f.rotated(Vector3.UP,-turn)
	var target:=eye+sight*48.-Vector3.UP*(minf(24.,7.+up*.52) if up>2. else 19.)
	await shot(label,eye,target,hour,weather)

func shot(label:String,eye:Vector3,target:Vector3,hour:float,weather:="clear") -> void:
	var pose:=[eye.x,eye.y,eye.z,target.x,target.y,target.z,hour,weather]
	if not record and (not poses.has(label) or str(poses[label])!=str(pose)):
		push_error("Moved reference "+label)
		quit(1)
		return
	poses[label]=pose
	lens.global_position=eye
	lens.look_at(target)
	world.day_night.set_weather(weather)
	world.day_night.set_hour(hour)
	for j in 14:
		await RenderingServer.frame_post_draw
	var error:=root.get_texture().get_image().save_png(root_dir+label+".png")
	if error:
		push_error("Write failed "+label)
		quit(1)
	print("VIEW ",label," ",eye," calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," bytes=",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))

func movie() -> void:
	if is_instance_valid(proof) and proof.driving:
		if root.get_texture().get_image().save_jpg(root_dir+"car%05d.jpg"%frames,.91)!=OK:
			push_error("Movie write")
			quit(1)
		frames+=1

func trace() -> void:
	if not is_instance_valid(proof) or not proof.driving:
		return
	var now:=Time.get_ticks_usec()
	var at:Vector3=world.current_car.position
	if last:
		profile.append("%.3f,%.3f,%.3f,%d,%d,%d,%d,%.3f,%.3f"%[(now-last)*.001,RenderingServer.viewport_get_measured_render_time_cpu(viewport),RenderingServer.viewport_get_measured_render_time_gpu(viewport),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),at.x,at.z])
	last=now

func _finalize() -> void:
	if profile.size()>1:
		var f:=FileAccess.open(root_dir+"profile.csv",FileAccess.WRITE)
		f.store_string("\n".join(profile))
		f.close()
	if filming:
		print("LAND FRAMES ",frames)

func probe() -> void:
	var space:PhysicsDirectSpaceState3D=world.get_world_3d().direct_space_state
	var checked:=0
	var maximum:=0.
	var holes:=0
	for cell:Vector2i in net.habitat._beds:
		for pair in [Vector2(.183,.256),Vector2(.937,.912),Vector2(.527,.409)]:
			var at:=Vector3(cell.x+pair.x,0.,cell.y+pair.y)*240.
			at.y=net.habitat.surface_y(at)
			var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*.5,at-Vector3.UP*.5,1))
			if hit.is_empty():
				holes+=1
			elif hit.collider.get_parent()==net.habitat:
				maximum=maxf(maximum,absf(hit.position.y-at.y))
				checked+=1
	print("BED CHECK ",checked," max_m=",maximum," holes=",holes)
	var missing:=0
	var above:=0
	var buried:=0
	var placed:=0
	for stand in net.habitat.get_children():
		if not stand is MultiMeshInstance3D:
			continue
		var batch:MultiMesh=stand.multimesh
		var bounds:=batch.mesh.get_aabb()
		for i in batch.instance_count:
			var t:=batch.get_instance_transform(i)
			placed+=1
			var at:=t.origin
			var bed:float=net.habitat.surface_y(at)
			if bed< -3.79:
				missing+=1
			var visible_box:=t*bounds
			if visible_box.position.y>bed+.12:
				above+=1
			if visible_box.end.y<bed-.1:
				buried+=1
	print("STAND CHECK instances=",placed," deep=",missing," above=",above," buried=",buried)
	var seated:=placed>0 and missing==0 and above==0 and buried==0
	quit(0 if checked>2800 and maximum<.009 and holes==0 and seated else 1)

func _axis(action:String,strength:float) -> void:
	if strength>0.:
		Input.action_press(action,minf(1.,strength))
	else:
		Input.action_release(action)

func _return_from_port() -> void:
	# Drive the restored starter through a low-speed three-point turn in the existing
	# freight apron. Do not teleport it or set velocity, yaw or condition.
	for i in 45:
		await physics_frame
	var car:CharacterBody3D=world.current_car
	if car==null or car.position.distance_to(net.graph.sites[Graph.PORT])>15.:
		push_error("Expected saved port arrival")
		quit(1)
		return
	var route:PackedVector3Array=net.graph.roads[0].line
	var k:=route.size()-1
	var turn:=false
	var aligned:=false
	var grounded:=0
	var deviation:=0.
	for tick in 10500:
		await physics_frame
		var p:=car.position
		if car.is_on_floor():
			grounded+=1
		turn=turn or p.x>=3402.
		aligned=aligned or (turn and car.global_basis.z.x>.95)
		while k>0 and route[k-1].x>p.x:
			k-=1
		var aim:=maxi(k-3,0)
		var target:=route[aim]-Graph.right(route,aim)*2.25
		if p.x>3370.:
			target=Vector3(3370.,0.,297.75)
		if aim==0:
			target=Vector3(209.,0.,-2.25)
		var dir:=target-p
		var axis:=clampf(angle_difference(car.rotation.y,atan2(-dir.x,-dir.z))*3.6,-1.,1.)
		var backing:=turn and not aligned and car.rotation.y>-.44 and car.rotation.y<.31
		if not aligned:
			axis=signf(float(car.get("speed"))) if turn else 0.
		elif p.x<3367. and p.x>245.:
			deviation=maxf(deviation,absf((p-route[k]).dot(Graph.right(route,k))+2.25))
		var stopping:=p.x<228.
		var cruise:=6. if p.x>3368. else 32.
		_axis("move_left",axis)
		_axis("move_right",-axis)
		_axis("drive_reverse",float(car.get("speed"))+4. if backing else 0.)
		_axis("drive_accelerate",0. if stopping or backing else cruise-float(car.get("speed")))
		_axis("drive_brake",1. if stopping else 0.)
		if tick%1000==0 or (tick<560 and tick%60==0):
			print("RETURN ",tick," ",p," health=",car.get("condition"))
		if stopping and absf(car.get("speed"))<.1:
			print("RETURN END ",p," supported=",grounded," ticks=",tick+1," max lateral=",deviation)
			if p.distance_to(Vector3(220,0,-2.25))<12. and car.get("condition")>=99. and deviation<1.6 and grounded>=tick:
				print("RETURN PASS")
				quit()
				return
			break
		if tick>360 and absf(car.get("speed"))<.09:
			break
	push_error("Return failed at "+str(car.position))
	quit(1)
