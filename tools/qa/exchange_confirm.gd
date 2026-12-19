extends "res://tools/qa/phase_one.gd"
## Separate confirmation run with the original campaign, camera and player
## positions. Warm the same streamed surroundings before each 120-frame pair.
const Security = preload("res://scripts/synaxis_office.gd").ORIGIN
func _drive(film: bool) -> bool:
	if film or regional:
		return false
	lens = Camera3D.new()
	world.add_child(lens)
	lens.make_current()
	lens.fov = 63.
	lens.far = world.camera.far
	viewport = root.get_viewport_rid()
	env = world.world_environment.environment
	info["occlusion"] = root.use_occlusion_culling
	info["exposure"] = env.tonemap_exposure
	info["tonemap"] = env.tonemap_mode
	info["shadow_distance"] = world.sun_light.directional_shadow_max_distance
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	world.day_night.set_weather("clear")
	for pose in [
			["security",Security+Vector3(.22,1.64,-9.32),Security+Vector3(1.2,1.5,-5),Security+Vector3(.25,1.15,-9.65),12.5],
			["supper",V+CASES[0][2],V+CASES[0][3],V+Vector3(0,1.2,-16.8),22.1],
			["shelter",Q+CASES[1][2],Q+CASES[1][3],Q+Vector3(0,1.2,-16.8),22.1]]:
		world.day_night.set_hour(pose[4])
		world.player.global_position = pose[3]
		world.player.velocity = Vector3.ZERO
		world.city_details.set_focus(pose[3])
		lens.global_position = pose[1]
		lens.look_at(pose[2])
		for i in 2:
			if not await _collect(pose[0]+str(i),true):
				return false
	return true
