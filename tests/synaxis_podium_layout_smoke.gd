extends SceneTree
const Scene = preload("res://qa-candidates/synaxis-podium/ground_blockout.tscn")

func _initialize() -> void:
	call_deferred("_verify")

func _fail(message: String) -> void:
	push_error("PODIUM_LAYOUT FAIL: "+message)
	quit(1)

func _rect(a: Array) -> Rect2:
	return Rect2(float(a[0]),float(a[1]),float(a[2])-float(a[0]),float(a[3])-float(a[1]))

func _blocked(stage: Node3D,a: Vector3,b: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a,b)
	return not stage.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _verify() -> void:
	var stage := Scene.instantiate() as Node3D
	root.add_child(stage)
	await physics_frame
	await physics_frame
	var plan: Dictionary = stage.get("plan")
	var rooms: Dictionary = plan["rooms"]
	var area := 0.0
	for name in rooms:
		var rect := _rect(rooms[name])
		if not Rect2(0,0,30,30).encloses(rect):
			_fail("Room outside podium "+name)
			return
		area+=rect.get_area()
		for other in rooms:
			if name!=other and rect.intersects(_rect(rooms[other])):
				_fail("Overlapping rooms "+name+"/"+other)
				return
	if not is_equal_approx(area,900.0):
		_fail("Unallocated gross area")
		return
	var graph: Dictionary = {}
	for name in rooms:
		graph[name]=[]
	for door in plan["doors"]:
		var a := _rect(rooms[door[0]])
		var d := _rect(rooms[door[1]])
		var x := float(door[2])
		var z := float(door[3])
		var width := float(door[4])
		var vertical := (x==a.position.x and x==d.end.x) or (x==a.end.x and x==d.position.x)
		var horizontal := (z==a.position.y and z==d.end.y) or (z==a.end.y and z==d.position.y)
		var valid := (vertical and z-width*.5>=maxf(a.position.y,d.position.y)+.2 and z+width*.5<=minf(a.end.y,d.end.y)-.2) or (horizontal and x-width*.5>=maxf(a.position.x,d.position.x)+.2 and x+width*.5<=minf(a.end.x,d.end.x)-.2)
		if not valid or width<1.2:
			_fail("Door not on shared boundary: "+str(door))
			return
		var p := Vector3(x,1.15,z)
		var normal := Vector3.RIGHT if vertical else Vector3.BACK
		var tangent := Vector3.BACK if vertical else Vector3.RIGHT
		var is_gate: bool = door[0]=="public_lobby" and door[1]=="secure_spine"
		for offset in [-width*.5+.16,0.0,width*.5-.16]:
			var point: Vector3 = p+tangent*float(offset)
			if _blocked(stage,point-normal*.25,point+normal*.25)!=is_gate:
				_fail("Physical aperture or badge gate blocked incorrectly: "+str(door))
				return
		if not _blocked(stage,p+Vector3.UP*1.7-normal*.25,p+Vector3.UP*1.7+normal*.25):
			_fail("Missing physical lintel "+str(door))
			return
		if not is_gate:
			graph[door[0]].append(door[1])
			graph[door[1]].append(door[0])
	var reached := _reachable(graph,"public_lobby")
	if reached.size()!=3 or not reached.has("visitor_reception") or not reached.has("security_office"):
		_fail("Public interior must be isolated from secured departments")
		return
	graph["public_lobby"].append("secure_spine")
	graph["secure_spine"].append("public_lobby")
	if _reachable(graph,"public_lobby").size()!=rooms.size():
		_fail("Authorized rooms are disconnected")
		return
	stage.call("authorize",true)
	await physics_frame
	await physics_frame
	if _blocked(stage,Vector3(8,1.15,5.7),Vector3(8,1.15,6.3)):
		_fail("Authorized checkpoint remains blocked")
		return
	for door in plan["exterior_doors"]:
		var p := Vector3(float(door[1]),1.15,float(door[2]))
		var normal := Vector3.RIGHT if p.x==0.0 or p.x==30.0 else Vector3.BACK
		if _blocked(stage,p-normal*.3,p+normal*.3):
			_fail("Exterior opening blocked: "+str(door))
			return
	if not _verify_stair(stage):
		return
	if not await _walk_stair(stage):
		return
	print("PODIUM_LAYOUT PASS: ",rooms.size()," rooms, ",area," m2, ",stage.get("_wall_count")," physical wall segments")
	quit()

func _reachable(graph: Dictionary,start: String) -> Dictionary:
	var seen := {}
	seen[start]=true
	var pending: Array = [start]
	while not pending.is_empty():
		var name: String = pending.pop_back()
		for neighbor in graph[name]:
			if not seen.has(neighbor):
				seen[neighbor]=true
				pending.append(neighbor)
	return seen

func _verify_stair(stage: Node3D) -> bool:
	var stair := stage.get_node_or_null("StaffStairCore") as Node3D
	var spec = preload("res://qa-candidates/synaxis-podium/stair_core.gd")
	if stair==null or stair.get_child_count()!=25 or spec.RISE>.18 or spec.GOING<.28:
		_fail("Staff stair dimensional contract")
		return false
	var guards := stair.get_node_or_null("StairGuards")
	if guards==null or guards.get_child_count()!=170:
		_fail("Stair guard and half landing assembly missing")
		return false
	for child in guards.get_children():
		if not child is StaticBody3D or not child.get_child(0) is CollisionShape3D or not child.get_child(1) is MeshInstance3D:
			_fail("Guard geometry must share collision")
			return false
	var previous := 0.0
	for flight in ["Lower","Upper"]:
		for i in range(10):
			var body := stair.get_node(flight+"%02d"%i) as StaticBody3D
			var shape := (body.get_child(0) as CollisionShape3D).shape as BoxShape3D
			var top := body.position.y+shape.size.y*.5
			if not is_equal_approx(top-previous,spec.RISE) or not is_equal_approx(shape.size.x,spec.CLEAR_WIDTH) or not is_equal_approx(shape.size.z,spec.GOING):
				_fail("Nonuniform stair riser or tread")
				return false
			var center := body.global_position
			if body.collision_layer!=0 or not _blocked(stage,center+Vector3.UP*.35,center+Vector3.DOWN*.35):
				_fail("Visible tread must defer to continuous flight collision")
				return false
			previous=top
		var landing_name := "HalfLanding" if flight=="Lower" else "UpperLanding"
		var landing := stair.get_node(landing_name) as StaticBody3D
		var landing_shape := (landing.get_child(0) as CollisionShape3D).shape as BoxShape3D
		var top := landing.position.y+landing_shape.size.y*.5
		if not is_equal_approx(top-previous,spec.RISE) or landing_shape.size.z<1.5:
			_fail("Landing depth or riser discontinuity")
			return false
		previous=top
	if not is_equal_approx(previous,spec.FLOOR_HEIGHT):
		_fail("Stair does not reach actual upper floor datum")
		return false
	return true

# Use the real world player's capsule dimensions and controller floor snap,
# not the earlier reduced radius architectural probe. This is a physics
# witness at a deliberate walking pace, not a visual gait acceptance test.
func _walk_stair(stage: Node3D) -> bool:
	var spec = preload("res://qa-candidates/synaxis-podium/stair_core.gd")
	var stair := stage.get_node("StaffStairCore") as Node3D
	var actor := CharacterBody3D.new()
	actor.floor_snap_length=.35
	var hit := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius=.45
	capsule.height=1.9
	hit.shape=capsule
	actor.add_child(hit)
	actor.position=stair.to_global(Vector3(spec.LOW_X,.98,.70))
	root.add_child(actor)
	await physics_frame
	var path := [
		Vector3(spec.LOW_X,spec.FLOOR_HEIGHT*.5,5.05),
		Vector3(spec.HIGH_X,spec.FLOOR_HEIGHT*.5,5.05),
		Vector3(spec.HIGH_X,spec.FLOOR_HEIGHT,.75),
		Vector3(spec.HIGH_X,spec.FLOOR_HEIGHT*.5,5.05),
		Vector3(spec.LOW_X,spec.FLOOR_HEIGHT*.5,5.05),
		Vector3(spec.LOW_X,0,.70)
	]
	for destination: Vector3 in path:
		var target := stair.to_global(destination)
		var reached := false
		for tick in range(360):
			await physics_frame
			var offset := target-actor.global_position
			offset.y=0
			var delta := actor.get_physics_process_delta_time()
			if offset.length()<.035:
				reached=true
				break
			var motion := offset.limit_length(2.5*delta)/delta
			actor.velocity=Vector3(motion.x,0 if actor.is_on_floor() else actor.velocity.y-24.0*delta,motion.z)
			actor.move_and_slide()
		if not reached or absf(actor.global_position.y-(target.y+.95))>.09:
			_fail("Full-size player capsule failed stair traversal at "+str(destination)+" actual "+str(stair.to_local(actor.global_position)))
			actor.free()
			return false
	actor.free()
	print("STAIR_WALK PASS: 0.45 m radius, 1.9 m capsule, ascent and descent without jumping")
	return true
