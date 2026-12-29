extends "res://tools/qa/surface_review.gd"
const SITE := Vector3(-87,0,87)
func _drive(_film: bool) -> bool:
	world.city_details.set_focus(SITE)
	world.player.global_position = SITE + Vector3(1.4,.85,-14)
	world.player.velocity = Vector3.ZERO
	for i in 36: await physics_frame
	env = world.world_environment.environment
	viewport = root.get_viewport_rid()
	lens = Camera3D.new()
	world.add_child(lens)
	lens.fov = 65.
	lens.far = world.camera.far
	lens.make_current()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	for s in [["north",Vector3(.2,1.72,-18.8),Vector3(.2,2.,10.)],["south",Vector3(.2,1.72,18.8),Vector3(.2,2.,-10.)],["street",Vector3(13,1.72,-29),Vector3(.2,2.2,-13)]]:
		for h in [12.0,22.1]:
			world.day_night.set_hour(h)
			if not world.day_night.set_weather("clear"): return false
			lens.global_position = SITE+s[1]
			lens.look_at(SITE+s[2])
			if not await _collect(s[0]+("-noon" if h==12.0 else "-night"),true): return false
			var start := lens.global_position
			var direction: Vector3 = (s[2]-s[1]).normalized()
			var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(start,start+direction*170,1))
			if not hit.is_empty(): print("SIGHT ",s[0]," ",hit.collider.get_path()," ",hit.position)
	return true
