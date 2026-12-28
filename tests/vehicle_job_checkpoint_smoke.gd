extends SceneTree
## Exercise both live vehicle job owners through the real JSON writer and
## a fresh scene. Never use the campaign save slot.
const Taxi = preload("res://scripts/taxi_job.gd")
const Freight = preload("res://scripts/freight_job.gd")
var world
var session
var failed := false
var capture:=OS.get_environment("NIGHTGRID_TAXI_CAPTURE")

func render_rider(label:String,car:CharacterBody3D)->void:
	var camera:Camera3D=world.camera
	camera.global_position=car.global_position+Vector3(4,2.5,6.5)
	camera.look_at(car.global_position+Vector3(0,.3,1.8),Vector3.UP)
	await RenderingServer.frame_post_draw
	if not label.is_empty():
		check(root.get_texture().get_image().save_png(capture.path_join(label+".png"))==OK,"taxi capture "+label)

func blocked_approach(car:CharacterBody3D,kerb:Vector3)->void:
	var barrier:=StaticBody3D.new()
	var collider:=CollisionShape3D.new()
	collider.shape=BoxShape3D.new()
	barrier.add_child(collider)
	world.add_child(barrier)
	barrier.global_position=kerb.lerp(car.global_position,.5)+Vector3.UP*.5
	await physics_frame
	await physics_frame
	check(world._taxi_path(kerb).is_empty(),"blocked passenger approach")
	barrier.queue_free()
	await physics_frame
	await physics_frame


func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error("VEHICLE CHECKPOINT: " + message)
		failed = true
	return ok

func boot() -> void:
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.game_menu.hide_for_game()
	world.day_night.paused = true
	world.set_physics_process(false)
	world.set_process(false)

func _run() -> void:
	if not capture.is_empty() and (DisplayServer.get_name()=="headless" or not capture.is_absolute_path() or DirAccess.make_dir_recursive_absolute(capture)!=OK):
		quit(1)
		return
	session = root.get_node("GameSession")
	session.boot_menu_shown = true
	boot()
	await process_frame
	var path := "user://tests/trip-%d.json" % OS.get_process_id()
	for kind in ["taxi", "freight"]:
		if not await exercise(kind, path):
			break
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	if not failed:
		print("VEHICLE CHECKPOINT PASS")
	quit(1 if failed else 0)

func exercise(kind: String, path: String) -> bool:
	var taxi := kind == "taxi"
	var offer := Taxi.offer(0) if taxi else Freight.offer(0)
	var before: int = world.cash
	var car: CharacterBody3D = world.cars[0]
	var original := car.get_instance_id()
	world.current_car = car
	car.set("occupied", true)
	car.set("speed", 0.0)
	car.global_position = Vector3(offer.pickup.x, .8, offer.pickup.y)
	if taxi:
		car.set_physics_process(false)
		car.rotation.y=-PI/2
		check(world._taxi_path(car.global_position).is_empty(),"reject parking on the passenger")
		await blocked_approach(car,Taxi.waiting_point(offer))
		if not capture.is_empty():
			await render_rider("",car)
		world._taxi_interact()
		if not check(world._taxi_boarding() and not world.save_availability().allowed,"pending boarding is not a checkpoint"):
			return false
		car.set("speed", 3.0)
		world._update_taxi(1.0/60.0)
		check(not world._taxi.active and not world._taxi_rider.visible and world.current_car==car and world.cash==before,"pulling away cancels without charge or input lock")
		car.set("speed", 0.0)
		world._taxi_interact()
		world._taxi_interact()
		check(not world._taxi.active and not world._taxi_rider.visible,"cancel boarding")
	world.call("_" + kind + "_interact")
	if taxi:
		var last:=Taxi.waiting_point(offer)
		var peak:=0.0
		for i in 900:
			car.hero_visual.update_motion(0.,0.,false,true,false,1.0/60.0)
			world._update_taxi(1.0/60.0)
			world._update_taxi_waiting_rider(1.0/60.0)
			peak=maxf(peak,last.distance_to(world._taxi_rider.global_position))
			last=world._taxi_rider.global_position
			if not capture.is_empty():
				await render_rider("board-%03d"%i if i in [0,110,190,211,226,240,258] else "",car)
			if world._taxi_rider.is_seated():
				break
		check(car.hero_visual.get_node("PassengerDoor").rotation.y>.95,"door open at entry")
		print("TAXI boarding peak step (m) ",peak)
		if not check(peak<.1 and world._taxi_rider.is_seated() and world._taxi.elapsed==0.0,"continuous boarding without fare time or distance"):
			return false
	check(world.world_audio.get("_last_event")==("DOOR" if taxi else "PICKUP"),kind+" boarding or loading cue")
	var trip = world.get("_" + kind)
	if not check(trip.active and world.navigation_waypoint == offer.drop, kind + " pickup"):
		return false
	var manual := Vector2(58, 0)
	if not taxi:
		world.set_navigation_waypoint(manual, false)
	car.set("speed", 6.0)
	check(not world.save_availability().allowed, kind + " rolling save")
	car.set("speed", 0.0)
	world.heat = 2.0
	check(not world.save_availability().allowed, kind + " wanted save")
	world.heat = 0.0
	for i in range(1, 31):
		car.global_position.x += 1.0
		world.call("_update_" + kind, 1.0/60.0)
	var state: Dictionary = world._capture_snapshot()
	if not check(session.save_snapshot_to(state, path), kind + " write"):
		return false
	var data: Dictionary = session.read_snapshot_from(path)
	if not check(data.has("vehicle_job"), kind + " reread"):
		return false
	var bad := {"version":2, "kind":"race", "vehicle":"street:kestrel_02", "sequence":2,
		"meters":0, "elapsed":Taxi.LIMIT, "guided":1}
	for key in bad:
		var altered := data.duplicate(true)
		altered.vehicle_job[key] = bad[key]
		check(not session.is_valid_snapshot(altered), kind + " invalid " + key)
	var stale := data.duplicate(true)
	stale.progression[kind + "_runs"] = 1
	check(not session.is_valid_snapshot(stale), kind + " paid sequence")
	var legacy := data.duplicate(true)
	legacy.erase("vehicle_job")
	check(session.is_valid_snapshot(legacy), kind + " pre-checkpoint save")
	world.queue_free()
	await process_frame
	session.pending_restore = data
	boot()
	car = world.current_car
	trip = world.get("_" + kind)
	if not check(trip.active and car != null and trip.vehicle_id == car.get_instance_id() and
			trip.vehicle_id != original and is_equal_approx(trip.meters, 30.0) and world.cash == before,
			kind + " live car and unpaid distance"):
		return false
	if taxi:
		car.set_physics_process(false)
		check(is_equal_approx(trip.elapsed, .5) and world._taxi_rider.is_seated() and
			world._taxi_rider.get_parent() == car and world.navigation_waypoint == offer.drop,
			"fare clock, rider and destination")
	else:
		check(world._freight_case.get_parent() == car and world.navigation_waypoint == manual,
			"cargo mount and custom waypoint")
	var cursor: Vector2 = trip.previous
	while cursor != offer.drop:
		cursor = cursor.move_toward(offer.drop, 1.0)
		car.global_position = Vector3(cursor.x, .8, cursor.y)
		world.call("_update_" + kind, 1.0/60.0)
	if taxi:
		await blocked_approach(car,Taxi.arrival_point(offer))
		if not capture.is_empty():
			await render_rider("restored",car)
	var seat:Vector3=world._taxi_rider.global_position if taxi else Vector3.ZERO
	world.call("_" + kind + "_interact")
	if taxi:
		var peak:=0.0
		var near_curb:=false
		for i in 1250:
			car.hero_visual.update_motion(0.,0.,false,true,false,1.0/60.0)
			world._update_taxi_waiting_rider(1.0/60.0)
			if not capture.is_empty():
				await render_rider("exit-%03d"%i if i in [0,24,52,80,162,255] else "",car)
			if not world._taxi_rider.is_departing():
				break
			var point:Vector3=world._taxi_rider.global_position
			peak=maxf(peak,seat.distance_to(point))
			near_curb=near_curb or point.distance_to(Taxi.arrival_point(offer))<.05
			seat=point
		check(not car.hero_visual.get_node("PassengerDoor").visible and car.hero_visual._closed_body==null,"closed shell restored")
		print("TAXI departure peak step (m) ",peak)
		check(peak<.1 and near_curb and not world._taxi_rider.visible and world._taxi_rider.get_parent()==world,"continuous step out and return to sidewalk")
	check(world.world_audio.get("_last_event")==("DOOR" if taxi else "DELIVERY"),kind+" arrival cue")
	check(not trip.active and world.cash == before + offer.reward and
		world.progression.get(kind + "_runs") == 1, kind + " one payment")
	check(not world.progression.call("settle_" + kind, 1) and world.cash == before + offer.reward,
		kind + " duplicate payment rejected")
	check(world.navigation_waypoint == (null if taxi else manual), kind + " route ownership")
	check(not world._capture_snapshot().has("vehicle_job"), kind + " cleared")
	return not failed
