extends SceneTree
## Headless integration of roads, signals, boardable transit and save serialization.
func _initialize() -> void:
	call_deferred("_check")

func _fail(message: String) -> void:
	push_error("TRANSPORT_SMOKE: " + message)
	quit(1)

func _check_signal_shape_reuse(signals: Node3D) -> bool:
	# All 160 masts retain eight independently positioned attachments.
	# Exact shape dimensions are the cache key; collision geometry is unchanged.
	var by_size: Dictionary = {}
	var attachments := 0
	var mast_count := 0
	for mast in signals.get_children():
		if not mast is StaticBody3D:
			continue
		mast_count += 1
		var count := 0
		for child in mast.get_children():
			if not child is CollisionShape3D:
				continue
			if not child.shape is BoxShape3D:
				return false
			var size: Vector3 = child.shape.size
			if by_size.has(size) and by_size[size] != child.shape:
				return false
			by_size[size] = child.shape
			count += 1
		if count != 8:
			return false
		attachments += count
	return mast_count == 160 and attachments == 1280 and by_size.size() == 6 and by_size == signals.get("_collider_shapes")

func _check_signal_grid(signals: Node3D) -> bool:
	# All 80 ordinary intersections have two solid corner masts; the authored
	# Central Exchange assembly owns its own geometry.
	var supports := signals.get_node_or_null("SignalMastsAndArms") as MultiMeshInstance3D
	if supports == null or supports.multimesh.instance_count != 960:
		return false
	for ix in range(-4, 5):
		for iz in range(-4, 5):
			if ix != 0 or iz != 0:
				for side in [-1, 1]:
					var mast := signals.get_node_or_null("SignalMast_%d_%d_%d" % [ix, iz, side]) as StaticBody3D
					if mast == null:
						return false
					var ns := mast.get_node_or_null("NS") as Node3D
					var ew := mast.get_node_or_null("EW") as Node3D
					if ns == null or ew == null:
						return false
					if ns.basis.z.dot(Vector3(0, 0, -side)) < 0.99 or ew.basis.z.dot(Vector3(-side, 0, 0)) < 0.99:
						return false
					var footing := false
					var shaft := false
					for child in mast.get_children():
						if child is CollisionShape3D and child.shape is BoxShape3D:
							var dimensions: Vector3 = child.shape.size
							if is_equal_approx(dimensions.x, 0.44) and is_equal_approx(dimensions.z, 0.44):
								footing = child.position.y - dimensions.y * 0.5 <= 0.0 and child.position.y + dimensions.y * 0.5 >= 0.32
							if is_equal_approx(dimensions.x, 0.27) and dimensions.y > 6.0:
								shaft = child.position.y - dimensions.y * 0.5 <= 0.32
					if not footing or not shaft:
						return false
			# Check phase transitions across offsets, including the second all-red.
			for tick in range(144):
				signals.set("elapsed", float(tick) * 0.5)
				var ns_phase: String = signals.call("phase_at", ix, iz, "NS")
				var ew_phase: String = signals.call("phase_at", ix, iz, "EW")
				if ns_phase != "RED" and ew_phase != "RED":
					return false
	# At (-3,-3), the corridor offset is zero. Test both travel directions
	# on both axes for red stop, approach slowdown, green and committed exit.
	var junction := Vector3(-174.0, 0, -174.0)
	for direction in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var red_time := 0.0 if absf(direction.x) > 0.5 else 36.0
		signals.set("elapsed", red_time)
		if not is_zero_approx(float(signals.call("approach_speed_cap", junction - direction * 11.0, direction, 20.0))):
			return false
		if not is_equal_approx(float(signals.call("approach_speed_cap", junction - direction * 21.0, direction, 20.0)), 8.6):
			return false
		if not is_equal_approx(float(signals.call("approach_speed_cap", junction - direction * 7.0, direction, 20.0)), 20.0):
			return false
		signals.set("elapsed", fposmod(red_time + 36.0, 72.0))
		if not is_equal_approx(float(signals.call("approach_speed_cap", junction - direction * 11.0, direction, 20.0)), 20.0):
			return false
	return true

func _check_signal_visual_phases(signals: Node3D) -> bool:
	var groups: Dictionary = signals.get("_phase_groups")
	if groups.size() != 34:
		return false
	var lamps: Dictionary = signals.get("_lamps")
	# Include backward jumps (save/clock changes), wrap and repeated refresh.
	# Verify all heads and every lens, including the two dark lenses.
	for time in [0.0, 30.0, 34.0, 36.0, 66.0, 70.0, 71.99, 0.0, 0.0, 12.5]:
		signals.set("elapsed", time)
		signals.call("_refresh")
		for ix in range(-4, 5):
			for iz in range(-4, 5):
				if ix == 0 and iz == 0:
					continue
				for side in [-1, 1]:
					var mast := signals.get_node("SignalMast_%d_%d_%d" % [ix, iz, side])
					for axis in ["NS", "EW"]:
						var head := mast.get_node(axis)
						if head.get_child_count() != 4:
							return false
						var phase: String = signals.call("phase_at", ix, iz, axis)
						for index in range(3):
							var color_name: String = ["RED", "YELLOW", "GREEN"][index]
							var lens := head.get_child(index + 1) as MeshInstance3D
							if lens == null or lens.material_override != lamps[color_name if color_name == phase else "OFF"]:
								return false
	return true

func _check_train_visual_updates(hero: Node3D) -> bool:
	var lamps: Array = hero.get("_cab_lights")
	var spots: Array = hero.get("_headlight_spots")
	var doors: Array = hero.get("_doors")
	if lamps.size() != 4 or spots.size() != 2 or doors.is_empty():
		return false
	# Exercise settled repeats, fractional motion and direction/speed changes.
	for sample in [[1, 0.0, true, 0.5], [1, 0.0, true, 0.5],
			[-1, 0.5, false, 0.1], [-1, 0.51, false, 0.5],
			[-1, 0.51, false, 0.5], [1, 2.0, false, 0.1]]:
		hero.call("set_operational_state", sample[0], sample[1], sample[2])
		hero.call("_process", sample[3])
		for entry: Dictionary in lamps:
			var lamp := entry["mesh"] as MeshInstance3D
			var material := lamp.material_override as StandardMaterial3D
			var color := Color("e2ffeb") if int(entry["end"]) == int(sample[0]) else Color("ff5269")
			if material == null or material.emission != color:
				return false
		for spot: SpotLight3D in spots:
			if spot.visible != (float(sample[1]) > 0.5 and int(spot.get_meta("end")) == int(sample[0])):
				return false
		for door: Dictionary in doors:
			var panel := door["node"] as Node3D
			var expected := Vector3(float(door["center"]) + float(door["half"]) * 0.66 * float(hero.call("door_open_fraction")), panel.position.y, panel.position.z)
			if panel.position != expected:
				return false
	# A direct visual edit must not poison a cached state; live nodes are
	# authoritative, so the next unchanged operational update repairs them.
	var first_lamp := lamps[0]["mesh"] as MeshInstance3D
	var first_spot := spots[0] as SpotLight3D
	var first_door := doors[0]["node"] as Node3D
	var old_material := first_lamp.material_override
	var old_visibility := first_spot.visible
	var old_position := first_door.position
	first_lamp.material_override = null
	first_spot.visible = not old_visibility
	first_door.position.x += 0.25
	hero.call("set_operational_state", 1, 2.0, false)
	hero.call("_process", 0.1)
	return first_lamp.material_override == old_material and first_spot.visible == old_visibility and first_door.position == old_position

func _check_bus_stop_resources(traffic: Node3D) -> bool:
	var stops: Array = traffic.get("_stops")
	var meshes := {}
	var materials := {}
	var parts: Array[MeshInstance3D] = []
	var labels: Array[Label3D] = []
	for child in traffic.get_children():
		if child is MeshInstance3D:
			parts.append(child)
			for face in child.get_children():
				if face is Label3D:
					labels.append(face)
		elif child is Label3D:
			return false
	if stops.size() != 16 or parts.size() != 32 or labels.size() != 16:
		return false
	var directions := [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.FORWARD]
	for i in range(stops.size()):
		var direction: Vector3 = directions[floori(float(i % 8) / 2.0)]
		var base: Vector3 = stops[i] + Vector3(-direction.z, 0, direction.x) * 8.0
		base.y = 0.24
		if i == 8:
			# The sign is now beside the kitchen. Dwell and boarding stay fixed.
			if stops[i] != Vector3(-157, 1.75, -170.75):
				return false
			base = Vector3(-159.89, .24, -166.23)
		for part in range(2):
			var node := parts[i * 2 + part]
			var material := node.material_override as StandardMaterial3D
			var mesh := node.mesh as BoxMesh
			var sign := part == 1
			if material == null or mesh == null:
				return false
			if mesh.size != (Vector3(1.55, 0.54, 0.19) if sign else Vector3(0.17, 2.9, 0.17)):
				return false
			if node.position != base + Vector3.UP * (2.7 if sign else 1.45):
				return false
			if material.albedo_color != (Color("d5a959") if sign else Color("b4b8b8")) or material.emission_enabled != sign:
				return false
			if sign and material.emission != Color("d5a959"):
				return false
			if meshes.has(part) and (mesh != meshes[part] or material != materials[part]):
				return false
			meshes[part] = mesh
			materials[part] = material
		var panel := parts[i * 2 + 1]
		if not panel.basis.z.is_equal_approx(Vector3(direction.z,0,-direction.x)):
			return false
		if labels[i].get_parent() != panel or labels[i].billboard != BaseMaterial3D.BILLBOARD_DISABLED:
			return false
		if not labels[i].position.is_equal_approx(Vector3(0,0,.098)) or labels[i].text != ("B / OUTER CONNECTOR" if i >= 8 else "B / CITY LOOP"):
			return false
	return meshes.size() == 2 and materials.size() == 2 and meshes[0] != meshes[1] and materials[0] != materials[1]

func _check_landing(world, at: Vector3, id: String) -> bool:
	var player: CharacterBody3D = world.player
	if world.current_transit != null or not player.global_position.is_equal_approx(at) or not player.visible or player.collision_layer != 1:
		_fail("Alighting failed at " + id)
		return false
	var shape := player.get_node("CollisionShape3D") as CollisionShape3D
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape.shape
	query.collision_mask = 1
	query.exclude = [player.get_rid()]
	query.transform = shape.global_transform
	var space := player.get_world_3d().direct_space_state
	var hits := space.intersect_shape(query)
	if not hits.is_empty():
		_fail("Blocked passenger landing " + id + " " + str(at) + " " + str(hits[0].collider.get_path()))
		return false
	var floor_check := PhysicsRayQueryParameters3D.create(at, at - Vector3.UP * 2., 1, [player.get_rid()])
	var floor_hit := space.intersect_ray(floor_check)
	if floor_hit.is_empty() or floor_hit.normal.y < .72:
		_fail("Unsupported passenger landing " + id)
		return false
	return true

func _check_passenger(world, session: Node, vehicle: Node3D, kind: String, id: String, save: bool) -> bool:
	world._toggle_transit()
	if world.current_transit != vehicle or world.transit_kind != kind:
		_fail("Wrong boarding target " + id)
		return false
	if save:
		var data: Dictionary = session.call("make_snapshot", world._capture_snapshot())
		if not session.call("is_valid_snapshot", data):
			_fail("Invalid passenger snapshot " + id)
			return false
		world._toggle_transit()
		world._apply_snapshot(data)
		if world.current_transit != vehicle or world.transit_kind != kind:
			_fail("Wrong restored passenger " + id)
			return false
	world._toggle_transit()
	return true

func _check_blocked_curb(world, bus: CharacterBody3D) -> bool:
	var wall := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(.25, 3., 12.)
	collider.shape = box
	wall.add_child(collider)
	wall.transform = bus.global_transform
	wall.position += bus.global_basis.x * 4.
	world.add_child(wall)
	world._toggle_transit()
	world._toggle_transit()
	var held: bool = world.current_transit == bus and not world.player.visible and world.player.collision_layer == 0
	wall.free()
	if not held:
		_fail("Passenger exited through a blocked curb")
		return false
	world._toggle_transit()
	if world.current_transit != null:
		_fail("No retry after curb cleared")
		return false
	return true

func _check_delivery(world, session: Node) -> bool:
	var opening = preload("res://scripts/opening_story.gd")
	world.progression.credit_once(opening.RECEIPT, opening.SEVERANCE)
	world.courier_mission.gig_economy = true
	world.venue_system.set_hour(12.)
	world._refresh_courier_target()
	var start: Vector3 = world.venue_system.venue_position("moon_noodles")
	var finish: Vector3 = world.civic_services.position_for("freight_control")
	var runs: int = world.deliveries
	var cash: int = world.cash
	var reward: int = world.courier_mission.payout()
	if not world.mission_position.is_equal_approx(start) or start.distance_to(finish) < 5.3:
		_fail("QuotaDrop pickup detached from Moon Noodles")
		return false
	world.city_details.set_focus(start)
	world.player.global_position = start
	world._advance_mission()
	if not world.carrying or not world.mission_position.is_equal_approx(finish):
		_fail("QuotaDrop pickup did not bind to Freight Control")
		return false
	var data: Dictionary = session.call("make_snapshot", world._capture_snapshot())
	if not session.call("is_valid_snapshot", data):
		_fail("Invalid in-progress courier save")
		return false
	world._apply_snapshot(data)
	if not world.carrying or not world.mission_position.is_equal_approx(finish):
		_fail("Restored order lost its customer")
		return false
	world.city_details.set_focus(finish)
	world.player.global_position = finish
	world._advance_mission()
	if world.carrying or world.deliveries != runs + 1 or reward <= 0 or world.cash != cash + reward:
		_fail("Restored delivery failed to settle the canonical order")
		return false
	return true

func _check_network(world, session: Node) -> bool:
	var stops := {}
	var traffic = world.traffic
	var rail = world.rail
	var roads = preload("res://scripts/morrow_street_graph.gd")
	var before: Dictionary = world._capture_snapshot()
	for bus in traffic.buses:
		bus.dwell_remaining = 0.
	for bus in traffic.buses:
		# Exercise one coach at a time. The second coach on this loop
		# initially occupies one of the same eight stops.
		for other in traffic.buses:
			other.collision_layer = 1 if other == bus else 0
		var original: Dictionary = bus.snapshot()
		for i in bus.stop_points.size():
			var at: Vector3 = bus.stop_points[i]
			var leg := floori(i / 2.0)
			var direction: Vector3 = bus.route[leg].direction_to(bus.route[(leg+1)%4])
			var id := "%s/%d" % [bus.vehicle_id, i]
			var right := Vector3(-direction.z, 0., direction.x)
			var start := at - direction * 17. - right * 3.25
			var junction := Vector2i((Vector2(start.x, start.z) / traffic.CELL).round())
			var edge: String = roads.legacy_edge_id(junction, junction + Vector2i(direction.x, direction.z))
			if edge.is_empty() or not roads.streets().has(edge) or not roads.legacy_position(junction).is_equal_approx(Vector2(start.x, start.z)):
				_fail("Bus stop detached from its directed street " + id)
				return false
			var state := original.duplicate()
			state.merge({"position":[at.x,at.y,at.z],"yaw":atan2(-direction.x,-direction.z),
				"next_index":(leg+1)%4,"speed":0.,"dwell":6.,"last_served":i}, true)
			bus.apply_snapshot(state)
			var curb: Vector3 = bus.alight_position()
			world.city_details.set_focus(curb)
			var landing: Vector3 = world._clear_bus_exit(bus)
			if not landing.is_finite() or landing.distance_to(curb) > 3.01:
				_fail("No reachable curb for " + id + " " + str(curb))
				return false
			if traffic.get_boardable_bus(landing + Vector3.UP * 6.) != null:
				_fail("Bus reachable from overhead platform " + id)
				return false
			world.player.global_position = landing
			if not _check_passenger(world,session,bus,"BUS",id,i==0) or not _check_landing(world,landing,id):
				return false
			if i == 0 and not _check_blocked_curb(world, bus):
				return false
			stops[Vector2(at.x,at.z)] = true
		bus.apply_snapshot(original)
	for bus in traffic.buses:
		bus.collision_layer = 1
	if stops.size()!=16 or not stops.has_all(traffic.get_map_stops()):
		_fail("Phone stops and served routes disagree")
		return false
	for i in rail.STATIONS.size():
		var step := -1 if i==rail.STATIONS.size()-1 else 1
		rail.restore({"x":rail.STATIONS[i],"current_station":i,"next_station":i+step,"direction":step,"speed":0.,"dwell":6.})
		var platform: Vector3 = rail.alight_position(true)
		var id := "m-line:%d" % i
		world.city_details.set_focus(platform)
		world.player.global_position = platform
		if not _check_passenger(world,session,rail.get_node("MorrowLineTrain"),"TRAIN",id,true) or not _check_landing(world,platform,id):
			return false
	if not _check_delivery(world,session):
		return false
	world._apply_snapshot(session.call("make_snapshot",before))
	print("NETWORK PASS 4 buses / 16 stops / 5 platforms / Moon Noodles to Freight Control")
	return true

func _check() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		_fail("Main scene not found")
		return
	var world: Node3D = scene.instantiate()
	root.add_child(world)
	await process_frame
	world.get_node("GameMenus").call("hide_for_game")
	var signals := world.get_node_or_null("TrafficSignals")
	var traffic := world.get_node_or_null("SurfaceTraffic")
	var rail := world.get_node_or_null("MorrowLine")
	var city := world.get_node_or_null("CityDetails")
	var flora := world.get_node_or_null("CityFlora")
	var session := root.get_node_or_null("GameSession")
	if signals == null or traffic == null or rail == null or session == null or city == null or flora == null:
		_fail("Transport, seed or scenery nodes are missing")
		return
	var seed_value: int = session.get("world_seed")
	if int(city.get("world_seed")) != seed_value or int(flora.get("world_seed")) != seed_value:
		_fail("City and planted flora must use the same immutable save seed")
		return
	var fleet: Dictionary = traffic.call("get_counts")
	var trains: Dictionary = rail.call("get_counts")
	if fleet.get("ambient_cars") != 25 or fleet.get("buses") != 4 or fleet.get("stops") != 16:
		_fail("Expected 25 NPC cars, four buses and sixteen curb stops: %s" % fleet)
		return
	if not _check_bus_stop_resources(traffic):
		_fail("Bus stop geometry, placement, emission, labels or shared resource identity changed")
		return
	if trains.get("stations") != 5 or trains.get("trains") != 1:
		_fail("Expected one five-station elevated line")
		return
	# The hero transit model must be attached to the actual moving train, not
	# displayed as separate scenery. All geometry is generated deterministically.
	var hero := rail.get_node_or_null("MorrowLineTrain/CicadaM8HeroVisual")
	if hero == null:
		_fail("Missing CICADA M8 playable rolling-stock visuals")
		return
	for cache in [rail.get("_station_meshes"), hero.get("_boxes"), hero.get("_rounds")]:
		var seen := {}
		for mesh in cache.values():
			seen[mesh] = 0
		for part: MeshInstance3D in rail.find_children("*","MeshInstance3D",true,false):
			if seen.has(part.mesh):
				seen[part.mesh] += 1
		if seen.is_empty() or seen.values().max() < 2 or seen.values().min() < 1:
			_fail("Station and rolling stock must reuse actual live shapes")
			return
	var live_before: Dictionary = rail.call("snapshot")
	for index in range(5):
		var board := rail.get_node_or_null("MLineStation_%02d/LiveArrivalBoard" % index) as Label3D
		if board == null or board.text != rail.call("station_board_text",index) or board.text.is_empty():
			_fail("Missing or stale live arrival display")
			return
	rail.call("restore",{"x":-232.0,"current_station":0,"next_station":1,"direction":1,"speed":0.0,"dwell":5.0})
	if not str(rail.call("station_board_text",0)).begins_with("BOARD NOW / 5s") or not str(rail.call("station_board_text",1)).begins_with("NEXT STOP"):
		_fail("Station boards do not reflect stopped train and next stop")
		return
	rail.call("restore",{"x":-232.0,"current_station":0,"next_station":1,"direction":1,"speed":0.0,"dwell":0.08})
	if rail.call("can_alight") or rail.call("boardable_from",rail.call("station_entrance",0)) or not str(rail.call("station_board_text",0)).begins_with("DOORS CLOSING"):
		_fail("Boarding, alighting and closing display disagree")
		return
	rail.call("restore",{"x":232.0,"current_station":4,"next_station":3,"direction":-1,"speed":0.0,"dwell":7.0})
	if not str(rail.call("station_board_text",4)).contains("WEST QUAY GATE") or not str(rail.call("station_board_text",3)).begins_with("NEXT STOP"):
		_fail("Reversed train destination not reflected on station boards")
		return
	if rail.call("on_platform",Vector3.ZERO,-1) or rail.call("on_platform",Vector3.ZERO,5) or not str(rail.call("station_board_text",5)).is_empty():
		_fail("Invalid station IDs must be rejected")
		return
	rail.call("restore",live_before)
	var visual_stats: Dictionary = rail.call("get_train_visual_stats")
	var audio = load("res://scripts/m_line_train_audio.gd")
	if audio.cache_count() != 2 or hero.get_node_or_null("OriginalRailRollingLoop") == null or hero.get_node_or_null("OriginalStationArrivalChime") == null:
		_fail("Real train must have cached original rolling ambience and arrival chime")
		return
	if str(hero.call("displayed_destination")) != "BRICKWATER CROSSING":
		_fail("Cab destination displays must follow the actual next station")
		return
	if int(visual_stats.get("cars", -1)) != 2 or int(visual_stats.get("glass_windows", -1)) != 16:
		_fail("Two detailed cabins with 16 windows must be present: %s" % visual_stats)
		return
	if int(visual_stats.get("door_panels", -1)) != 8 or int(visual_stats.get("bogies", -1)) != 4:
		_fail("Missing animated doors or rail running gear: %s" % visual_stats)
		return
	if int(visual_stats.get("wheels", -1)) != 16 or int(visual_stats.get("headlamps", -1)) != 4:
		_fail("Missing train wheels or bidirectional marker lamps: %s" % visual_stats)
		return
	if int(visual_stats.get("stationary_components", 0)) > 420:
		_fail("Train detail count exceeded bounded procedural scene budget")
		return
	var shell := hero.get_node_or_null("CicadaCar_West/BevelledAlloyMonocoque") as MeshInstance3D
	if shell == null or not shell.mesh is ArrayMesh:
		_fail("Cicada M8 must have a bespoke bevelled hull mesh")
		return
	var triangles: PackedVector3Array = shell.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	if triangles.size() < 200:
		_fail("Train hull lacks detailed lofted geometry")
		return
	var sleepers := rail.get_node_or_null("RailSleepers171") as MultiMeshInstance3D
	if sleepers == null or sleepers.multimesh.instance_count != 171:
		_fail("Engineered guideway must use one batched 171-sleeper mesh")
		return
	for platform_index in range(5):
		if rail.get_node_or_null("MLineStation_%02d" % platform_index) == null:
			_fail("Missing one of the five fully detailed platforms")
			return
	hero.call("set_operational_state", 1, 0.0, true)
	hero.call("_process", 0.50)
	if float(hero.call("door_open_fraction")) < 0.90:
		_fail("Train doors must visually open during the station dwell")
		return
	hero.call("set_operational_state", -1, 2.0, false)
	hero.call("_process", 0.50)
	if float(hero.call("door_open_fraction")) > 0.1:
		_fail("Train doors must visually close for departure")
		return
	if not _check_train_visual_updates(hero):
		_fail("Train visual state and settled update parity regression")
		return
	rail.call("_sync_train_visual")
	if not _check_signal_shape_reuse(signals):
		_fail("Shared immutable signal collision resources changed geometry or attachment count")
		return
	if not _check_signal_grid(signals):
		_fail("Citywide signal mounting, phase separation or approach speed regression")
		return
	if not _check_signal_visual_phases(signals):
		_fail("Shared signal phase visual parity regression")
		return
	for step in range(72):
		signals.set("elapsed", float(step))
		var ns: String = signals.call("phase_at", -3, -3, "NS")
		var ew: String = signals.call("phase_at", -3, -3, "EW")
		if ns == "GREEN" and ew == "GREEN":
			_fail("Unsafe concurrent perpendicular green at t=%d" % step)
			return
	signals.set("elapsed", 30.0)
	if signals.call("phase_at", -3, -3, "NS") != "YELLOW":
		_fail("Signal must show yellow change at 30 seconds")
		return
	signals.set("elapsed", 34.5)
	if signals.call("phase_at", -3, -3, "NS") != "RED" or signals.call("phase_at", -3, -3, "EW") != "RED":
		_fail("Signal lacks all-red clearance")
		return
	signals.set("elapsed", 36.0)
	if signals.call("phase_at", -3, -3, "EW") != "GREEN":
		_fail("East-west through phase did not open after clearance")
		return
	signals.set("elapsed", 0.0)
	var vehicle_route: Array[Vector3] = traffic.call("loop_route", -116.0, 116.0, -116.0, 116.0, 1.0)
	var a: Dictionary = traffic.call("sample_route", vehicle_route, 0.35)
	var b: Dictionary = traffic.call("sample_route", vehicle_route, 0.35)
	if a["position"] != b["position"] or a["next_index"] != b["next_index"]:
		_fail("Fixed network route sampling is not repeatable")
		return
	var world_plan = load("res://scripts/world_plan.gd")
	var manifest: Dictionary = world_plan.build_manifest(42)
	if not world_plan.valid_manifest(manifest) or world_plan.parcel_id(Vector2i(-2,1),0) != "-2,1:0":
		_fail("Authored address resolution failed")
		return
	manifest.blocks["-2,1"][0].height += 1
	if world_plan.valid_manifest(manifest):
		_fail("Displaced profile accepted")
		return
	var changed_profiles := 0
	for key in world_plan.PARCEL_CODES:
		var coordinates: PackedStringArray = str(key).split(",")
		var bx := int(coordinates[0])
		var bz := int(coordinates[1])
		for side in range(2):
			if world_plan.lot_profile(bx, bz, side, 1001) != world_plan.lot_profile(bx, bz, side, 1002):
				changed_profiles += 1
	if changed_profiles != 0:
		_fail("Former seed inputs changed canonical building profiles")
		return
	for key in world_plan.LANDMARK_BLOCKS:
		var coordinates: PackedStringArray = str(key).split(",")
		var bx := int(coordinates[0])
		var bz := int(coordinates[1])
		if world_plan.lot_variant_index(bx, bz, 1002) != 0:
			_fail("Story landmark geometry must not vary by seed")
			return
	var player: CharacterBody3D = world.get("player")
	player.global_position = rail.call("station_entrance", 0)
	if not rail.call("boardable_from", player.global_position):
		_fail("M-Line station should support street-level boarding")
		return
	world.call("_toggle_transit")
	if world.get("transit_kind") != "TRAIN":
		_fail("Player did not board the train")
		return
	world.call("_toggle_transit")
	if world.get("transit_kind") != "":
		_fail("Player could not alight at the M-Line platform")
		return
	player.global_position = Vector3(-41.0, 1.15, -104.75)
	if traffic.call("get_boardable_bus", player.global_position) == null:
		_fail("City Loop bus at the far-side stop was not reachable")
		return
	world.call("_toggle_transit")
	if world.get("transit_kind") != "BUS":
		_fail("Player did not board the bus")
		return
	var capture: Dictionary = world.call("_capture_snapshot")
	var encoded: Dictionary = session.call("make_snapshot", capture)
	if encoded.has("seed") or encoded.get("layout_id") != "morrow-bay" or not session.call("is_valid_snapshot", encoded):
		_fail("Invalid canonical world snapshot")
		return
	var temp_path := "user://tests/mobility_smoke_slot.json"
	if not session.call("save_snapshot_to", capture, temp_path):
		_fail("Could not write isolated save test slot")
		return
	var restored: Dictionary = session.call("read_snapshot_from", temp_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path))
	if restored.is_empty() or restored.has("seed") or restored.get("layout_id") != "morrow-bay":
		_fail("Canonical layout identifier was not preserved through save/load")
		return
	world.call("_apply_snapshot", restored)
	if world.get("transit_kind") != "BUS":
		_fail("Bus passenger state did not survive save/load")
		return
	if int(world.get("cash")) != int(restored.get("cash", -1)):
		_fail("Player state did not survive save/load")
		return
	world.call("_toggle_transit")
	if world.get("transit_kind") != "":
		_fail("Bus rider could not alight at a marked stop")
		return
	var bus_stop_position: Vector3 = traffic.call("get_boardable_bus", player.global_position).global_position if traffic.call("get_boardable_bus", player.global_position) != null else Vector3(-41.0, 1.75, -112.75)
	if Vector2(player.global_position.x - bus_stop_position.x, player.global_position.z - bus_stop_position.z).length() < 5.5:
		_fail("Bus alighting did not move the rider to the sidewalk")
		return
	# Explicitly exercise moving transport, not just static boarding states.
	var train_body: Node3D = rail.get_node("MorrowLineTrain")
	var old_train_x: float = train_body.position.x
	rail.set("dwell_remaining", 0.0)
	var vehicle_nodes: Array = traffic.get("fleet")
	var road_sample: Node3D = vehicle_nodes[0]
	var old_car_position: Vector3 = road_sample.global_position
	for physics_tick in range(120):
		await physics_frame
	if train_body.position.x <= old_train_x + 0.5:
		_fail("Elevated train never departed its station")
		return
	if road_sample.global_position.distance_to(old_car_position) < 0.4:
		_fail("NPC car did not move on a scheduled road lane")
		return
	if not _check_network(world, session):
		return
	session.call("start_new_game")
	if int(session.get("world_seed")) != seed_value:
		_fail("New Game changed the fixed scenery key")
		return
	print("TRANSPORT_SMOKE PASS: ", fleet, " / ", trains,
		" / saved_seed=", seed_value, " / new_seed=", session.get("world_seed"))
	await preload("res://tests/retire_fixture.gd").finish(self, world)
