extends SceneTree
const Forecourt = preload("res://scripts/synaxis_forecourt.gd")
const HQ = preload("res://scripts/synaxis_office.gd")
const CampusSurvey = preload("res://tools/qa/synaxis_campus_survey.gd")
## Headless composition test for the generated city. Also exercises world startup.
func _initialize() -> void:
	call_deferred("_check")

func _check_static_primitives() -> bool:
	# Exercise independent city lifetime and the bounded overflow path.
	var fixture := preload("res://scripts/city_details.gd").new()
	var size := Vector3(1.25, 2.5, 3.75)
	var shape: BoxShape3D = fixture.call("_static_box_shape", size)
	var mesh: BoxMesh = fixture.call("_static_box_mesh", size)
	var same: bool = shape == fixture.call("_static_box_shape", size) and mesh == fixture.call("_static_box_mesh", size)
	var distinct: bool = shape != fixture.call("_static_box_shape", size + Vector3.ONE) and mesh != fixture.call("_static_box_mesh", size + Vector3.ONE)
	for i in range(150):
		var extent := Vector3(float(i) + 10.0, 2.0, 3.0)
		var other_shape: BoxShape3D = fixture.call("_static_box_shape", extent)
		var other_mesh: BoxMesh = fixture.call("_static_box_mesh", extent)
		if other_shape.size != extent or other_mesh.size != extent:
			fixture.free()
			return false
	var bounded: bool = fixture.get("_static_box_shapes").size() == 128 and fixture.get("_static_box_meshes").size() == 128
	fixture.free()
	return same and distinct and bounded and shape.size == size and mesh.size == size

func _check_forecourt() -> bool:
	var site := Forecourt.new()
	root.add_child(site)
	var ok := Forecourt.BLOCK == HQ.BLOCK and Forecourt.ORIGIN.is_equal_approx(HQ.ORIGIN)
	var paving := site.get_node_or_null("ForecourtPaving") as MeshInstance3D
	ok = ok and paving != null and (paving.mesh as PlaneMesh).size.is_equal_approx(Forecourt.FRONTAGE.size)
	var count := 0
	for child in site.get_children():
		if child is not StaticBody3D:
			continue
		var body := child as StaticBody3D
		var shape := body.get_child(0) as CollisionShape3D
		var extent := (shape.shape as BoxShape3D).size
		var footprint := Rect2(Vector2(body.position.x-extent.x*.5,body.position.z-extent.z*.5),Vector2(extent.x,extent.z))
		ok = ok and Forecourt.FRONTAGE.encloses(footprint)
		ok = ok and not footprint.intersects(Rect2(-Forecourt.CLEAR_HALF_WIDTH,Forecourt.FRONTAGE.position.y,Forecourt.CLEAR_HALF_WIDTH*2.0,Forecourt.FRONTAGE.size.y))
		ok = ok and absf(body.position.y-extent.y*.5-Forecourt.GROUND)<.005
		count += 1
	ok = ok and count == Forecourt.PLANTERS.size()+Forecourt.BOLLARDS.size()
	site.free()
	return ok

func _check() -> void:
	if not _check_forecourt():
		push_error("Synaxis forecourt asset fit, surface or pedestrian clearance invalid")
		quit(1)
		return
	if not _check_static_primitives():
		push_error("Static city primitive resource identity, size or cache bound changed")
		quit(1)
		return
	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		push_error("Unable to load main scene")
		quit(1)
		return
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	await process_frame
	var city := world.get_node_or_null("CityDetails")
	if city == null:
		push_error("CityDetails was never instantiated")
		quit(1)
		return
	var stats: Dictionary = city.call("get_city_stats")
	if int(stats.get("buildings", 0)) != 112:
		push_error("Expected 112 authored building shells, got %s" % stats)
		quit(1)
		return
	if int(stats.get("storefronts", 0)) != 112:
		push_error("All procedural building fronts must have signs and shop treatment")
		quit(1)
		return
	if int(stats.get("authored_lots", 0)) != 112:
		push_error("All 112 parcel buildings should come from fixed design manifest: %s" % stats)
		quit(1)
		return
	if int(stats.get("landmarks", 0)) != 8:
		push_error("Authored landmarks missing: %s" % stats)
		quit(1)
		return
	if int(stats.get("batched_details", 0)) < 3000:
		push_error("Procedural dressing unexpectedly sparse: %s" % stats)
		quit(1)
		return
	var expected := {
		Vector3(-29, 0, -29): "VESPER MARKET",
		Vector3(29, 0, -29): "GLASSLINE",
		Vector3(-29, 0, 29): "BRICKWATER",
		Vector3(29, 0, 29): "AFTERHOURS",
		Vector3(-29, 0, -203): "NORTH QUAY",
		Vector3(-203, 0, 29): "WEST DOCKS",
		Vector3(203, 0, 29): "HORIZON GARDENS",
		Vector3(29, 0, 203): "SOUTHWORKS"
	}
	for point in expected:
		if city.call("get_district_at", point) != expected[point]:
			push_error("District lookup mismatch at %s" % point)
			quit(1)
			return
	var clock: Node = world.get("day_night")
	clock.set_process(false)
	clock.call("set_hour", 12.0)
	var late_color := Color("d4a1f3")
	var late_emitter: StandardMaterial3D = city.call("_material", late_color, true)
	var late_matte: StandardMaterial3D = city.call("_material", late_color, false)
	var registered: Array = city.get("_emissive_materials")
	if late_emitter.emission_energy_multiplier != 0.0 or not registered.has(late_emitter) or registered.has(late_matte):
		push_error("New streamed material must immediately inherit daytime glow state")
		quit(1)
		return
	clock.call("set_hour", 0.0)
	var updates := int(city.get("_emissive_updates"))
	if not is_equal_approx(late_emitter.emission_energy_multiplier, 2.35):
		push_error("Registered emissive palette failed midnight transition")
		quit(1)
		return
	for i in 12:
		city.call("set_night_factor", 1.0)
	if int(city.get("_emissive_updates")) != updates:
		push_error("Unchanged night plateau rewrites entire city emissive palette")
		quit(1)
		return
	if city.call("_material", late_color, true) != late_emitter:
		push_error("Palette identity must remain stable")
		quit(1)
		return
	var palette: Dictionary = city.get("_palette")
	if palette.has("1c2736_matte"):
		push_error("Legacy raised grime material still allocated")
		quit(1)
		return
	# Survey actual streamed building and parking, not a guessed footprint.
	city.call("set_focus",HQ.ENTRY)
	var office := city.call("synaxis_headquarters") as Node3D
	if office==null:
		push_error("Campus survey requires actual streamed HQ")
		quit(1)
		return
	var survey := CampusSurvey.survey(office)
	if not _check_campus_survey(survey):
		push_error("Synaxis campus survey drift: "+str(survey))
		quit(1)
		return
	var parking := office.get_node("FounderParking")
	var paving := parking.get_node("ParkingSurface") as MeshInstance3D
	var rear := paving.position.z+(paving.mesh as BoxMesh).size.z*.5
	for child in parking.get_children():
		if child is not MeshInstance3D:
			continue
		var mesh := child as MeshInstance3D
		if not mesh.mesh is BoxMesh:
			continue
		var id := str(mesh.name)
		if not id.begins_with("EmployeeLine") and not id.begins_with("EmployeeStop"):
			continue
		if mesh.position.z+(mesh.mesh as BoxMesh).size.z*.5>rear+.001:
			push_error("Parking marking or stop extends beyond curb-aligned surface")
			quit(1)
			return
	print("SYNAXIS_CAMPUS_SURVEY: ",survey)
	if not await preload("res://tests/retire_fixture.gd").release(self,world):
		quit(1)
		return
	print("CITY_SMOKE PASS: ", stats)
	quit(0)

func _check_campus_survey(s: Dictionary) -> bool:
	return (is_equal_approx(float(s["existing_area_m2"]),340.0)
		and is_equal_approx(float(s["candidate_area_m2"]),900.0)
		and bool(s["site_contains_candidate"])
		and bool(s["candidate_preserves_entry_x"])
		and bool(s["candidate_requires_redevelopment"])
		and float(s["west_clear_m"])>=CampusSurvey.PEDESTRIAN_BAND
		and float(s["east_clear_m"])>=CampusSurvey.SERVICE_LANE+CampusSurvey.PEDESTRIAN_BAND
		and float(s["north_clear_m"])>=5.4
		and float(s["south_clear_m"])>=5.4
		and float(s["neighbor_overlap_m2"])>200.0
		and float(s["parking_overlap_m2"])>140.0
		and float(s["alley_overlap_m2"])>90.0
		and is_zero_approx(float(s["forecourt_overlap_m2"]))
		and float(s["parking_over_curb_m"])<.001)
