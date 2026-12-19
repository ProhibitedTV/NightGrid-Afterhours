extends SceneTree
## Fixed street, plaza and detail frames from the running campaign.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name()=="headless" or args.size()!=1 or args[0] not in ["before","after"]:
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var world = current_scene
	world.game_menu.hide_for_game()
	var origin: Vector3 = world.skate.global_position
	world.city_details.set_focus(origin)
	world.player.global_position = origin + Vector3(-14,1.35,0)
	world.day_night.paused = true
	for frame in 20:
		await process_frame
	for layer in world.find_children("*","CanvasLayer",true,false):
		layer.hide()
	var view := Camera3D.new()
	view.fov = 62
	world.add_child(view)
	view.make_current()
	print("Foundry GPU ", RenderingServer.get_video_adapter_name(), " ", RenderingServer.get_current_rendering_method(), " ", RenderingServer.get_current_rendering_driver_name(), " ", root.size)
	for shot in [
		["plaza",12.,Vector3(-17,10,10),Vector3(0,0,-4)],
		["west",19.25,Vector3(-14,1.9,-4),Vector3(0,1,-5)],
		["rail",12.,Vector3(-6,1.12,-4.5),Vector3(-3,.6,-6)],
		["approach",19.25,Vector3(-26,2.5,1.7),Vector3(0,1,-4)]]:
		world.day_night.set_hour(shot[1])
		view.global_position = origin + shot[2]
		view.look_at(origin + shot[3])
		for frame in 12:
			await RenderingServer.frame_post_draw
		var times: Array[int] = []
		var stamp := Time.get_ticks_usec()
		for frame in 60:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append(now-stamp)
			stamp = now
		times.sort()
		print(shot[0]," frame interval us p50/p95/p99 ",times[29]," ",times[56]," ",times[59]," draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var path := ProjectSettings.globalize_path("res://").path_join("qa-output/foundry-skate/%s-%s.png" % [args[0],shot[0]])
		if root.get_texture().get_image().save_png(path)!=OK:
			quit(1)
			return
	quit()
