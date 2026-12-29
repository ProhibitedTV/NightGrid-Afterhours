extends SceneTree
## Native regression route for the Glassline crossing and Horizon Commons.
## Use a disposable user profile. Copy only the clean images from F10.
const EVIDENCE = "user://playtest-evidence"
var world
var dest: String
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _shot(id: String, eye: Vector3, target: Vector3) -> void:
	var camera: Camera3D = world.camera
	camera.global_position = eye
	camera.look_at(target)
	await _frames(23)
	var previous := DirAccess.get_files_at(EVIDENCE)
	await world._capture_playtest_frame()
	for file in DirAccess.get_files_at(EVIDENCE):
		if file.ends_with(".png") and not previous.has(file):
			if DirAccess.copy_absolute(ProjectSettings.globalize_path(EVIDENCE.path_join(file)),dest.path_join(id+".png")) == OK:
				print("SIGN ",id," ",world.day_night.clock_string()," ",camera.global_position)
				return
	push_error("Missing F10 capture "+id)
	failed = true

func _focus(at: Vector3) -> void:
	world.player.global_position = at
	world.player.velocity = Vector3.ZERO
	world.city_details.set_focus(at)
	await _frames(40)

func _run() -> void:
	dest = OS.get_environment("NIGHTGRID_SIGN_DIR").replace("\\","/").simplify_path()
	if not dest.is_absolute_path() or not dest.contains("/qa-output/") or DirAccess.dir_exists_absolute(dest):
		quit(2)
		return
	if DirAccess.make_dir_recursive_absolute(dest) != OK or DirAccess.make_dir_recursive_absolute(EVIDENCE) != OK:
		quit(2)
		return
	world = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	world.game_menu.hide_for_game()
	world.day_night.paused = true
	world.set_process(false)
	world.camera.fov = 65.0
	world.yaw = 0.
	world.player.camera_yaw = 0.
	var sidewalk := Vector3(13.9,.18,-8.1)
	var front := Vector3(11.4,1.65,-6.5)
	var target := Vector3(10.8,1.97,-10.8)
	await _focus(sidewalk)
	for time in [12.,22.,19.+40./60.]:
		world.day_night.set_hour(time)
		var prefix := str(int(time))+"-"
		await _shot(prefix+"front",front,target)
		await _shot(prefix+"edge",Vector3(7.4,1.78,-10.7),Vector3(11.1,2,-11))
		await _shot(prefix+"rear",Vector3(11.1,1.7,-14.5),Vector3(11.1,2,-11))
	await _focus(Vector3(10.2,.18,-7.7))
	Input.action_press("move_forward")
	for tick in 210:
		await physics_frame
		if world.player.global_position.z < -13.0:
			break
	Input.action_release("move_forward")
	print("WALK ",world.player.global_position)
	if world.player.global_position.z > -12.0:
		push_error("Crossing walk failed")
		failed = true
	await _shot("walk",front,target)
	await _focus(Vector3(208.0,.18,32.0))
	world.day_night.set_hour(12.)
	await _shot("commons-front",Vector3(203,3,28),Vector3(203,5.4,35.74))
	await _shot("commons-rear",Vector3(203,3.2,52),Vector3(203,5.4,43))
	await _focus(sidewalk)
	world.day_night.set_hour(19.+40./60.)
	await _shot("return",front,target)
	world.queue_free()
	await _frames(4)
	quit(1 if failed else 0)
