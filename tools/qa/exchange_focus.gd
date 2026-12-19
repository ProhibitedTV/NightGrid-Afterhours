extends "res://tools/qa/phase_one.gd"
## Native camera and owner audit in the occupied campaign. Paused owner
## isolation follows the last sample and never contributes to reported times.
const HQ = preload("res://scripts/synaxis_office.gd").ORIGIN
const INK = Vector3(-39.5,0,-48.3)
const VIEWS = [
	["security",HQ+Vector3(.22,1.64,-9.32),HQ+Vector3(1.2,1.5,-5),12.5],
	["parking",HQ+Vector3(3,1.64,18.5),HQ+Vector3(-1.8,1.01,13.7),12.5],
	["arrival",HQ+Vector3(-4,1.6,-15.8),HQ+Vector3(0,2.12,-10),18.5],
	["patrons",INK+Vector3(-2,1.67,-3.6),INK+Vector3(0,1.38,2),21.2],
	["bar",INK+Vector3(9,1.71,-5),INK+Vector3(0,1.55,2),21.2],
	["exchange",EXCHANGE,EXCHANGE+Vector3(0,.54,-10),18.5]
]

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
	for pose in VIEWS:
		var key: String = pose[0]
		if key == "exchange" and not await _rain():
			return false
		world.day_night.set_hour(pose[3])
		var eye: Vector3 = pose[1]
		var target: Vector3 = pose[2]
		var at := eye + (eye-target).normalized()*1.3
		if key == "security":
			at = HQ+Vector3(.25,1.15,-9.65)
		elif key == "exchange":
			at = EXCHANGE+Vector3(2.,-.5,2.)
		world.player.global_position = at
		world.player.velocity = Vector3.ZERO
		world.city_details.set_focus(at)
		lens.global_position = eye
		lens.look_at(target)
		if not await _collect(key,true):
			return false
	await _isolate("exchange")
	return true

func _bucket(node: GeometryInstance3D) -> String:
	var path := str(world.get_path_to(node))
	if "/FounderParking/" in path:
		if "/JetsonFounderR9/" in path:
			return "R9 display"
		for id in ["CapitalAllocationS6","TechnologyStrategyS6","EmployeeBlue","EmployeeSilver","EmployeeWhite"]:
			if ("/"+id+"/") in path:
				return "S6 displays"
		return "parking fixtures and guard"
	if "Synaxis" in path:
		return "HQ except parking"
	if path.begins_with("SocialVenues/"):
		return "venue patrons" if "/CharacterRig/" in path else "venue fixtures and performers"
	if "/WalkInLot_" in path and node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return "lot rigid depth"
	return "rest"
