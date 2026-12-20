extends "res://tools/qa/surface_review.gd"
## Use the same real Main, clock, 1080p guard, CSV collection and isolated
## campaign profile as the other streetscape comparisons.
const Media = preload("res://scripts/motion_sites.gd")
const NAMES = ["exchange", "market", "glass", "volt", "supper", "postcard",
	"foundry", "brick", "tower", "club", "quay", "wharf", "pier", "garden", "late", "shift"]

func _drive(film: bool) -> bool:
	if regional:
		return false
	lens = Camera3D.new()
	world.add_child(lens)
	lens.make_current()
	lens.far = world.camera.far
	viewport = root.get_viewport_rid()
	env = world.world_environment.environment
	RenderingServer.viewport_set_measure_render_time(viewport, not film)
	world.day_night.set_weather("clear")
	if "--motion-towns" in OS.get_cmdline_user_args():
		return await _towns()
	var index := -1
	var frame := 0
	for key: Vector3i in Media.SITES:
		index += 1
		var title: String = NAMES[index]
		if film and index not in [0,1,2,3,10]:
			continue
		var mount := Media.mount(key)
		var wide: bool = Media.SITES[key][1] != Media.PIER
		var face := mount.basis.z
		var center := mount.origin + Vector3.UP * (4.1 if wide else 0.0)
		var eye := center + face * (25.0 if wide else 16.0) + mount.basis.x * (4.0 if wide else -3.8)
		# Stay on the public side of the Exchange return and below the
		# near edge of the elevated track in the two market blocks.
		if index == 0:
			eye = Vector3(6.6, 1.68, 15.4)
		elif index in [1, 5]:
			eye = center + face * 11.3 + mount.basis.x * 6.6
		eye.y = 1.68
		var focus := eye
		focus.y = 1.1
		world.player.global_position = focus + face * 2.0
		world.player.velocity = Vector3.ZERO
		world.city_details.set_focus(focus)
		world.day_night.set_hour(18.5 if index % 2 == 0 else 22.1)
		lens.global_position = eye
		lens.look_at(center - Vector3.UP * (3.5 if wide else 2.0))
		lens.fov = 46.0 if wide else 51.0
		if film:
			lens.fov = 35. if wide else 39.
			if wide:
				center.y += 1.35
			lens.look_at(center - Vector3.UP * .55)
			for i in 30:
				await RenderingServer.frame_post_draw
			for i in 144:
				lens.global_position = eye + mount.basis.x * (float(i) / 143.0 - .5) * 2.
				lens.look_at(center - Vector3.UP * .55)
				await RenderingServer.frame_post_draw
				if root.get_texture().get_image().save_jpg(out.path_join("frame%04d.jpg" % frame), .94) != OK:
					return false
				frame += 1
			continue
		if not await _collect(title, index in [0, 2, 3]):
			return false
		if index in [0, 1, 2, 3, 10]:
			world.day_night.set_hour(12.5)
			if not await _collect(title + "-day", false):
				return false
			world.day_night.set_hour(22.1)
			lens.fov = 25.0 if wide else 37.0
			lens.look_at(center)
			if not await _collect(title + "-detail", false):
				return false
	if "--platform-views" in OS.get_cmdline_user_args():
		for station in range(1, 4):
			var platform: Node3D = world.rail.get_node("MLineStation_%02d" % station)
			var road := platform.global_position + Vector3(-5.85, 1.66, 28.5)
			world.player.global_position = road + Vector3(0, -.55, 2.)
			world.city_details.set_focus(road)
			world.day_night.set_hour(22.1)
			lens.global_position = road
			lens.look_at(platform.global_position + Vector3(0, 8.1, 6.83))
			lens.fov = 44.
			if not await _collect("concourse%d" % station, false):
				return false
	# Same occupied vehicle and live chase controller at the Exchange approach.
	world.day_night.set_hour(18.5)
	var car: CharacterBody3D = world.cars[0]
	var start := Vector3(1.85, .86, 12. if film else 40.)
	world.city_details.set_focus(start)
	car.global_position = start
	car.rotation = Vector3.ZERO
	car.velocity = Vector3.ZERO
	car.speed = 0.
	car.repair()
	world.player.global_position = start + Vector3.RIGHT * 2.8
	car.set_meta("claimed",true)
	world._toggle_car()
	if world.current_car != car:
		return false
	lens = world.camera
	lens.make_current()
	world.yaw = 0.
	world.pitch = .21
	world._snap_camera()
	for i in 40:
		await physics_frame
	if film:
		world.day_night.set_hour(20.25)
		for i in 203:
			if car.speed < 13.0:
				Input.action_press("drive_accelerate")
			else:
				Input.action_release("drive_accelerate")
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_jpg(out.path_join("frame%04d.jpg" % frame), .94) != OK:
				Input.action_release("drive_accelerate")
				return false
			frame += 1
		Input.action_release("drive_accelerate")
		info["drive_metres"] = start.z - car.global_position.z
		return frame == 923 and info["drive_metres"] > 25.0
	if "--motion-cost" in OS.get_cmdline_user_args() or "--motion-live" in OS.get_cmdline_user_args():
		if not await _cost("driver"):
			return false
	if not await _collect("driver", true):
		return false
	car.global_position = Vector3(1.85, .86, -26.)
	car.velocity = Vector3.ZERO
	car.speed = 0.
	world._snap_camera()
	if not await _collect("approach", true):
		return false
	if "--motion-cost" in OS.get_cmdline_user_args() or "--motion-live" in OS.get_cmdline_user_args():
		return await _cost("approach")
	return true

func _cost(title: String) -> bool:
	# Use the same resident scene, reversing order on the second pair.
	# --motion-live keeps traffic and physics running throughout the test.
	paused = "--motion-cost" in OS.get_cmdline_user_args()
	var boards: Array[Node] = world.find_children("MotionPrint", "Node3D", true, false)
	if boards.is_empty():
		paused = false
		return false
	for label in ["off1", "on1", "on2", "off2"]:
		for board in boards:
			board.visible = label.begins_with("on")
		if not await _collect(title + "-" + label, true):
			paused = false
			return false
	for board in boards:
		board.show()
	paused = false
	return true

func _towns() -> bool:
	# Independent check against the shop coordinates in CascadiaRoads.
	var roads := world.get_node("MorrowBayPerimeter/Cascadia") as Node3D
	for stop in [
		["ironhaven", Vector3.BACK, -17.21, 32.1, 16.599],
		["ashford", Vector3.FORWARD, 0., 31.5, 16.599],
		["silica-valley", Vector3.BACK, 14.28, 31.2, 16.599],
		["delta-junction", Vector3.RIGHT, 14.28, 31.2, 13.499],
		["saltmere", Vector3.LEFT, 14.28, 31.2, 13.499],
		["redwood-heights", Vector3.FORWARD, 0., 31.5, 13.499],
	]:
		var point: Vector3 = roads.get("graph").sites[stop[0]]
		var f: Vector3 = stop[1]
		var side := f.cross(Vector3.UP)
		var center: Vector3 = point + f * (float(stop[3]) - 3.65) + side * float(stop[2])
		lens.global_position = point + f * 5.0 + Vector3.UP * 1.63 + side * float(stop[2]) * .45
		world.player.global_position = lens.global_position - f * 2.0
		world.player.velocity = Vector3.ZERO
		lens.look_at(center + Vector3.UP * (float(stop[4]) - 2.3))
		lens.fov = 51.
		world.day_night.set_hour(18.5)
		if not await _collect(stop[0], false):
			return false
	return true
