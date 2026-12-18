extends "res://tests/north_slip_smoke.gd"

func _run() -> void:
	if not check(OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/north-slip/"),"use a QA profile"):
		return
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	while current_scene==null or not current_scene.has_node("GameMenus"):
		await process_frame
	world=current_scene
	player=world.player
	slip=world.harbor
	world.game_menu.hide_for_game()
	await ticks(30)
	print("Display ",root.size," ",RenderingServer.get_video_adapter_name())
	for lap in 2:
		var boat=slip.boats.skiff
		var start:=Vector3(61,Bay.SEA,-312)
		boat.park(start,-PI*.5)
		await approach(start+Vector3.BACK*1.8)
		await press(KEY_E)
		if not check(slip.craft==boat,"skiff"):
			return
		await ticks(45)
		var recorder=world.frame_time_recorder
		recorder.begin_capture(0)
		await go("drive_accelerate",365)
		await go("drive_brake",95)
		recorder.end_capture()
		var times:=PackedFloat64Array()
		var hitches:=0
		for row in recorder._rows:
			times.append(row.frame_ms)
			hitches+=int(row.frame_ms>1000./30.)
		times.sort()
		print("Slip lap ",lap," end ",boat.position," frames ",times.size()," p50/p95/p99/max ms ",times[times.size()/2]," ",times[ceili(.95*times.size())-1]," ",times[ceili(.99*times.size())-1]," ",times[-1]," hitches ",hitches)
		await press(KEY_H)
		await ticks(15)
	quit()
