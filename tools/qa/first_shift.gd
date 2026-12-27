extends "res://tools/qa/surface_review.gd"
## First-shift comparison. The inspection camera never changes player collision,
## business hours, campaign geography or environment exposure.
func _drive(film: bool) -> bool:
	if regional or not world.get_node_or_null("MorrowBayPerimeter/Cascadia"):
		return false
	lens = Camera3D.new()
	world.add_child(lens)
	lens.make_current()
	lens.far = world.camera.far
	viewport = root.get_viewport_rid()
	env = world.world_environment.environment
	RenderingServer.viewport_set_measure_render_time(viewport, not film)
	world.day_night.set_weather("clear")
	var market: Vector3 = world.venue_system.venue_position("moon_noodles")
	var cafe: Vector3 = world.venue_system.venue_position("lantern_cup")
	var quay: Vector3 = world.civic_services.position_for("freight_control")
	world._accept_opening()
	if "--shift-walk" in OS.get_cmdline_user_args():
		return film and await _walk(market,quay)
	var frame := 0
	for pose in [
		["cafe", cafe, Vector3(-3.6,1.72,-4.0),Vector3(0,2.48,2.3),18.5,60.],
		["market", market, Vector3(2.8,1.68,-3.35),Vector3(0,2.34,2.0),12.5,59.],
		["counter",market,Vector3(.7,1.65,-1.7),Vector3(-.4,1.7,1.9),19.25,61.],
		["evening",market,Vector3(-1.5,1.7,-3.15),Vector3(0,2.39,2.0),19.25,62.],
		["closed",market,Vector3(2.8,1.68,-3.35),Vector3(0,2.34,2.0),8.5,59.],
		["freight",quay,Vector3(-3,1.69,-6.6),Vector3(0,2.28,2.0),18.5,59.],
		["desk",quay,Vector3(.85,1.66,-1.8),Vector3(-.28,1.74,1.9),21.0,60.],
		["rain",market,Vector3(-3,1.66,-3.5),Vector3(0,2.31,2.0),21.5,60.]
	]:
		var key: String = pose[0]
		if film and key not in ["cafe","market","counter","freight","rain"]:
			continue
		if key == "rain" and not await _rain():
			return false
		var anchor: Vector3 = pose[1]
		anchor.y = 0
		world.day_night.set_hour(pose[4])
		# A camera cut can settle faster than the half-second service update.
		world.venue_system.set_hour(pose[4])
		world.civic_services.set_hour(pose[4])
		world.player.global_position = anchor + Vector3(5,1.15,0)
		world.player.velocity = Vector3.ZERO
		world.city_details.set_focus(anchor)
		lens.fov = pose[5]
		lens.global_position = anchor + pose[2]
		lens.look_at(anchor + pose[3])
		if not film:
			if not await _collect(key, key in ["market","evening","freight","cafe"]):
				return false
			continue
		for i in 40:
			await RenderingServer.frame_post_draw
		for i in 90:
			lens.global_position = anchor + pose[2] + Vector3((i-45.)/45.,0,0)
			lens.look_at(anchor + pose[3])
			await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_jpg(out.path_join("frame%04d.jpg" % frame),.94) != OK:
				return false
			frame += 1
	return true

# Post-opening fixture. After one initial placement only movement and the
# existing contextual action drive the actual player, package and wallet.
func _walk(pickup: Vector3, destination: Vector3) -> bool:
	world.day_night.set_hour(19.25)
	world.camera.make_current()
	world._route_order()
	world.get_node("HUD").show()
	world.player.global_position = pickup + Vector3(0,0,-.80)
	world.city_details.set_focus(pickup)
	world.yaw = PI
	world.pitch = .13
	world._snap_camera()
	for i in 65:
		await RenderingServer.frame_post_draw
	var balance: int = world.cash
	var handoff := -1
	for frame in 680:
		var p: Vector3 = world.player.global_position
		if frame == 28:
			world._use_nearby()
			if not world.carrying:
				return false
		if frame >= 54 and handoff < 0:
			world.yaw = move_toward(world.yaw, PI/2, .056)
			if p.x <= destination.x+1.05:
				Input.action_release("move_forward")
				Input.action_release("move_left")
				Input.action_release("move_right")
				handoff = frame + 26
			elif absf(world.yaw-PI/2) < .001:
				Input.action_press("move_forward",.63)
				# Face west. Stay along the curb through the crossing.
				var drift := pickup.z-.80-p.z
				Input.action_release("move_left")
				Input.action_release("move_right")
				if absf(drift) > .08:
					Input.action_press("move_left" if drift > 0 else "move_right",.34)
		if handoff > 0:
			world.yaw = move_toward(world.yaw,PI,.065)
			if frame == handoff:
				world._use_nearby()
				if world.carrying or world.cash != balance+20:
					push_error("Handoff rejected at %s" % p)
					return false
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_jpg(out.path_join("frame%04d.jpg" % frame),.93) != OK:
			return false
		if handoff > 0 and frame >= handoff + 46:
			info["walk"] = {"frames":frame+1,"position":str(p),"pickup":str(pickup),"paid":world.cash-balance}
			print("FIRST SHIFT WALK ",info["walk"])
			return true
	push_error("Walk blocked at %s" % world.player.global_position)
	return false
