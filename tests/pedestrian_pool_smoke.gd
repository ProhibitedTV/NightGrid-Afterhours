extends SceneTree
const Pool = preload("res://scripts/pedestrian_pool.gd")
const Pop = preload("res://scripts/sidewalk_population.gd")
func _initialize() -> void:
	create_timer(20.0,true,false,true).timeout.connect(func() -> void: quit(1))
	call_deferred("_verify")
func _check(ok: bool, message: String) -> bool:
	if not ok:
		push_error("PEDESTRIAN_POOL: "+message)
		quit(1)
	return ok
func _verify() -> void:
	var pool := Pool.new()
	root.add_child(pool)
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(58,0.2,58)
	collision.shape = shape
	floor_body.add_child(collision)
	root.add_child(floor_body)
	floor_body.position = Vector3(29,-0.1,29)
	# Headless-only empty visual fixture; never a gameplay visual asset.
	var fixture := Node3D.new()
	var packed := PackedScene.new()
	packed.pack(fixture)
	fixture.free()
	if not _check(not pool.build(null) and pool.build(packed,1) and not pool.build(packed,1),"bounded one-time construction"):
		return
	var pop := Pop.new()
	pop.configure(123,Pop.block_candidates(0,0))
	var id: String = pop.ids()[0]
	var other: String = pop.ids()[1]
	# Start at the middle of the route, away from endpoint reversal.
	pop.restore({"phases":{id:0.25}})
	var allow := func(_entry: Dictionary) -> bool: return true
	var deny := func(_entry: Dictionary) -> bool: return false
	var hide := func(_at: Vector3) -> bool: return true
	var show := func(_at: Vector3) -> bool: return false
	await physics_frame
	if not _check(not pool.activate(pop,id,0.0,deny) and not pool.activate(pop,id,4.0,allow),"activation guards"):
		return
	if not _check(pool.activate(pop,id,0.0,allow) and not pool.activate(pop,id,0.0,allow) and not pool.activate(pop,other,0.0,allow),"unique lease and capacity"):
		return
	var route: Dictionary = pop.sample(id)
	if not _check(pool.get("_leases")[id]["axis"] == ((route["end"] as Vector3)-(route["start"] as Vector3)).normalized(),"cached certified route axis"):
		return
	var body := pool.get_child(0) as CharacterBody3D
	var instance := body.get_instance_id()
	var camera_rids := pool.live_body_rid_snapshot()
	var mutable_copy := pool.live_body_rids()
	mutable_copy.clear()
	if not _check(camera_rids.is_read_only() and camera_rids.size()==1 and camera_rids[0]==body.get_rid() and is_same(camera_rids,pool.live_body_rid_snapshot()),"stable read-only camera membership; mutable copy remains independent"):
		return
	var before: Vector3 = body.global_position
	for i in range(30):
		await physics_frame
		pool.step(1.0/60.0)
	if not _check(body.global_position.distance_to(before)>0.15 and body.is_on_floor(),"physics movement and ground contact"):
		return
	if not _check(is_same(camera_rids,pool.live_body_rid_snapshot()),"movement does not rebuild camera exclusion membership"):
		return
	var satire=preload("res://scripts/street_satire.gd")
	var seen:Dictionary={}
	for n in range(3):
		var remark:Dictionary=satire.line_for(id,n)
		if not _check(remark["character"]==satire.personality(id) and not seen.has(remark["id"]),"stable personality and three unique variants"):
			return
		seen[remark["id"]]=true
	var listener:=body.global_position+Vector3.UP*1.6+Vector3.RIGHT*3.0
	var bark:Dictionary=pool.street_bark(pool.get_world_3d().direct_space_state,listener,RID())
	if not _check(bark.get("lease_id")==id and bark.get("speaker")==body and str(bark.get("id")).begins_with("street."),"nearby live speaker has a canonical remark"):
		return
	if not _check(pool.street_bark(pool.get_world_3d().direct_space_state,listener,RID()).is_empty(),"individual speaker cooldown"):
		return
	# Local incident must be visible; a wall blocks the reaction ray.
	var eye := body.global_position + Vector3.UP*1.6
	var incident := eye + Vector3.RIGHT*4.0
	var wall := StaticBody3D.new()
	var wall_collision := CollisionShape3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size=Vector3(0.3,3.0,3.0)
	wall_collision.shape=wall_shape
	wall.add_child(wall_collision)
	root.add_child(wall)
	wall.global_position=eye+Vector3.RIGHT*2.0
	await physics_frame
	var ignored: Array[RID]=[]
	pool.react_to_incident(pool.get_world_3d().direct_space_state,incident,10.0,ignored,true)
	if not _check(float(pool.get("_leases")[id]["alert"])==0.0 and str(pool.get("_leases")[id]["context"]).is_empty(),"opaque wall blocks both reaction and remembered context"):
		return
	wall.queue_free()
	await process_frame
	await physics_frame
	pool.react_to_incident(pool.get_world_3d().direct_space_state,incident,10.0,ignored,true)
	pool.step(1.0/60.0)
	if not _check(pool.movement_states()[id]=="ALERT" and not pool.street_bark_valid(id),"visible urgent incident interrupts routine and cancels ambient speech"):
		return
	for i in range(46):
		await physics_frame
		pool.step(1.0/60.0)
	if not _check(pool.movement_states()[id]=="RETREAT","urgent incident leads to bounded same-link retreat"):
		return
	for i in range(200):
		await physics_frame
		pool.step(1.0/60.0)
	if not _check(float(pool.get("_leases")[id]["retreat"])<=0.0,"retreat expires without permanent panic"):
		return
	var after_listener:=body.global_position+Vector3.UP*1.6+Vector3.RIGHT*3.0
	var response:Dictionary=pool.street_bark(pool.get_world_3d().direct_space_state,after_listener,RID())
	if not _check(response.get("context")=="urgent" and response.get("character")==satire.personality(id),"recovered pedestrian remembers witnessed incident in its own voice"):
		return
	if not _check(pool.street_bark(pool.get_world_3d().direct_space_state,after_listener,RID()).is_empty(),"event remark consumed once despite generic cooldown bypass"):
		return
	# Reaching a certified endpoint during an urgent retreat must not
	# reverse heading toward the original incident. This uses the real
	# pooled body and step function; restore the fixture for later tests.
	var lease: Dictionary = pool.get("_leases")[id]
	var saved_position := body.global_position
	var saved_heading: Vector3 = lease["heading"]
	var end: Vector3 = lease["end"]
	var start: Vector3 = lease["start"]
	var axis := (end-start).normalized()
	body.global_position = Vector3(end.x, saved_position.y, end.z)-0.025*axis
	body.velocity = Vector3.ZERO
	lease["heading"] = axis
	lease["alert"] = 0.0
	lease["retreat"] = 0.8
	await physics_frame
	for tick in range(24):
		pool.step(1.0/60.0)
		await physics_frame
	if not _check((lease["heading"] as Vector3).dot(axis)>0.99 and float(lease["retreat"])>0.0 and Vector2(body.global_position.x,body.global_position.z).distance_to(Vector2(end.x,end.z))<0.15 and body.is_on_floor(),"retreat holds at safe endpoint instead of reversing"):
		return
	for tick in range(30):
		pool.step(1.0/60.0)
		await physics_frame
	if not _check(float(lease["retreat"])<=0.0 and (lease["heading"] as Vector3).dot(axis)<-0.99,"normal endpoint reversal resumes after retreat timeout"):
		return
	body.global_position = saved_position
	body.velocity = Vector3.ZERO
	lease["heading"] = saved_heading
	lease["hold"] = 0.0
	body.rotation.y = atan2(saved_heading.x,saved_heading.z)
	# A temporary obstruction in front of a live actor triggers a bounded
	# yield followed by a reversal on the same certified line.
	var heading := Vector3(sin(body.rotation.y),0,cos(body.rotation.y))
	var blocker := StaticBody3D.new()
	var blocker_collision := CollisionShape3D.new()
	var blocker_shape := BoxShape3D.new()
	blocker_shape.size = Vector3(0.8,1.8,0.8)
	blocker_collision.shape = blocker_shape
	blocker.add_child(blocker_collision)
	root.add_child(blocker)
	blocker.global_position = body.global_position+heading*1.1+Vector3.UP*0.9
	var yielded := false
	var reversed := false
	for i in range(170):
		await physics_frame
		pool.step(1.0/60.0)
		yielded = yielded or pool.movement_states().get(id)=="YIELD"
		var direction := Vector3(sin(body.rotation.y),0,cos(body.rotation.y))
		if direction.dot(heading)<-0.9:
			reversed = true
			break
	if not _check(yielded and reversed,"sustained obstruction yields then reverses"):
		return
	blocker.queue_free()
	if not _check(not pool.recycle(pop,id,show),"visible actor cannot recycle"):
		return
	var last := body.global_position
	if not _check(pool.recycle(pop,id,hide) and pool.stats()["active"]==0 and body.collision_layer==0 and not body.visible,"inactive body has no collision or rendering"):
		return
	if not _check(pool.live_body_rid_snapshot().is_empty() and camera_rids.size()==1,"recycle replaces snapshot without mutating retained readers"):
		return
	if not _check((pop.sample(id)["position"] as Vector3).distance_to(last)<0.5,"live phase preserved"):
		return
	if not _check(pool.activate(pop,other,0.0,allow) and body.get_instance_id()==instance,"same physical body reused"):
		return
	var next_route: Dictionary = pop.sample(other)
	if not _check(pool.get("_leases")[other]["axis"] == ((next_route["end"] as Vector3)-(next_route["start"] as Vector3)).normalized(),"reused body receives new certified route axis"):
		return
	if not _check(pool.live_body_rid_snapshot().size()==1 and pool.live_body_rid_snapshot()[0]==body.get_rid(),"reacquisition restores exclusion membership"):
		return
	pool.disable_all()
	if not _check(pool.live_body_rid_snapshot().is_empty(),"shutdown clears exclusion membership"):
		return
	print("PEDESTRIAN_POOL_SMOKE PASS: guarded activation, bounded leases, grounded motion, hidden recycle and phase handoff")
	quit(0)
