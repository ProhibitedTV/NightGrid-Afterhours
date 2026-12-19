extends "res://tools/qa/surface_review.gd"
## Same occupied city and camera poses on both sides. Only the optional,
## paused discovery run masks render groups. Never time the masked scene.
const EXCHANGE := Vector3(1.85,1.68,40.)
const CASES = [
	["supper",V,Vector3(-.28,1.64,-12.7),Vector3(1.56,1.71,-8.72),22.1],
	["shelter",Q,Vector3(-.29,1.65,-13.6),Vector3(.96,1.69,-9),22.1],
	["exchange",Vector3.ZERO,EXCHANGE,EXCHANGE+Vector3(0,.54,-10.),18.5]
]
func _drive(film:bool)->bool:
	if film or regional: return false
	lens=Camera3D.new()
	world.add_child(lens)
	lens.make_current()
	lens.fov=63.
	lens.far=world.camera.far
	viewport=root.get_viewport_rid()
	env=world.world_environment.environment
	info["occlusion"]=root.use_occlusion_culling
	info["exposure"]=env.tonemap_exposure
	info["tonemap"]=env.tonemap_mode
	info["shadow_distance"]=world.sun_light.directional_shadow_max_distance
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	world.day_night.set_weather("clear")
	for pose in CASES:
		var key:String=pose[0]
		var c:Vector3=pose[1]
		var at := c+Vector3(0,1.2,-16.8)
		if key=="exchange":
			if not await _rain(): return false
			at=EXCHANGE+Vector3(2.,-.5,2.)
		world.day_night.set_hour(pose[4])
		world.player.global_position=at
		world.player.velocity=Vector3.ZERO
		world.city_details.set_focus(at)
		lens.global_position=c+pose[2]
		lens.look_at(c+pose[3])
		if not await _collect(key,true): return false
		if OS.get_environment("NG_DISCOVERY")=="1":
			await _isolate(key)
		else:
			if not await _collect(key+"-repeat",true): return false
	return true

func _bucket(node:GeometryInstance3D)->String:
	var path:=str(world.get_path_to(node))
	var owner_name:=path.get_slice("/",0)
	if owner_name!="CityDetails": return owner_name
	if "/WalkInLot_" in path:
		if "/InteriorBatch" in path: return "lot furnishings"
		if node is MultiMeshInstance3D: return "lot storeys"
		return "lot "+str(node.name).trim_suffix("2")
	if "Synaxis" in path: return "HQ"
	if "PhotorealFrontage" in path: return "hero shop"
	if "Brickwater" in path: return "mill"
	return "block extras"

func _counts()->Vector2i:
	var field:=RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME
	return Vector2i(RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,field),
		RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,field))

func _isolate(key:String)->void:
	paused=true
	for i in 5: await RenderingServer.frame_post_draw
	var groups:={}
	for node:GeometryInstance3D in world.find_children("*","GeometryInstance3D",true,false):
		if node.is_visible_in_tree():
			var label:=_bucket(node)
			if not groups.has(label): groups[label]=[]
			groups[label].append(node)
	var base:=_counts()
	var lines:=[]
	for label:String in groups:
		var group:Array=groups[label]
		if group.size()<6: continue
		for node in group: node.hide()
		for i in 3: await RenderingServer.frame_post_draw
		var delta:=base-_counts()
		for node in group: node.show()
		lines.append([delta.x+delta.y,delta.x,delta.y,group.size(),label])
	lines.sort()
	lines.reverse()
	print("DELTA ",key," ",base," ",lines.slice(0,17))
	info[key+"_discovery"]=lines
	paused=false
