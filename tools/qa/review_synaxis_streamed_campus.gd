extends SceneTree
## Standalone streamed-city witness. Not a gameplay/save entry point.
const City = preload("res://scripts/city_details.gd")
const HQ = preload("res://scripts/synaxis_office.gd")
const Review = preload("res://scripts/synaxis_campus_review.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _fail(message: String) -> void:
	push_error("STREAMED_CAMPUS FAIL: "+message)
	quit(1)

func _verify() -> void:
	var directory := OS.get_environment("NIGHTGRID_CAMPUS_REVIEW_DIR")
	var candidate := Review.prepare(directory)
	if candidate==null:
		_fail("Supply the verified scratch GLB and its matching manifest in an absolute review directory")
		return
	var city := City.new()
	city.configure_campus_review(candidate)
	root.add_child(city)
	city.generate()
	city.set_focus(HQ.ENTRY)
	var office := city.synaxis_headquarters()
	if office==null or office.get_node_or_null("RetainedCampusReview")==null:
		_fail("Campus not installed in streamed HQ")
		return
	var chunk := office.get_parent()
	if chunk.get_node_or_null("WalkInLot_1")!=null or office.get_node_or_null("EastWallCollision")!=null or office.get_node_or_null("GroundEnvelope/Indirect")!=null:
		_fail("Overlapping old parcel, east collider, or stale lighting atlas")
		return
	if office.get_node("GroundEnvelope/Shell/Walls").visible or office.get_node_or_null("FounderParking")==null or chunk.get_node_or_null("SynaxisForecourt")==null:
		_fail("Original wall should be retired while parking and forecourt survive")
		return
	var stats: Dictionary = city.get_city_stats()
	if int(stats["buildings"])!=111:
		_fail("Review atlas should account for consolidated lot")
		return
	await physics_frame
	await physics_frame
	var space := office.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius=.32
	capsule.height=1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape=capsule
	for leg in [[Vector3(7.1,.95,4.5),Vector3(15.5,.95,4.5)],[Vector3(15.5,.95,4.5),Vector3(15.5,.95,20.5)],[Vector3(15.5,.95,20.5),Vector3(23,.95,20.5)],[Vector3(15.5,.95,20.5),Vector3(15.5,.95,24)]]:
		var a := office.to_global(leg[0])
		var b := office.to_global(leg[1])
		var steps := maxi(1,ceili(a.distance_to(b)/.15))
		for i in range(steps+1):
			query.transform=Transform3D(Basis.IDENTITY,a.lerp(b,float(i)/float(steps)))
			query.motion=Vector3.ZERO
			if not space.intersect_shape(query,1).is_empty():
				_fail("Actual streamed capsule overlap "+str(query.transform.origin))
				return
		query.transform=Transform3D(Basis.IDENTITY,a)
		query.motion=b-a
		var sweep := space.cast_motion(query)
		if sweep.size()!=2 or sweep[0]<.999:
			_fail("Actual streamed capsule sweep blocked "+str(a)+" -> "+str(b))
			return
	# Require grounded support along all three exterior pedestrian bands,
	# not a successful horizontal sweep through empty space.
	for leg in [[Vector3(9,0,-9.75),Vector3(29.7,0,-9.75)],[Vector3(29.7,0,-9.75),Vector3(29.7,0,24.2)],[Vector3(29.7,0,24.2),Vector3(15.5,0,24.2)]]:
		var a := office.to_global(leg[0])
		var b := office.to_global(leg[1])
		var steps := maxi(1,ceili(a.distance_to(b)/.25))
		for i in range(steps+1):
			var at := a.lerp(b,float(i)/float(steps))
			var ray := PhysicsRayQueryParameters3D.create(at+Vector3.UP*.15,at-Vector3.UP*.15)
			var support := space.intersect_ray(ray)
			if support.is_empty() or absf(float(support["position"].y)-office.global_position.y)>.012:
				_fail("Exterior walk surface missing or uneven "+str(at))
				return
			query.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*.95)
			query.motion=Vector3.ZERO
			if not space.intersect_shape(query,1).is_empty():
				_fail("Exterior walk obstruction "+str(at))
				return
	# City streaming must restore the candidate when the parcel is revisited.
	city.set_focus(Vector3(-174,0,174))
	await process_frame
	city.set_focus(HQ.ENTRY)
	var reopened := city.synaxis_headquarters()
	if reopened==null or reopened.get_node_or_null("RetainedCampusReview")==null or reopened.get_parent().get_node_or_null("WalkInLot_1")!=null:
		_fail("Review parcel ownership lost across streaming")
		return
	print("STREAMED_CAMPUS PASS: retained HQ and parking, annex corridor, rear aperture, reload ownership")
	quit()
