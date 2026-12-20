extends SceneTree
## Both the development --script and opt-in export diagnostic use the real
## intro handoff and campaign world. No ordinary player slot is written.
func _initialize() -> void:
	call_deferred("_boot")

func _boot() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	await verify(self)

static func verify(game: SceneTree) -> void:
	var replay := Replay.new()
	await replay.run(game)

class Replay:
	const Catalog = preload("res://scripts/road_car_catalog.gd")
	var tree: SceneTree
	var world: Node
	var snaps := ""
	var session: Node

	func _check(value: bool, reason: String) -> bool:
		if not value:
			push_error("CITY FLEET: "+reason)
			tree.quit(1)
		return value

	func _wait(n: int) -> void:
		for tick in n:
			await tree.physics_frame

	func _press(key: Key, pad := -1) -> void:
		for down in [true,false]:
			if pad < 0:
				var k:=InputEventKey.new()
				k.keycode=key
				k.physical_keycode=key
				k.pressed=down
				Input.parse_input_event(k)
			else:
				var button:=InputEventJoypadButton.new()
				button.button_index=pad as JoyButton
				button.pressed=down
				Input.parse_input_event(button)
			await tree.process_frame

	func _still(tag: String) -> void:
		if snaps.is_empty():
			return
		for i in 5:
			await RenderingServer.frame_post_draw
		var image := tree.root.get_texture().get_image()
		_check(image.save_png(snaps.path_join(tag+".png"))==OK,tag)
		print("CAPTURE ",tag," ",image.get_size()," ",world.day_night.hour)

	func run(game: SceneTree) -> void:
		tree=game
		session=tree.root.get_node("GameSession")
		if not _check(not session.assembly_slot,"Run in campaign mode"):
			return
		if DisplayServer.get_name()!="headless" and OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/campaign/"):
			snaps=OS.get_environment("CAMPAIGN_FLEET_STILLS")
		while tree.current_scene==null or not tree.current_scene.has_node("GameMenus"):
			await tree.process_frame
		world=tree.current_scene
		print("CAMPAIGN BOOT ",world.scene_file_path," ",RenderingServer.get_current_rendering_method()," ",RenderingServer.get_video_adapter_name())
		if world.game_menu.is_open():
			await _still("title")
			world.game_menu.hide_for_game()
		await _wait(36)
		var fleet: Dictionary=world.city_fleet
		var book: Control=world.fleet_directory
		if not _check(world.cars.size()==12 and fleet.size()==7 and not world.assembly and is_instance_valid(book),"campaign roster"):
			return
		var legacy: Dictionary=world._capture_snapshot()
		legacy.erase("city_fleet")
		if not _check(legacy.cars.size()==12 and not legacy.has("motor_pool") and session.is_valid_snapshot(session.make_snapshot(legacy)),"legacy"):
			return
		for i in 12:
			if not _check(world.cars[i].get_meta("vehicle_id")==Catalog.PARKED_IDS[i],"stable index"):
				return
		world.game_menu.open_pause()
		await tree.process_frame
		var buttons: Dictionary=world.game_menu.get_buttons()
		if not _check(buttons.has("street_fleet"),"Pause menu entry"):
			return
		buttons.street_fleet.pressed.emit()
		await tree.process_frame
		if not _check(tree.paused and book.visible,"Pause to directory"):
			return
		await _press(KEY_DOWN,JOY_BUTTON_DPAD_DOWN)
		await _still("finder")
		var selected: Vector3=fleet[Catalog.V2].global_position
		await _press(KEY_ENTER,JOY_BUTTON_A)
		if not _check(not tree.paused and not book.visible and world.navigation_waypoint==Vector2(selected.x,selected.z) and world.current_car==null,"route without moving vehicle"):
			return
		await _press(KEY_F1)
		if not _check(tree.paused and book.visible,"F1"):
			return
		await _press(KEY_ESCAPE)
		if not _check(not tree.paused and not book.visible,"cancel"):
			return
		world.clear_navigation_waypoint()
		var bay: Vector3=Catalog.CITY_BAYS[Catalog.KITE]
		legacy.cars[0].position=[bay.x,.745,bay.y]
		var car_number:=0
		for id: String in fleet:
			var car: CharacterBody3D=fleet[id]
			var station: Node3D=car.get("driver_station")
			var tires:=0
			for piece: MeshInstance3D in car.find_children("*","MeshInstance3D",true,false):
				if piece.mesh==null:
					continue
				for slot in piece.mesh.get_surface_count():
					var rub:=piece.get_active_material(slot) as ShaderMaterial
					if rub and rub.shader==preload("res://shaders/fleet_rubber.gdshader"):
						tires+=1
			if not _check(tires==4,"Expected four rolling tire surfaces on %s, found %s"%[id,tires]):
				return
			var address: Vector3=Catalog.CITY_BAYS[id]
			var start:=car.global_position
			var error:=Vector2(start.x,start.z).distance_to(Vector2(address.x,address.y))
			print("CITY BAY ",id," ",start," drift=",error," condition=",car.get("condition"))
			if not _check(car.is_on_floor() and error<.1 and car.get("condition")==100.0 and car.has_node("RoadCarVisual/Coachwork/RearHardware") and station._optic>=0,"bay or rear assembly "+id):
				return
			# Reposition only the test walker between stations. Enter, accelerate,
			# brake, change view and exit via normal inputs with live collisions.
			world.player.global_position=car.to_global(Vector3(-2.06,.23,.03))
			world.player.velocity=Vector3.ZERO
			world.yaw=car.rotation.y
			world._snap_camera()
			world.day_night.set_hour(15.3)
			await _wait(11)
			if not _check(world._nearby_drivable_car()==car and world.player.is_on_floor(),"door approach "+id):
				return
			if id==Catalog.KITE:
				# A temporary test barrier between the player and the door must
				# prevent both physical entry and the resulting theft report.
				var wall:=StaticBody3D.new()
				var hit:=CollisionShape3D.new()
				var shape:=BoxShape3D.new()
				shape.size=Vector3(.09,2.1,2.6)
				hit.shape=shape
				wall.add_child(hit)
				world.add_child(wall)
				wall.global_position=car.to_global(Vector3(-1.39,.34,0))
				await _wait(3)
				await _press(KEY_E)
				if not _check(world.current_car==null and not car.has_meta("claimed"),"entry through barrier"):
					return
				wall.queue_free()
				await _wait(3)
				book.index=0
				await _press(KEY_F1)
				await _press(KEY_ENTER)
			if car_number>0:
				car.set_meta("claimed",true)
			var pad:=id==Catalog.V2
			await _press(KEY_E,JOY_BUTTON_Y if pad else -1)
			await _wait(6)
			if not _check(world.current_car==car and car.has_meta("claimed"),"entry "+id):
				return
			if id==Catalog.KITE and not _check(world.navigation_waypoint==null,"dismiss reached car waypoint"):
				return
			await _still(id+"-chase")
			await _press(KEY_V,JOY_BUTTON_DPAD_LEFT if pad else -1)
			await _wait(8)
			if not _check(station.first_person and world._cockpit_camera_active,"driver camera "+id):
				return
			var eye: Transform3D = world.camera.global_transform
			var near_plane: float = world.camera.near
			world._open_daylight()
			if not _check(tree.paused and is_instance_valid(world._daylight) and world._daylight.subject == car, "photo driver "+id):
				return
			world._daylight.finish()
			if not _check(world.current_car == car and world.camera.current and world.camera.global_transform == eye and world.camera.near == near_plane and station.first_person and not tree.paused, "driver restore "+id):
				return
			if id == Catalog.RELAY:
				await _press(KEY_ESCAPE)
				world.game_menu.get_buttons().daylight.pressed.emit()
				await _press(KEY_DOWN)
				await _press(KEY_ENTER)
				await tree.process_frame
				var mode = world._daylight
				if not _check(mode != null and mode.director != null and not station.first_person and not tree.paused, "van exterior from cockpit via Pause"):
					return
				await _press(KEY_BRACKETLEFT)
				await _press(KEY_BRACKETRIGHT)
				if not _check(mode.director.held and mode.director.shot != mode.Director.Shot.HERO, "van hold and skip"):
					return
				# A stationary blocker at the held lens is separate from the waterfront drive.
				var blocker := StaticBody3D.new()
				var hit := CollisionShape3D.new()
				hit.shape = BoxShape3D.new()
				blocker.add_child(hit)
				world.add_child(blocker)
				blocker.global_position = mode.drone.global_position
				await _wait(4)
				if not _check(is_instance_valid(mode) and mode.director.fallback and mode.drone.global_position.distance_to(blocker.global_position) > 1, "blocked van lens returns to chase"):
					return
				blocker.queue_free()
				await _press(KEY_ESCAPE)
				if not _check(tree.paused and world.game_menu.visible and world.camera.current and station.first_person and world.camera.near == near_plane, "return to paused van cockpit"):
					return
				await _press(KEY_ESCAPE)
			await _still(id+"-driver")
			Input.action_press("drive_accelerate")
			await _wait(80)
			Input.action_release("drive_accelerate")
			var speed: float=car.get("speed")
			if not _check(speed>1 and station.readout.x>=2 and car.is_on_floor(),"driving "+id):
				return
			await _press(KEY_V)
			world.day_night.set_hour(22.25)
			Input.action_press("drive_brake")
			await _wait(4)
			if not _check(station.stop_active and station._rail.get_surface_override_material(station._optic)==station._lit,"brake rail "+id):
				return
			await _still(id+"-stop")
			if id==Catalog.KITE:
				car.restore_damage([0.0,.84,0.0,0.0])
				await _wait(3)
				if not _check(not station.stop_active,"brake rail should fail with rear damage"):
					return
				car.repair()
				await _wait(3)
				if not _check(station.stop_active,"repair must reconnect brake rail"):
					return
			await _wait(105)
			Input.action_release("drive_brake")
			await _wait(4)
			if not _check(not station.stop_active and absf(car.get("speed"))<.15 and car.get("condition")>=99,"stop "+id):
				return
			var seated: Dictionary=world._capture_snapshot()
			if not _check(seated.occupied_car==-1 and seated.city_driver==id and session.is_valid_snapshot(session.make_snapshot(seated)),"save ID "+id):
				return
			await _press(KEY_E,JOY_BUTTON_Y if pad else -1)
			await _wait(14)
			if not _check(world.current_car==null and world.player.is_on_floor() and world.player.visual.visible,"exit "+id):
				return
			print("CITY DRIVE ",id," peak=",speed," travelled=",start.distance_to(car.global_position)," exit=",world.player.global_position)
			car_number+=1
		world.city_fleet[Catalog.R9].call("restore_damage",[.21,.79,0,.04])
		world.city_fleet[Catalog.R9].condition=61.0
		var saved: Dictionary=world._capture_snapshot()
		var bad: Dictionary=session.make_snapshot(saved.duplicate(true))
		bad.city_fleet.erase(Catalog.R9)
		if not _check(not session.is_valid_snapshot(bad),"partial fleet"):
			return
		var path: String="user://fleet-smoke-%d.json"%OS.get_process_id()
		if not _check(session.save_snapshot_to(saved,path),"save to private test file"):
			return
		var restored: Dictionary=session.read_snapshot_from(path)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if not _check(restored.has("city_fleet") and restored.cars.size()==12,"read back fleet"):
			return
		session.pending_restore=restored.duplicate(true)
		session.boot_menu_shown=true
		tree.reload_current_scene()
		await tree.scene_changed
		world=tree.current_scene
		await _wait(16)
		for id in restored.city_fleet:
			var p: Array=restored.city_fleet[id].position
			var car: CharacterBody3D=world.city_fleet[id]
			if not _check(car.global_position.distance_to(Vector3(p[0],p[1],p[2]))<.08 and car.has_meta("claimed"),"restore "+id):
				return
		var loaded: CharacterBody3D=world.city_fleet[Catalog.R9]
		if not _check(loaded.get("condition")==61.0 and is_equal_approx(loaded.get("damage_zones").y,.79),"rear damage after restore"):
			return
		session.pending_restore=session.make_snapshot(legacy)
		tree.reload_current_scene()
		await tree.scene_changed
		world=tree.current_scene
		for tick in 16:
			await _wait(1)
			var sedan: Vector3 = world.cars[0].global_position
			var alternate: Vector3 = world.city_fleet[Catalog.KITE].global_position
			if not _check(sedan.distance_to(Vector3(bay.x,.745,bay.y))<.1 and alternate.distance_to(sedan)>6,
					"old save bay conflict at tick %d, sedan %s, Kite %s" % [tick,sedan,alternate]):
				return
		print("CAMPAIGN FLEET PASS")
		tree.quit()
