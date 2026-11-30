extends SceneTree
## Experimental actual streamed HQ only. No native bake or production approval.
const Site=preload("res://scripts/synaxis_staff_core_site.gd")
const Stair=preload("res://scripts/synaxis_staff_stair.gd")
const ReceiverSurvey=preload("res://tools/lighting/survey_synaxis_staff_preview_receivers.gd")
const Candidate=preload("res://tools/lighting/export_synaxis_staff_core_candidate.gd")
func _initialize() -> void:
	call_deferred("_run")
func _fail(reason:String) -> void:
	push_error("STAFF_CORE_LIVE FAIL: "+reason)
	quit(1)
func _run() -> void:
	var session:=root.get_node("GameSession")
	session.set("boot_menu_shown",true)
	session.call("start_new_game")
	var world:Node3D=(load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(world)
	var office:Node3D=world.get("_opening_office")
	var player:CharacterBody3D=world.get("player")
	if office==null or not office.has_meta("staff_core_preview") or not office.has_node("RetainedCampusReview") or world.call("save_availability")["allowed"]:
		_fail("Missing save-isolated actual campus core")
		return
	world.set_process(false)
	world.set_physics_process(false)
	player.set_physics_process(false)
	office.call("finish_arrival",player,world.get("camera"))
	office.call("_select_floor",1)
	var core:=office.get_node("EastStaffCore") as Node3D
	await physics_frame
	await physics_frame
	# Check foreign scene collision across the full added upper envelope.
	var envelope:=BoxShape3D.new()
	envelope.size=Vector3(8.10,14.8,4.90)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=envelope
	query.transform=Transform3D(office.global_basis,office.to_global(Vector3(12.30,10.8,-2.65)))
	var excluded:Array[RID]=[]
	for body in office.find_children("*","CollisionObject3D",true,false):
		excluded.append((body as CollisionObject3D).get_rid())
	excluded.append(player.get_rid())
	query.exclude=excluded
	var hits:=office.get_world_3d().direct_space_state.intersect_shape(query,32)
	if not hits.is_empty():
		_fail("Foreign collision overlaps upper annex: "+str(hits))
		return
	var actor:=CharacterBody3D.new()
	actor.floor_snap_length=.35
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.45
	capsule.height=1.9
	var shape:=CollisionShape3D.new()
	shape.shape=capsule
	actor.add_child(shape)
	root.add_child(actor)
	actor.global_position=office.to_global(Vector3(7.6,Site.PITCH+.98,-2.65))
	await physics_frame
	var path:Array[Vector3]=[]
	path.append(office.to_global(Vector3(9.4,Site.PITCH,-2.65)))
	for level in range(Site.LAST-Site.FIRST):
		var y:=level*Site.PITCH
		path.append(core.to_global(Vector3(Stair.LOW_X,y,.70)))
		path.append(core.to_global(Vector3(Stair.LOW_X,y+Site.PITCH*.5,5.05)))
		path.append(core.to_global(Vector3(Stair.HIGH_X,y+Site.PITCH*.5,5.05)))
		path.append(core.to_global(Vector3(Stair.HIGH_X,y+Site.PITCH,.70)))
		path.append(core.to_global(Vector3(1.95,y+Site.PITCH,.70)))
		path.append(office.to_global(Vector3(7.6,(level+2)*Site.PITCH,-2.65)))
		path.append(core.to_global(Vector3(1.95,y+Site.PITCH,.70)))
	for level in range(Site.LAST-Site.FIRST-1,-1,-1):
		var y:=level*Site.PITCH
		path.append(core.to_global(Vector3(Stair.HIGH_X,y+Site.PITCH,.70)))
		path.append(core.to_global(Vector3(Stair.HIGH_X,y+Site.PITCH*.5,5.05)))
		path.append(core.to_global(Vector3(Stair.LOW_X,y+Site.PITCH*.5,5.05)))
		path.append(core.to_global(Vector3(Stair.LOW_X,y,.70)))
		path.append(core.to_global(Vector3(1.95,y,.70)))
		path.append(office.to_global(Vector3(7.6,(level+1)*Site.PITCH,-2.65)))
		path.append(core.to_global(Vector3(1.95,y,.70)))
	for destination in path:
		var reached:=false
		for tick in 360:
			await physics_frame
			var offset:=destination-actor.global_position
			offset.y=0
			var delta:=actor.get_physics_process_delta_time()
			if offset.length()<.035:
				reached=true
				break
			var motion:=offset.limit_length(2.5*delta)/delta
			actor.velocity=Vector3(motion.x,0 if actor.is_on_floor() else actor.velocity.y-24.0*delta,motion.z)
			actor.move_and_slide()
			office.call("tick_staff_core",actor.global_position)
			if office.call("needs_recovery",actor.global_position):
				_fail("Valid route triggers recovery at "+str(office.to_local(actor.global_position)))
				return
		if not reached or absf(actor.global_position.y-destination.y-.95)>.09:
			_fail("Actual capsule route obstructed: "+str(office.to_local(destination))+" actual "+str(office.to_local(actor.global_position)))
			return
		if office.to_local(destination).x<8.3:
			var expected:=roundi(office.to_local(destination).y/Site.PITCH)
			if int(office.get("_active_floor"))!=expected:
				_fail("Wrong department ownership")
				return
			var lit:=0
			for lamp in core.find_children("*","OmniLight3D",false,false):
				if lamp.visible:
					lit+=1
			if lit!=1:
				_fail("Landing direct-light budget")
				return
	if not office.call("needs_recovery",office.to_global(Vector3(19,Site.PITCH+1,0))):
		_fail("Escape permitted")
		return
	var survey_out:=OS.get_environment("NIGHTGRID_STAFF_RECEIVER_OUT")
	if survey_out.is_empty() or not ReceiverSurvey.write(office,survey_out):
		_fail("Missing updated staff-core receiver source survey")
		return
	var candidate_out:=OS.get_environment("NIGHTGRID_STAFF_CANDIDATE_OUT")
	if candidate_out.is_empty() or not Candidate.write(office,candidate_out,survey_out):
		_fail("Cannot stage actual fixed staircase candidate")
		return
	actor.free()
	print("STAFF_CORE_LIVE PASS: actual upper envelope, bidirectional four-floor capsule, activation, recovery and bounded landing lighting")
	quit(0)
