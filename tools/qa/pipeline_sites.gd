extends "res://tools/qa/surface_review.gd"
## Fixed gameplay stations followed by real input through Helix's hinged door.
const HQ = preload("res://scripts/synaxis_office.gd").ORIGIN
const STOPS = [
	["hq",HQ+Vector3(-4,1.6,-15.8),HQ+Vector3(0,2.12,-10),18.5],
	["brickwater",B+Vector3(-.12,1.61,-8.66),B+Vector3(-1.26,1.68,-4.72),22.1],
	["afterhours",A+Vector3(.14,1.68,-8.9),A+Vector3(-1.55,1.33,-7.33),22.1],
	["quay",Vector3(-26.3,4.35,-322.5),Vector3(-29,5,-340),16.25]
]

func _drive(film: bool) -> bool:
	if film: return false
	lens = Camera3D.new()
	world.add_child(lens)
	lens.make_current()
	lens.fov = 63.
	lens.far = world.camera.far
	env = world.world_environment.environment
	viewport = root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	info["occlusion"] = root.use_occlusion_culling
	info["exposure"] = env.tonemap_exposure
	info["tonemap"] = env.tonemap_mode
	info["shadow_distance"] = world.sun_light.directional_shadow_max_distance
	world.day_night.set_weather("clear")
	if regional:
		var site: Vector3 = sites[PORT]
		world.current_car.global_position = site+Vector3(0,1,-10)
		world.current_car.velocity = Vector3.ZERO
		world.current_car.speed = 0.
		world.day_night.set_hour(16.25)
		lens.global_position = site+Vector3(15,1.65,19)
		lens.look_at(site+Vector3(17.21,2,27.12))
		return await _collect("ironhaven",true)
	var busy := "--urban-busy" in OS.get_cmdline_user_args()
	var stops := STOPS.duplicate()
	if busy:
		# The seaward crane shot is intentionally light. Include the occupied
		# sides of the district and animated club queues as separate samples.
		stops = [
			["north_quay",Q+Vector3(-.29,1.65,-13.6),Q+Vector3(.96,1.69,-9),22.1],
			["quayside",Vector3(-26.3,4.35,-322.5),Vector3(-11,2,-285),16.25],
			STOPS[3],
			["vesper",V+Vector3(5.2,1.68,-21.4),V+Vector3(10.4,2.9,-14.2),18.5]
		]
		for id in ["static_room","prism_club","blue_hour"]:
			var front: Node3D = world.venue_system._nodes[id]
			stops.append([id,front.to_global(Vector3(-2.8,1.84,-7.2)),front.to_global(Vector3(.2,1.92,-1.)),22.1])
	for pose in stops:
		var eye: Vector3 = pose[1]
		var point: Vector3 = pose[2]
		var at := eye+(eye-point).normalized()*1.6
		var coastal := str(pose[0]) in ["quay","quayside"]
		if coastal:
			# The camera is offshore. Keep the simulation on the actual
			# North Slip return landing, otherwise a fall forces a respawn.
			at = Vector3(42,1.16,-259)
		world.city_details.set_focus(at)
		world.player.global_position = at
		world.player.velocity = Vector3.ZERO
		world.day_night.set_hour(pose[3])
		if busy:
			world.venue_system.set_focus(at)
			world.venue_system.set_hour(pose[3])
		lens.global_position = eye
		lens.look_at(point)
		if not await _collect(pose[0],true):
			return false
		if coastal:
			var actual: Vector3 = world.player.global_position
			if actual.distance_to(at)>2. or not world.player.is_on_floor():
				push_error("Lost North Slip ground contact at "+str(actual))
				return false
		if busy and world.venue_system._patrons.has(pose[0]):
			for patron in world.venue_system._patrons[pose[0]]:
				if not patron.is_visible_in_tree() or not patron.get_node("CharacterRig").is_processing():
					return false
	if busy: return true
	return await _door()

func _door() -> bool:
	world.day_night.set_hour(12.)
	var start := Vector3(39.5,1.3,-145.-Plan.PUBLIC_FACADE_SETBACK-1.5)
	world.city_details.set_focus(start)
	world.player.global_position = start
	world.player.velocity = Vector3.ZERO
	var lot: Node3D = world.city_details.nearby_walk_in(start)
	if not lot or lot.get("physical_venue_id") != "helix_espresso": return false
	world.yaw = PI
	world._snap_camera()
	world.camera.make_current()
	for i in 24: await RenderingServer.frame_post_draw
	world._toggle_interior()
	for i in 48: await physics_frame
	if lot.door.openness() < .95: return false
	for key in ["enter","exit"]:
		var action := "move_forward" if key=="enter" else "move_backward"
		var lines := PackedStringArray(["wall,cpu,gpu,draws,objects,static,video,texture,shadow,z"])
		var previous := Time.get_ticks_usec()
		var begin := Engine.get_physics_frames()
		var stepped := false
		Input.action_press(action,.75)
		while Engine.get_physics_frames()-begin < 220:
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			var z := lot.to_local(world.player.global_position).z
			# The existing raised sill can stop grounded forward input.
			# Exercise the normal jump action, never a teleport or mask change.
			if key == "enter" and not stepped and z < 0. and z > -.65:
				stepped = true
				Input.action_press("jump")
			else:
				Input.action_release("jump")
			lines.append("%.3f,%.3f,%.3f,%d,%d,%d,%d,%d,%d,%.3f"%[(now-previous)*.001,
				RenderingServer.viewport_get_measured_render_time_cpu(viewport),
				RenderingServer.viewport_get_measured_render_time_gpu(viewport),
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
				Performance.get_monitor(Performance.MEMORY_STATIC),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
				Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED),
				RenderingServer.viewport_get_render_info(viewport,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),z])
			previous = now
			if (key=="enter" and z>3.) or (key=="exit" and z< -1.3): break
		Input.action_release(action)
		Input.action_release("jump")
		var end := lot.to_local(world.player.global_position)
		print("HELIX ",key," ",end)
		if (key=="enter" and end.z<3.) or (key=="exit" and end.z> -1.3): return false
		var csv := FileAccess.open(out.path_join(key+".csv"),FileAccess.WRITE)
		csv.store_string("\n".join(lines))
		csv.close()
		info[key] = str(end)
	return true
