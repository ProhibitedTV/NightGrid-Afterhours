extends SceneTree
## Windows rendering test. Use a disposable profile containing nightgrid-reload
## in its path. Samples are observations, not portable memory thresholds.
const CYCLES := 6

func _initialize() -> void:
	call_deferred("_exercise")

func _sample(i: int, phase: String) -> void:
	print("CYCLE ", JSON.stringify({
		"i": i, "phase": phase,
		"objects": Performance.get_monitor(Performance.OBJECT_COUNT),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		"orphans": Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		"resources": Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
		"video": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED),
		"texture": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),
		"buffer": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),
		"static": OS.get_static_memory_usage()
	}))

func _exercise() -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().contains("nightgrid-reload"):
		push_error("Use a graphical renderer and a disposable nightgrid-reload profile")
		quit(1)
		return
	var session := root.get_node("GameSession")
	session.set("boot_menu_shown",true)
	session.set("opening_pending",false)
	var scene: PackedScene = load("res://scenes/main.tscn")
	var path := "user://tests/reload-%d.json" % OS.get_process_id()
	if FileAccess.file_exists(path):
		push_error("Expected a fresh slot")
		quit(1)
		return
	for i in CYCLES:
		if i>0:
			var checkpoint: Dictionary = session.call("read_snapshot_from",path)
			if checkpoint.is_empty():
				push_error("Restore failed")
				quit(1)
				return
			session.set("pending_restore",checkpoint)
		var world := scene.instantiate()
		root.add_child(world)
		world.get("game_menu").hide_for_game()
		world.get("day_night").paused=true
		for frame in 90:
			await RenderingServer.frame_post_draw
		_sample(i,"active")
		if i==0 and not session.call("save_snapshot_to",world.call("_capture_snapshot"),path):
			push_error("Write failed")
			quit(1)
			return
		if i>0 and not session.get("pending_restore").is_empty():
			push_error("World did not consume the pending restore")
			quit(1)
			return
		var previous: WeakRef = weakref(world)
		world.queue_free()
		world=null
		for frame in 48:
			await RenderingServer.frame_post_draw
		if previous.get_ref()!=null:
			push_error("World retained")
			quit(1)
			return
		_sample(i,"freed")
		await create_timer(.6,true,false,true).timeout
	print("REPEATED RESTORE PASS")
	quit(0)
