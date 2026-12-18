extends SceneTree
## Windows source QA. Enter through studio intro, preserving the real world setup.
var world: Node
var native := DisplayServer.get_name() != "headless"
var output := OS.get_environment("POPULATION_OUT")
var failures := 0

func _initialize() -> void:
	if not OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/cascadia/people/"):
		push_error("Isolate APPDATA under qa-output/cascadia/people first: "+OS.get_user_data_dir())
		quit(1)
		return
	create_timer(180,true,false,true).timeout.connect(func(): quit(1))
	call_deferred("_run")

func _check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		push_error(reason)

func _wait(count: int) -> void:
	for tick in count:
		await physics_frame

func _measure(label: String) -> void:
	if not native:
		return
	for i in 75:
		await process_frame
	var samples := PackedFloat64Array()
	var start := Time.get_ticks_usec()
	for i in 180:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append((now-start)*.001)
		start = now
	samples.sort()
	print("FRAME ",label," n=180 p50/p95/p99 ms ",samples[89]," ",samples[170]," ",samples[178])

func _capture(label: String) -> void:
	if not native or output.is_empty():
		return
	for frame in 5:
		await RenderingServer.frame_post_draw
	var shot := root.get_texture().get_image()
	shot.resize(960,540,Image.INTERPOLATE_LANCZOS)
	_check(shot.save_jpg(output.path_join(label+".jpg"),.94)==OK,label)

func _run() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	while current_scene == null or not current_scene.has_node("GameMenus"):
		await process_frame
	world = current_scene
	print("ENTRY ",world.scene_file_path," assembly=",world.assembly," ",OS.get_user_data_dir()," ",RenderingServer.get_video_adapter_name()," ",root.size)
	if world.game_menu.is_open():
		world.game_menu.hide_for_game()
	await _wait(45)
	world.day_night.paused = true
	world.day_night.set_hour(12.0)
	if world.assembly:
		await _region()
	else:
		await _city()
	world.queue_free()
	await process_frame
	await process_frame
	print("POPULATION ROUTE failures=",failures)
	quit(int(failures>0))

func _city() -> void:
	var anchor := Vector3(-18.5,1.18,-37)
	world.player.global_position = anchor
	world.city_details.set_focus(anchor)
	world._snap_camera()
	await _wait(245)
	await _measure("city")
	if is_instance_valid(world.pedestrians):
		var live: Dictionary = world.pedestrians.active_positions()
		print("STREET ",live)
		_check(not live.is_empty(),"No city walkers")
	else:
		_check(false,"Missing street director")
	await _capture("city")
	var fans: Array = world.venue_system._patrons["helix_espresso"]
	var at: Vector3 = fans[0].global_position
	world.player.global_position = at+fans[0].global_basis*Vector3(0,1,-5)
	world.city_details.set_focus(at)
	await _wait(55)
	world.set_process(false)
	world.camera.global_position = at+fans[0].global_basis*Vector3(.65,1.4,-3.2)
	world.camera.look_at(at+fans[0].global_basis*Vector3(.65,1,0))
	await _capture("cafe")
	# Diagnostic pairing using the live frontage meshes. Freeze a mid-clip
	# sample after the ordinary scene capture to inspect retargeting.
	for index in 2:
		var rig: Node = fans[index].get_node("CharacterRig")
		var clip := "wave" if index==0 else "look_around"
		_check(rig._player.has_animation(clip),clip)
		rig.set_process(false)
		rig._player.play(clip)
		rig._player.seek(rig._player.current_animation_length*.5,true)
	await _capture("gestures")
	world._start_opening_office()
	var office: Node3D = world._opening_office
	_check(office != null,"Opening cast not installed")
	if office == null:
		return
	office.finish_arrival(world.player,world.camera)
	world.game_menu.hide_for_game()
	office._select_floor(1)
	var deck: Node3D = office.get_node("Workfloor1")
	world.player.global_position = deck.to_global(Vector3(-7,1.15,5))
	var employees := 0
	for level in range(1,5):
		var staff: Node = office.get_node("Workfloor%d/DepartmentStaff"%level)
		for actor in staff._people:
			var rig: Node = actor.get_node_or_null("ResidentVisual")
			_check(rig != null and rig.is_pedestrian_visual_ready(),actor.resident_id)
			employees += 1
	_check(employees==32,"Department roster")
	print("STAFF ",employees)
	world.camera.global_position = deck.to_global(Vector3(-7.22,1.34,-6.08))
	world.camera.look_at(deck.to_global(Vector3(-6,.98,-6.4)))
	await _wait(18)
	await _capture("desk")
	world.camera.global_position = deck.to_global(Vector3(-4.3,1.55,3.34))
	world.camera.look_at(deck.to_global(Vector3(-4.3,1,5.92)))
	await _capture("office")
	office.finish_prologue()
	await _wait(10)

func _region() -> void:
	var walkers: Node = world.get_node("MorrowBayPerimeter/Cascadia").promenades
	var camera: Camera3D = world.camera
	await _measure("assembly")
	world.set_process(false)
	_check(walkers.routes.size()==6,"Missing settlement routes")
	for key: String in walkers.routes:
		var origin: Vector3 = walkers.routes[key][0][0]
		camera.global_position = origin+Vector3.UP*2
		await _wait(32)
		var starts := []
		for person: Node3D in walkers.people:
			starts.append(person.global_position)
		await _wait(50)
		_check(walkers.active==key and walkers.people.size()==2,key)
		var cast := []
		for i in walkers.people.size():
			var person: CharacterBody3D = walkers.people[i]
			var rig: Node = person.get_node("ResidentRig")
			cast.append(rig._model.resource_path.get_file())
			_check(person.visible and person.is_on_floor() and person.collision_layer==1 and
				rig.is_pedestrian_visual_ready() and person.global_position.distance_to(starts[i])>.5,key+" walker "+str(i))
		print("REGION ",key," ",cast)
		_check(cast[0]!=cast[1],"Duplicate "+key)
		if key in ["ironhaven","saltmere","redwood-heights"]:
			var subject: Node3D = walkers.people[0]
			camera.global_position = subject.global_position+subject.global_basis*Vector3(.9,1.35,3.6)
			camera.look_at(subject.global_position+Vector3.UP)
			await _capture(key)
