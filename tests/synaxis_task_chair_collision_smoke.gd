extends SceneTree
const Office=preload("res://scripts/synaxis_office.gd")
const Chair=preload("res://scripts/synaxis_chair_asset.gd")
const Floor=preload("res://scripts/synaxis_workfloor.gd")
const Executive=preload("res://scripts/synaxis_executive_floor.gd")
const Finish=preload("res://scripts/synaxis_office_finish.gd")
const Basement=preload("res://scripts/synaxis_basement.gd")
const Annex=preload("res://scripts/synaxis_campus_furnishings.gd")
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
				if collision.get_collider()==body and collision.get_collider_shape_index()==i:
					sweep_count+=1
					break
	if total<120 or sweep_count<6:
		_fail("Insufficient actual chair coverage "+str([total,sweep_count]))
		return
	# Ground floor has three new fitted shapes and two original analyst bodies.
	var ground:=office.get_node_or_null("ArchitecturalFinish") as Node3D
	if not ground is Finish:
		_fail("Missing ground finish owner")
		return
	var ground_body:=ground.get_node("TaskChairCollision") as StaticBody3D
	var ground_survey:=Finish.new()
	ground_survey.survey_workplaces_only=true
	root.add_child(ground_survey)
	var ground_poses:Array=ground_survey.get("_chair_poses").duplicate()
	ground_survey.free()
	if ground_poses.size()!=5 or ground_body.get_child_count()!=3:
		_fail("Ground chair inventory or duplicate collider ownership")
		return
	var ground_query:=PhysicsShapeQueryParameters3D.new()
	ground_query.shape=capsule
	ground_query.collision_mask=1
	ground_query.exclude=[actor.get_rid()]
	var world:=ground.get_world_3d().direct_space_state
	for i in ground_poses.size():
		var pose:Transform3D=ground_poses[i]
		var owner:StaticBody3D=ground_body if i<3 else office.get_node("AnalystChair%dCollision"%(i-3))
		ground_query.transform=Transform3D(Basis.IDENTITY,ground.to_global(pose.origin+Vector3.UP*.98))
		var hit_owner:=false
		for hit in world.intersect_shape(ground_query,64):
			if hit["collider"]==owner and (i>=3 or hit["shape"]==i):
				hit_owner=true
		if not hit_owner:
			_fail("Ground player capsule misses chair "+str(i))
			return
	# Sweep representative central cross-aisles on the ordinary employee floors.
	for floor:Node3D in floors:
		if floor is Executive or floor is Basement:
			continue
		var start:=floor.to_global(Vector3(-3,.98,-1.5))
		var end:=floor.to_global(Vector3(3,.98,-1.5))
		ground_query.transform=Transform3D(Basis.IDENTITY,start)
		if not world.intersect_shape(ground_query,1).is_empty() or actor.test_move(ground_query.transform,end-start):
			_fail("Employee central cross-aisle blocked on floor "+str(floor.get("level")))
			return
	# An upper-back ray above the former 1 m sofa proxy must hit the actual
	# department floor owner, not the rear wall or a nearby task chair.
	var lounge_count:=0
	for floor:Node3D in floors:
		if floor is Executive or floor is Basement:
			continue
		for x in [-6.2,6.2]:
			if int(floor.get("level"))==1 and x>0:
				continue
			var ray:=PhysicsRayQueryParameters3D.create(
				floor.to_global(Vector3(x,1.16,9.70)),
				floor.to_global(Vector3(x,1.02,9.70)),1,[actor.get_rid()])
			var hit:=world.intersect_ray(ray)
			if hit.is_empty() or hit["collider"].get_parent()!=floor or not (hit["position"] as Vector3).is_equal_approx(floor.to_global(Vector3(x,1.10,9.70))):
				_fail("Lounge sofa upper back has no fitted collision on floor "+str(floor.get("level")))
				return
			lounge_count+=1
	if lounge_count!=7:
		_fail("Expected seven authored workfloor lounge sofas")
		return
	print("SYNAXIS_LOUNGE_COLLISION PASS: ",lounge_count," sofa upper backs")
	# Recheck real physics ownership through every occupied floor and return.
	for level:int in [0,1,2,3,4,Executive.FLOOR,Basement.FLOOR,0]:
		office.call("_select_floor",level)
		await physics_frame
		for floor:Node3D in floors:
			var body:=floor.get_node("TaskChairCollision") as StaticBody3D
			var first:=body.get_child(0) as CollisionShape3D
			if body.collision_layer!=1 or first.disabled:
				_fail("Floor activation changed collision ownership")
				return
			ground_query.transform=Transform3D(Basis.IDENTITY,Vector3(first.global_position.x,floor.global_position.y+.98,first.global_position.z))
			var found:=false
			for hit in world.intersect_shape(ground_query,64):
				if hit["collider"]==body:
					found=true
			if not found:
				_fail("Floor transition removed physical chair ownership")
				return
	print("SYNAXIS_CHAIR_TRANSITIONS PASS: five ground chairs, four central cross-aisles, eight floor selections")
	# Standalone real annex furnishings require no private scratch campus GLB.
	# Offset the fixture beyond the HQ so foreign collision cannot satisfy it.
	var annex:=Annex.new()
	annex.position=Vector3(1000,0,1000)
	root.add_child(annex)
	await physics_frame
	await physics_frame
	var annex_visual:=annex.get_node_or_null("AuthoredTaskChairs") as MultiMeshInstance3D
	if annex_visual==null or annex_visual.multimesh.mesh!=Chair.mesh_resource() or annex_visual.multimesh.instance_count!=12 or annex.has_node("TaskChairCollision"):
		_fail("Annex must retain twelve rendered chairs without a duplicate batch collider")
		return
	var owners:Array[StaticBody3D]=[]
	for child in annex.get_children():
		if child is StaticBody3D and str(child.name).begins_with("MeetingChairCollision"):
			owners.append(child)
	if owners.size()!=12:
		_fail("Expected twelve original annex physics owners")
		return
	var used:Dictionary={}
	var annex_space:=annex.get_world_3d().direct_space_state
	for at:Vector3 in Annex.TABLE_CENTERS:
		for x:float in [-1.10,0.0,1.10]:
			for side:float in [-1.0,1.0]:
				var pose:=Chair.pose(at+Vector3(x,0,side*1.16),-side,1.0)
				var expected:AABB=pose*bounds
				var owner:StaticBody3D
				for candidate in owners:
					if candidate.position.is_equal_approx(expected.get_center()):
						owner=candidate
						break
				if owner==null or used.has(owner) or owner.collision_layer!=1 or owner.get_child_count()!=1:
					_fail("Annex chair lacks a unique fitted physics owner")
					return
				var collider:=owner.get_child(0) as CollisionShape3D
				if collider==null or collider.disabled or not collider.shape is BoxShape3D or not (collider.shape as BoxShape3D).size.is_equal_approx(expected.size):
					_fail("Annex chair physical bounds differ from imported mesh")
					return
				used[owner]=true
				ground_query.transform=Transform3D(Basis.IDENTITY,annex.to_global(pose.origin+Vector3.UP*.98))
				var contacts:=0
				for hit in annex_space.intersect_shape(ground_query,64):
					if hit["collider"]==owner:
						contacts+=1
				if contacts!=1:
					_fail("Player capsule misses annex chair or detects duplicate shape")
					return
	print("ANNEX_CHAIR_OWNERSHIP PASS: twelve unique imported chair owners and capsule contacts")
	annex.free()
	actor.free()
	office.finish_prologue()
	if not await preload("res://tests/retire_fixture.gd").release(self,office):
		quit(1)
		return
	print("SYNAXIS_CHAIR_COLLISION PASS: ",total," authored task chairs; ",sweep_count," clear-approach capsule sweeps; six floors")
	quit(0)
