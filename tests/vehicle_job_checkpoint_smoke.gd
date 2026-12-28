extends SceneTree
## Exercise both live vehicle job owners through the real JSON writer and
## a fresh scene. Never use the campaign save slot.
const Taxi = preload("res://scripts/taxi_job.gd")
const Freight = preload("res://scripts/freight_job.gd")
var world
var session
var failed := false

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

func _run() -> void:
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
	world.queue_free()
	await process_frame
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
	world.call("_" + kind + "_interact")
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
	world.call("_" + kind + "_interact")
	check(world.world_audio.get("_last_event")==("DOOR" if taxi else "DELIVERY"),kind+" arrival cue")
	check(not trip.active and world.cash == before + offer.reward and
		world.progression.get(kind + "_runs") == 1, kind + " one payment")
	check(not world.progression.call("settle_" + kind, 1) and world.cash == before + offer.reward,
		kind + " duplicate payment rejected")
	check(world.navigation_waypoint == (null if taxi else manual), kind + " route ownership")
	check(not world._capture_snapshot().has("vehicle_job"), kind + " cleared")
	return not failed
