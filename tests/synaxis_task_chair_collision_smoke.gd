extends SceneTree
const Office=preload("res://scripts/synaxis_office.gd")
const Chair=preload("res://scripts/synaxis_chair_asset.gd")
const Floor=preload("res://scripts/synaxis_workfloor.gd")
const Executive=preload("res://scripts/synaxis_executive_floor.gd")
const Basement=preload("res://scripts/synaxis_basement.gd")
func _initialize()->void:
	call_deferred("_run")
func _fail(reason:String)->void:
	push_error("SYNAXIS_CHAIR_COLLISION FAIL: "+reason)
	quit(1)
func _run()->void:
	var office:=Office.new()
	office.position=Office.ORIGIN
	root.add_child(office)
	office.begin_prologue()
	await physics_frame
	await physics_frame
	var floors:Array=office.get("_workfloors").duplicate()
	floors.append(office.get("_executive_floor"))
	floors.append(office.get("_basement"))
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.45
	capsule.height=1.9
	var actor:=CharacterBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=capsule
	actor.add_child(shape)
	root.add_child(actor)
	var bounds:=Chair.mesh_resource().get_aabb()
	var total:=0
	var sweep_count:=0
	for floor:Node3D in floors:
		var level:int=floor.get("level")
		var survey:Node3D
		if floor is Executive:
			survey=Executive.new()
		elif floor is Basement:
			survey=Basement.new()
		else:
			survey=Floor.new()
		survey.set("level",level)
		survey.set("survey_static_datums",true)
		root.add_child(survey)
		var poses:Array=survey.get("_chair_poses").duplicate()
		survey.free()
		var body:=floor.get_node_or_null("TaskChairCollision") as StaticBody3D
		var visual:=floor.get_node_or_null("AuthoredTaskChairs") as MultiMeshInstance3D
		if body==null or visual==null or body.get_child_count()!=poses.size() or visual.multimesh.instance_count!=poses.size() or poses.is_empty():
			_fail("Missing actual chair collider inventory "+str(level))
			return
		var query:=PhysicsShapeQueryParameters3D.new()
		query.shape=capsule
		query.collision_mask=1
		query.exclude=[actor.get_rid()]
		var space:=floor.get_world_3d().direct_space_state
		for i in poses.size():
			var pose:Transform3D=poses[i]
			var collider:=body.get_node_or_null("Chair%03d"%i) as CollisionShape3D
			if collider==null or collider.disabled or not collider.shape is BoxShape3D:
				_fail("Missing chair shape "+str(level)+"/"+str(i))
				return
			var expected:=Transform3D(pose.basis.orthonormalized(),pose*bounds.get_center())
			if not collider.transform.is_equal_approx(expected) or not (collider.shape as BoxShape3D).size.is_equal_approx(bounds.size*pose.basis.get_scale()):
				_fail("Chair mesh/collision datum mismatch")
				return
			query.transform=Transform3D(Basis.IDENTITY,floor.to_global(pose.origin+Vector3.UP*.98))
			var found:=false
			for hit in space.intersect_shape(query,64):
				if hit["collider"]==body and hit["shape"]==i:
					found=true
					break
			if not found:
				_fail("Player capsule can overlap chair without detecting its collider "+str(level)+"/"+str(i))
				return
			total+=1
			# Only sweep from a genuinely clear approach, not from inside
			# adjacent desks, partitions or neighboring chairs.
			for direction:Vector3 in [pose.basis.z.normalized(),-pose.basis.z.normalized(),pose.basis.x.normalized(),-pose.basis.x.normalized()]:
				var center:=floor.to_global(pose.origin+Vector3.UP*.98)
				var start:=center+floor.global_basis*direction*1.05
				query.transform=Transform3D(Basis.IDENTITY,start)
				if not space.intersect_shape(query,1).is_empty():
					continue
				var collision:=KinematicCollision3D.new()
				if not actor.test_move(query.transform,center-start,collision):
					_fail("Clear approach allows capsule through chair")
					return
				if collision.get_collider()==body:
					sweep_count+=1
					break
	if total<120 or sweep_count<6:
		_fail("Insufficient actual chair coverage "+str([total,sweep_count]))
		return
	# Floor activation must not make furniture pass-through.
	office.call("_select_floor",1)
	await physics_frame
	for floor:Node3D in floors:
		var body:=floor.get_node("TaskChairCollision") as StaticBody3D
		if body.collision_layer!=1:
			_fail("Floor activation changed collision ownership")
			return
	actor.free()
	office.finish_prologue()
	office.queue_free()
	await process_frame
	print("SYNAXIS_CHAIR_COLLISION PASS: ",total," authored task chairs; ",sweep_count," clear-approach capsule sweeps; six floors")
	quit(0)
