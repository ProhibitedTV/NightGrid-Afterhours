extends "res://tools/qa/surface_review.gd"
## The same normal, square and Ironhaven offset as the statewide film.
func _drive(film:bool)->bool:
	if film or not regional: return false
	lens=Camera3D.new()
	world.add_child(lens)
	lens.make_current()
	lens.fov=61.
	lens.far=world.camera.far
	viewport=root.get_viewport_rid()
	env=world.world_environment.environment
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	world.day_night.set_weather("clear")
	for key in TOWNS:
		var f:Vector3=TOWNS[key][0]
		var s:=f.cross(Vector3.UP)
		var front:Vector3=sites[key]+f*26.52
		if key==PORT: front+=Vector3(17.21,0,.60)
		var car:CharacterBody3D=world.current_car
		car.global_position=sites[key]-f*10.
		car.global_position.y=1.
		car.velocity=Vector3.ZERO
		car.set("speed",0.)
		lens.global_position=front-f*5.8+s*3.3+Vector3.UP*1.72
		lens.look_at(front+Vector3.UP*2.86)
		for hour in [12.5,22.1]:
			world.day_night.set_hour(hour)
			if not await _collect(key+("-day" if hour<18. else "-night"),hour>18.): return false
	return true
