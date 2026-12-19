extends "res://tools/qa/urban_review.gd"
func stats()->Array:
	var v=root.get_viewport_rid()
	var values=[]
	for k in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		for field in [RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME]:
			values.append(RenderingServer.viewport_get_render_info(v,k,field))
	values.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	return values
func _drive(_film:bool)->bool:
	var car=world.cars[0]
	car.global_position=Vector3(1.85,.86,40.)
	car.rotation=Vector3.ZERO
	world.player.global_position=car.global_position+Vector3.RIGHT*2.8
	car.set_meta("claimed",true)
	world._toggle_car()
	world.yaw=0.
	world.pitch=.21
	world._snap_camera()
	await _rain()
	for i in 40: await RenderingServer.frame_post_draw
	paused=true
	for i in 4: await RenderingServer.frame_post_draw
	var nodes=[]
	for node in world.get_children():
		if node is Node3D and node.visible:
			nodes.append(node)
	var base=stats()
	print("BASE ",base," nodes ",get_node_count())
	var visited={}
	while nodes.size()>0:
		var node=nodes.pop_front()
		var path=str(world.get_path_to(node))
		if path.count("/")>4 or not node is Node3D or not node.visible or node==world.camera: continue
		var count=node.find_children("*","GeometryInstance3D",true,false).size()
		if count<30 and not node is MultiMeshInstance3D:continue
		node.visible=false
		for i in 3: await RenderingServer.frame_post_draw
		var now=stats()
		node.visible=true
		var delta=base[-1]-now[-1]
		if delta>20 or count>100:
			print("SUB ",delta," visible ",base[0]-now[0]," shadow ",base[3]-now[3]," nodes ",count," ",path)
		if delta>350:
			nodes.append_array(node.get_children())
	return true
