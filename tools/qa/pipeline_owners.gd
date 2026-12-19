extends "res://tools/qa/phase_one.gd"
## Cost attribution only. The unmasked car view is frozen before isolation.
func _drive(_film: bool) -> bool:
	var car: CharacterBody3D = world.cars[0]
	car.global_position = Vector3(1.85,.86,40.)
	car.rotation = Vector3.ZERO
	world.player.global_position = car.global_position+Vector3.RIGHT*2.8
	car.set_meta("claimed",true)
	world._toggle_car()
	if world.current_car != car: return false
	world.yaw = 0.
	world.pitch = .21
	world._snap_camera()
	if not await _rain(): return false
	for i in 40: await RenderingServer.frame_post_draw
	viewport = root.get_viewport_rid()
	await _isolate("drive")
	return true

func _bucket(node: GeometryInstance3D) -> String:
	var path := str(world.get_path_to(node))
	var owner_name := path.get_slice("/",0)
	var sub := path.get_slice("/",1)
	if sub=="KestrelS6HeroVisual":
		return "Kestrel moving or police" if node.is_ancestor_of(world.current_car) or world.current_car.is_ancestor_of(node) or owner_name.begins_with("Police") else "Kestrel parked"
	if sub=="RoadCarVisual":
		if "Wheel" in path or "BrakeCaliper" in path: return "road wheels"
		return "road cabin and coachwork"
	if owner_name=="CityDetails":
		if "Synaxis" in path: return "HQ"
		if "/WalkInLot_" in path:
			if "/InteriorBatch" in path: return "furnishings"
			if "/PartitionBatch" in path: return "room partitions"
			if "Mass" in path or "Wall" in path or "Floor" in path: return "structural shell"
			return "parcel details"
		if "PhotorealFrontage" in path: return "hero shops"
		if "Brickwater" in path: return "mill"
		return "other city detail"
	return owner_name
