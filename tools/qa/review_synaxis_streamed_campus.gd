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
	capsule.radius=.45
	capsule.height=1.9
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape=capsule
	for leg in [[Vector3(7.1,1.0,4.5),Vector3(15.5,1.0,4.5)],[Vector3(15.5,1.0,4.5),Vector3(15.5,1.0,20.5)],[Vector3(15.5,1.0,20.5),Vector3(21.0,1.0,20.5)],[Vector3(21.0,1.0,20.5),Vector3(21.0,1.0,21.25)],[Vector3(21.0,1.0,21.25),Vector3(24.215,1.0,21.25)],[Vector3(24.215,1.0,21.25),Vector3(24.215,1.0,20.60)],[Vector3(15.5,1.0,20.5),Vector3(15.5,1.0,24)]]:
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
	# Furnishings use imported meshes, exact metric bounds and shared resources.
	var furnishings := office.get_node("RetainedCampusReview/CampusFurnishings")
	var first_table := furnishings.get_node("MeetingTable0") as MeshInstance3D
	var second_table := furnishings.get_node("MeetingTable1") as MeshInstance3D
	var chairs := furnishings.get_node("AuthoredTaskChairs") as MultiMeshInstance3D
	var chair_source = preload("res://scripts/synaxis_chair_asset.gd")
	if not first_table.mesh is ArrayMesh or first_table.mesh!=second_table.mesh or chairs.multimesh.mesh!=chair_source.mesh_resource() or chairs.multimesh.instance_count!=12:
		_fail("Conference/training furniture must reuse shared authored meshes")
		return
	# Every annex chair already has a fitted physics owner, not a duplicate batch body.
	if furnishings.has_node("TaskChairCollision"):
		_fail("Annex task chairs have duplicate physics ownership")
		return
	var owners:Array[StaticBody3D]=[]
	for node in furnishings.get_children():
		if node is StaticBody3D and str(node.name).begins_with("MeetingChairCollision"):
			owners.append(node)
	if owners.size()!=12:
		_fail("Expected twelve independently owned annex chair bodies")
		return
	var annex_source=preload("res://scripts/synaxis_campus_furnishings.gd")
	var used:Dictionary={}
	for at:Vector3 in annex_source.TABLE_CENTERS:
		for x:float in [-1.10,0.0,1.10]:
			for side:float in [-1.0,1.0]:
				var pose:Transform3D=chair_source.pose(at+Vector3(x,0,side*1.16),-side,1.0)
				var bounds:AABB=pose*chair_source.mesh_resource().get_aabb()
				var matching:StaticBody3D
				for owner in owners:
					if owner.position.is_equal_approx(bounds.get_center()):
						matching=owner
						break
				if matching==null or used.has(matching) or matching.collision_layer!=1 or matching.get_child_count()!=1:
					_fail("Missing unique annex chair owner")
					return
				var shape:=matching.get_child(0) as CollisionShape3D
				if shape==null or shape.disabled or not shape.shape is BoxShape3D or not (shape.shape as BoxShape3D).size.is_equal_approx(bounds.size):
					_fail("Annex chair collider differs from authored mesh bounds")
					return
				used[matching]=true
				query.transform=Transform3D(Basis.IDENTITY,furnishings.to_global(pose.origin+Vector3.UP*.98))
				query.motion=Vector3.ZERO
				var hits:=0
				for hit in space.intersect_shape(query,64):
					if hit["collider"]==matching:
						hits+=1
				if hits!=1:
					_fail("Actual player capsule misses annex chair or reports duplicate owner")
					return
	print("ANNEX_CHAIR_OWNERSHIP PASS: twelve fitted unique chair bodies and player capsule contacts")
	for table_view: MeshInstance3D in [first_table,second_table]:
		var bounds: AABB = table_view.transform*table_view.mesh.get_aabb()
		var body := furnishings.get_node(str(table_view.name)+"Collision") as StaticBody3D
		if absf(bounds.position.y)>.002 or absf(bounds.size.x-3.4)>.02 or not body.position.is_equal_approx(bounds.get_center()) or not (body.get_child(0).shape as BoxShape3D).size.is_equal_approx(bounds.size):
			_fail("Meeting table dimensions or physical surface drift")
			return
	var copier := furnishings.get_node("RecordsCopier") as MeshInstance3D
	var far := furnishings.get_node("RecordsCopierFar") as MeshInstance3D
	if copier.mesh.get_faces().size()<=far.mesh.get_faces().size() or copier.visibility_range_end!=far.visibility_range_begin or furnishings.get_node_or_null("RecordsCopierCollision")==null:
		_fail("Records copier must use existing LOD and matching physical body")
		return
	for leg in [[Vector3(12,1.0,4.5),Vector3(12,1.0,.0)],[Vector3(23,1.0,4.5),Vector3(23,1.0,.0)]]:
		query.transform=Transform3D(Basis.IDENTITY,office.to_global(leg[0]))
		query.motion=leg[1]-leg[0]
		var sweep := space.cast_motion(query)
		if sweep.size()!=2 or sweep[0]<.999:
			_fail("Meeting room furniture blocks approach "+str(leg))
			return
	# Check the actual radar instance, not a parallel static drawing.
	var radar: Control = office.get("_radar")
	var edges: Array = radar.get("_campus_wall_edges")
	var candidate_edges: Array = office.get_node("RetainedCampusReview").get_meta("radar_wall_edges")
	if edges.size()!=19 or edges!=candidate_edges:
		_fail("Radar walls are not synchronized with candidate physics")
		return
	for edge in edges:
		if is_equal_approx(edge[0].x,8.5) and is_equal_approx(edge[1].x,8.5) and minf(edge[0].y,edge[1].y)<4.5 and maxf(edge[0].y,edge[1].y)>4.5:
			_fail("Radar incorrectly closes the east entrance")
			return
	var table_datum := Review.breakroom_point(Vector3(-4.2,0,8.12))
	if not (radar.get("_campus_table") as Vector2).is_equal_approx(Vector2(table_datum.x,table_datum.z)):
		_fail("Radar furniture does not match moved room")
		return
	# The original authored room must fit without rescaling any furniture.
	var art := office.get_node("BreakroomArt") as Node3D
	var kit := art.get_node("AuthoredRoom")
	for id in ["Floor","Table","DiningChair1","DiningChair2","Casework","Sink","Microwave","Espresso","RearWall","Luminaires"]:
		var view := kit.find_child(id,true,false) as MeshInstance3D
		if view==null:
			_fail("Missing relocated authored component "+id)
			return
		var bounds := office.global_transform.affine_inverse()*view.global_transform*view.mesh.get_aabb()
		var footprint := Rect2(Vector2(bounds.position.x,bounds.position.z),Vector2(bounds.size.x,bounds.size.z))
		if not Review.BREAKROOM_BOUNDS.grow(.06).encloses(footprint):
			_fail("Authored component crosses new room boundary "+id+" "+str(footprint))
			return
	var table := Review.breakroom_point(Vector3(-4.2,.76,8.12))
	var counter := Review.breakroom_point(Vector3(-7.94,.936,8.9))
	for at: Vector3 in [table,counter]:
		var world_at := office.to_global(at)
		var ray := PhysicsRayQueryParameters3D.create(world_at+Vector3.UP*.6,world_at-Vector3.UP*.05)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or absf(float(hit["position"].y)-world_at.y)>.015:
			_fail("Relocated furnishing collision contact "+str(at))
			return
	office.begin_prologue()
	var trigger := Review.breakroom_point(HQ.BREAKROOM_POINT)
	if not office.breakroom_reachable(office.to_global(trigger)) or office.breakroom_reachable(office.to_global(HQ.BREAKROOM_POINT)) or office.needs_recovery(office.to_global(trigger)):
		_fail("Breakroom trigger or chapter bounds did not follow the new room")
		return
	var cast: Dictionary = office.get("_staff")
	var specs = preload("res://scripts/synaxis_cast.gd").STAFF
	for spec in specs:
		if spec["id"] in ["dev","rina"]:
			var actor := cast[spec["id"]] as Node3D
			if not actor.position.is_equal_approx(Review.breakroom_point(spec["position"])) or not is_equal_approx(cos(actor.rotation.y-float(spec["yaw"])), -1.0):
				_fail("Breakroom cast placement or facing drift")
				return
	var camera := Camera3D.new()
	root.add_child(camera)
	office.breakroom_camera(camera)
	if not camera.global_position.is_equal_approx(office.to_global(Review.breakroom_point(Vector3(-7.25,2.15,6.65)))):
		_fail("Breakroom dialogue camera did not rotate with room")
		return
	camera.free()
	if not office.needs_recovery(office.to_global(Vector3(15.5,1.15,24.0))):
		_fail("Rear aperture cannot bypass offboarding")
		return
	# Require grounded support along all three exterior pedestrian bands,
	# not a successful horizontal sweep through empty space.
	for leg in [[Vector3(9.35,0,-9.75),Vector3(29.7,0,-9.75)],[Vector3(29.7,0,-9.75),Vector3(29.7,0,24.2)],[Vector3(29.7,0,24.2),Vector3(15.5,0,24.2)]]:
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
			query.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*1.0)
			query.motion=Vector3.ZERO
			var overlaps := space.intersect_shape(query,8)
			if not overlaps.is_empty():
				var names: PackedStringArray = []
				for overlap in overlaps:
					var collider := overlap.get("collider") as Node
					if collider!=null:
						names.append(str(collider.get_path()))
				_fail("Exterior walk obstruction "+str(at)+" colliders="+str(names))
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
