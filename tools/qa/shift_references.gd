extends "res://tools/qa/surface_review.gd"
## Collect real receivers, fixtures and matched native views. This is not a timing run.
const Survey = preload("res://tools/qa/receiver_survey.gd")
const REPAIRS = Vector3(-87,0,87)
const STOPS = [
	["workshop",REPAIRS,Vector3(-4.27,1.69,.68),Vector3(-6.32,1.37,-3.21)],
	["vesper",V,Vector3(-.28,1.64,-12.7),Vector3(1.56,1.71,-8.72)],
	["afterhours",A,Vector3(.14,1.68,-8.9),Vector3(-.78,1.95,-3.3)],
	["quay",Q,Vector3(-.29,1.65,-13.6),Vector3(.96,1.69,-9)],
	["court",H,Vector3(-2,1.75,2.25),Vector3(2.,2.40,11.)],
	["glassline",Vector3(29,0,-145),Vector3(12.2,1.68,-14.2),Vector3(9.,1.3,-9.8)]]

func _drive(film: bool) -> bool:
	if film: return false
	lens=Camera3D.new()
	world.add_child(lens)
	lens.make_current()
	lens.fov=65.
	lens.far=world.camera.far
	env=world.world_environment.environment
	world.day_night.set_weather("clear")
	world.day_night.set_hour(22.1)
	for pose in STOPS:
		if "--court-only" in OS.get_cmdline_user_args() and pose[0]!="court": continue
		var centre: Vector3 = pose[1]
		var grid := Vector2i(floori(centre.x/58.),floori(centre.z/58.))
		world.city_details.set_focus(centre)
		world.player.global_position=centre+Vector3(.2,1.,-13.5)
		world.player.velocity=Vector3.ZERO
		lens.global_position=centre+pose[2]
		var target: Vector3=centre+pose[3]
		lens.look_at(target)
		if not await _collect(pose[0],false): return false
		var site: Node3D=world.city_details._loaded[grid]
		if pose[0]=="workshop":
			site=site.get_node("BrickwaterServiceAlley")
		var folder:=out.path_join(pose[0])
		if DirAccess.make_dir_recursive_absolute(folder)!=OK: return false
		Survey.capture(site,folder,[[pose[0], Survey.xyz(site.to_local(lens.global_position)), Survey.xyz(site.to_local(target))]])
	return true
