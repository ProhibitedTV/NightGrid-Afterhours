extends "res://tools/qa/surface_review.gd"
## A film-only inspection lens follows the live character, including the
## reverse walk from Vesper's closed end towards the two street stalls.
const CUTS = [
	["brickwater-day", B, 12.5, -16.6, 3., Vector2(1.88,-10.9),1.69],
	["vesper-day", V, 12.5, -16.6, 2., Vector2(2.6,-7.5),1.58],
	["quay-dusk", Q, 18.5, -16.6, 3., Vector2(1.96,-9.),1.26],
	["afterhours-night", A, 22.1, -16.6, 2., Vector2(-2.,-2.5),1.76],
	["vesper-exit", V, 22.1, 1., -17.4, Vector2(2.6,-7.5),1.67],
	["vesper-rain", V, 12.5, -16.6, 2., Vector2(2.6,-7.5),1.58],
	["brickwater-rain", B, 18.5, -16.6, 3., Vector2(-1.84,-4.5),1.39],
	["quay-rain", Q, 22.1, -16.6, 3., Vector2(1.96,-9.),1.28],
	["vesper-night", V, 22.1, -16.6, 2., Vector2(2.6,-7.5),1.58]
]
func _drive(film:bool)->bool:
	if not film or regional: return false
	lens=Camera3D.new()
	world.add_child(lens)
	lens.make_current()
	lens.fov=62.
	world.day_night.set_weather("clear")
	var frame:=0
	for cut in CUTS:
		if cut[0]=="vesper-rain" and not await _rain(): return false
		var c:Vector3=cut[1]
		world.day_night.set_hour(cut[2])
		world.city_details.set_focus(c)
		world.player.global_position=c+Vector3(0.,1.18,cut[3])
		world.player.velocity=Vector3.ZERO
		var forward:=signf(cut[4]-cut[3])
		world.yaw=PI if forward>0. else 0.
		world._snap_camera()
		lens.global_position=world.player.global_position+Vector3(0,.63,forward*.8)
		lens.look_at(lens.global_position+Vector3(0,.11,forward))
		for i in 30: await RenderingServer.frame_post_draw
		var first:=frame
		var tick:=Engine.get_physics_frames()
		var start:Vector3=world.player.global_position
		Input.action_press("move_forward",.728)
		while forward*(world.player.global_position.z-c.z-cut[4])<0 and Engine.get_physics_frames()-tick<420:
			await process_frame
			lens.global_position=world.player.global_position+Vector3(0,.72,.78*forward)
			var z:=lens.global_position.z-c.z
			var target:Vector2=cut[5]
			var ahead:float=forward*(target.y-z)
			var pan:=smoothstep(-2.8,1.,ahead)*(1.-smoothstep(1.,6.,ahead))
			var pitch:=.12+pan*(float(cut[6])-1.71)
			var side:=signf(target.x)*.81*pan
			if forward<0.:
				side+=smoothstep(11.,18.,-z)*2.2
			else:
				pitch+=smoothstep(-1.,3.,z)*.48
			lens.look_at(lens.global_position+Vector3(side,pitch,forward))
			await RenderingServer.frame_post_draw
			if root.get_camera_3d()!=lens or root.get_texture().get_image().save_jpg(out.path_join("frame%04d.jpg"%frame),.91)!=OK:
				return false
			frame+=1
		Input.action_release("move_forward")
		var finish:Vector3=world.player.global_position
		records[cut[0]]={"first":first,"frames":frame-first,"start":str(start),"end":str(finish),
			"hour":world.day_night.hour,"weather":world.day_night.get_weather(),"film":world.day_night.surface_film()}
		print("TRAVERSAL ",cut[0]," ",records[cut[0]])
		if forward*(finish.z-c.z-cut[4])<0 or absf(finish.x-c.x)>.3: return false
	return true
