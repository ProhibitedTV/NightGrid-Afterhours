extends SceneTree
## Direct local playtest. Keep game ownership and the normal boot path intact.
func _initialize() -> void:
	call_deferred("_open")

func _open() -> void:
	if not OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/foundry-skate/practice/"):
		push_error("Use Practice Foundry.cmd to isolate the test profile.")
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	var game = current_scene
	game.game_menu.hide_for_game()
	game.city_details.set_focus(game.skate.position)
	game.player.global_position = game.skate.to_global(game.skate.START)+Vector3.UP*1.05
	game.player.velocity = Vector3.ZERO
	game.yaw = -PI*.5
	game._snap_camera()
	for tick in 30:
		await physics_frame
		if game.player.is_on_floor() and game.skate.can_start():
			game.skate.begin(true)
			break
	if not game.skate.practice:
		push_error("Foundry practice start unavailable")
		quit(1)
		return
	print("FOUNDRY PRACTICE READY ", game.skate.to_local(game.player.global_position))
