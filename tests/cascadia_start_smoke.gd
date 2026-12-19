extends SceneTree
## Exercise the same selector, GameSession and intro as the combined template.
func _initialize() -> void:
	_run.call_deferred()

func _key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame

func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in 5:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_png(OS.get_environment("CASCADIA_OUT").path_join(name+".png")) != OK:
		_fail("capture")

func _fail(reason: String) -> void:
	push_error("UNIFIED: "+reason)
	quit(1)

func _run() -> void:
	var folder := OS.get_environment("CASCADIA_OUT").replace("\\","/").to_lower()
	if not folder.is_absolute_path() or not "/qa-output/cascadia/" in folder or not OS.get_user_data_dir().replace("\\","/").to_lower().begins_with(folder+"/roaming/"):
		_fail("use isolated profiles")
		return
	var first := "res://scenes/cascadia_start.tscn"
	if OS.has_feature("cascadia_world"):
		first = ProjectSettings.get_setting_with_override("application/run/main_scene")
	if change_scene_to_file(first) != OK:
		_fail("start scene")
		return
	await scene_changed
	if current_scene.name != "CascadiaStart":
		_fail("selector missing")
		return
	var regional := "--test-story" not in OS.get_cmdline_user_args()
	if not regional:
		await _key(KEY_DOWN)
	await _capture("chooser")
	if "--selector-only" in OS.get_cmdline_user_args():
		quit()
		return
	await _key(KEY_ENTER)
	var session := root.get_node("GameSession")
	var slot: String = session.active_save_path()
	if session.assembly_slot != regional or slot != (session.REGIONAL_SAVE if regional else session.SAVE_PATH):
		_fail("slot")
		return
	for frame in 12000:
		await process_frame
		if current_scene and current_scene.has_node("MorrowBayPerimeter"):
			break
	if current_scene == null or not current_scene.has_node("MorrowBayPerimeter"):
		_fail("handoff")
		return
	if current_scene.assembly != regional or current_scene.has_node("MorrowBayPerimeter/Cascadia") != regional or current_scene.has_node("MorrowBayPerimeter/NorthSlip") == regional:
		_fail("mixed world")
		return
	if regional and current_scene.current_car == null:
		_fail("no regional car")
		return
	for i in 45:
		await process_frame
	await _capture("arrival")
	print("UNIFIED PASS regional=",regional," slot=",slot)
	quit()
