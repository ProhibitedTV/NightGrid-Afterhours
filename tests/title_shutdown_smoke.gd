extends SceneTree
## Reproduce quitting from the live title with the world still owning all
## three preview nodes. An ordinary menu transition calls finish earlier.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.get_node("GameSession").set("boot_menu_shown",true)
	var world = preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	paused = true
	var title = preload("res://scripts/title_alley_view.gd").new()
	world.game_menu.add_child(title)
	if not title.begin(world,true,true):
		push_error("No title alley")
		quit(1)
		return
	var props := ["TitleCinderR9","TitleAlleyCamera"]
	if RenderingServer.get_current_rendering_method()=="forward_plus" and world.world_environment.environment.fog_enabled:
		props.append("TitleAlleyMist")
	for label in props:
		if not world.has_node(label):
			push_error("Missing "+label)
			quit(1)
			return
	root.remove_child(world)
	var ok:bool = not title.active
	for label in props:
		var part:Node = world.get_node_or_null(label)
		ok = ok and is_instance_valid(part) and part.is_queued_for_deletion()
	world.free()
	paused = false
	await process_frame
	if ok:
		print("TITLE SHUTDOWN PASS")
	else:
		push_error("Title children detached during tree traversal or not released")
	quit(int(not ok))
