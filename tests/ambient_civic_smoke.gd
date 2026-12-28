extends SceneTree
const Ledger = preload("res://scripts/ambient_civic_ledger.gd")
const Civic = preload("res://scripts/civic_services.gd")

func _initialize() -> void:
	create_timer(35.0, true, false, true).timeout.connect(func() -> void: quit(1))
	call_deferred("_verify")

func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error("AMBIENT_CIVIC: " + message)
		quit(1)
	return ok

func _verify() -> void:
	var sites: Array[Dictionary] = [
		{"site_id":"a", "station_id":"central", "district":"A", "point":Vector3.ZERO},
		{"site_id":"b", "station_id":"west", "district":"B", "point":Vector3.ONE}]
	var a = Ledger.new()
	var b = Ledger.new()
	a.configure(123, sites)
	sites.reverse()
	b.configure(123, sites)
	a.advance(20.0)
	for i in range(200):
		b.advance(0.1)
	if not _check(a.catalog() == b.catalog() and a.catalog().size() == 1 and a.catalog()[0]["state"] == "QUEUED", "seed, site order and timestep independence"):
		return
	a.advance(5.0)
	if not _check(a.catalog()[0]["state"] == "ACTIVE", "active phase"):
		return
	a.advance(13.0)
	if not _check(a.catalog()[0]["state"] == "RESOLVED" and a.open_count() == 0, "resolution"):
		return
	a.advance(50.25)
	b.restore(JSON.parse_string(JSON.stringify(a.snapshot())))
	if not _check(a.catalog() == b.catalog() and a.catalog().size() <= Ledger.MAX_CASES and b.snapshot() == a.snapshot(), "bounded JSON round trip"):
		return
	if not _check(a.catalog()[0]["created_minute"] >= 60, "expired incident removed"):
		return
	b.restore({"minute":"invalid", "fraction":4})
	if not _check(b.catalog().is_empty(), "malformed optional save fallback"):
		return
	# Static catalog semantics must also hold before scene activation.
	var probe := Civic.new()
	for site in Civic.SITES:
		var id: String = site["id"]
		var expected := Vector3((float(site["ix"]) + .5) * Civic.CELL + (-10.5 if int(site["side"]) == 0 else 10.5), 1.15, (float(site["iz"]) + .5) * Civic.CELL - 19.3)
		if not _check(probe.site_by_id(id) == site and probe.position_for(id) == expected and probe.nearest_site(expected)["id"] == id, "indexed catalog retains exact authored address and identity"):
			return
	if not _check(probe.site_by_id("missing").is_empty() and probe.position_for("missing") == Vector3.ZERO and not probe.is_open("missing"), "unknown site contract"):
		return
	if not _check(probe.is_open("seawall_pantry", 23.0) and not probe.is_open("seawall_pantry", 1.0) and probe.is_open("tide_clinic", 12.0), "midnight and 24-hour schedules"):
		return
	probe.free()
	var scene: PackedScene = load("res://scenes/main.tscn")
	var world: Node3D = scene.instantiate()
	root.add_child(world)
	await process_frame
	world.set_physics_process(false)
	var civic: Node3D = world.get_node("CivicServices")
	var by_size := {}
	var boxes := 0
	var book_materials := {}
	for node in civic.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var box := mesh_node.mesh as BoxMesh
		if box == null:
			continue
		boxes += 1
		if by_size.has(box.size) and not _check(by_size[box.size] == box, "equal civic box dimensions must reuse immutable geometry"):
			return
		by_size[box.size] = box
		if box.size.is_equal_approx(Vector3(.24, .47, .40)):
			var book_material := mesh_node.material_override as StandardMaterial3D
			if not _check(book_material != null, "library book retains its authored material"):
				return
			book_materials[book_material.albedo_color.to_html(false)] = true
	if not _check(boxes > by_size.size() and book_materials.size() == 3 and book_materials.has("b9a8cf") and book_materials.has("c8b18a") and book_materials.has("84a4a1"), "geometry shared without collapsing book color overrides"):
		return
	var live = world.get("ambient_civic")
	var dispatch = world.get("dispatch")
	var original_heat: float = world.get("heat")
	var original_history: Array = dispatch.history.duplicate(true)
	world.call("_update_ambient_civic", 25.0)
	if not _check(live.open_count() == 1 and float(world.get("heat")) == original_heat and dispatch.history == original_history and dispatch.active.is_empty(), "civilian calls must not alter player police state"):
		return
	for incident in live.catalog():
		if not _check(dispatch.stations.has(incident["station_id"]) and not str(incident["district"]).is_empty() and not (world.get_node("CivicServices").call("site_by_id", incident["site_id"]) as Dictionary).is_empty(), "actual station and civic address"):
			return
	var saved: Dictionary = world.call("_capture_snapshot")
	var previous: Dictionary = live.snapshot()
	world.get("day_night").set("paused", true)
	world.call("_update_ambient_civic", 100.0)
	if not _check(live.snapshot() == previous, "paused day clock"):
		return
	live.restore({})
	live.restore(saved["ambient_civic"])
	if not _check(live.snapshot() == previous, "world save captures ledger"):
		return
	print("AMBIENT_CIVIC_SMOKE PASS: deterministic service lifecycle, expiration, save, pause, actual registry, independent heat")
	await preload("res://tests/retire_fixture.gd").finish(self, world)
