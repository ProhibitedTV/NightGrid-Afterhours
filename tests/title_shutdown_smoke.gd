extends SceneTree
## Reproduce quitting with the car and camera attached and the streamed
## alley lending its own mist. An ordinary menu transition finishes earlier.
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
	var mist: Node3D = title.get("_mist")
	var mist_mode: int = title.get("_saved_mist_process")
	var mist_active: bool = title.get("_saved_mist_active")
	var mist_animate: bool = title.get("_saved_mist_animate")
	if not is_instance_valid(mist) or mist.name!="LocalDriftingMist" or world.has_node("TitleAlleyMist"):
		push_error("Preview must borrow the single streamed fog volume")
		quit(1)
		return
	for label in props:
		if not world.has_node(label):
			push_error("Missing "+label)
			quit(1)
			return
	root.remove_child(world)
	var ok:bool = not title.active
	ok = ok and title.get("_mist")==null and is_instance_valid(mist) and mist.process_mode==mist_mode
	ok = ok and mist.get("active")==mist_active and mist.get("animate")==mist_animate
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
