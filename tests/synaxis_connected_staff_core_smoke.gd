extends SceneTree
const Core=preload("res://scripts/synaxis_connected_staff_core.gd")
const Stair=preload("res://scripts/synaxis_staff_stair.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason:String) -> void:
	push_error("CONNECTED_STAIR FAIL: "+reason)
	quit(1)

func _run() -> void:
	var pieces:=Core.slab_pieces(Core.FOOTPRINT,Core.APERTURE)
	var area:=0.0
	for i in pieces.size():
		area+=pieces[i].get_area()
		if pieces[i].intersects(Core.APERTURE):
			_fail("Slab overlaps aperture")
			return
		for j in range(i+1,pieces.size()):
			if pieces[i].intersects(pieces[j]):
				_fail("Slab pieces overlap")
				return
	if pieces.size()!=4 or not is_equal_approx(area,Core.FOOTPRINT.get_area()-Core.APERTURE.get_area()):
		_fail("Slab aperture partition")
		return
	var core:=Core.new()
	root.add_child(core)
	await physics_frame
	await physics_frame
	var actor:=CharacterBody3D.new()
	actor.floor_snap_length=.35
	var hit:=CollisionShape3D.new()
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.45
	capsule.height=1.9
	hit.shape=capsule
	actor.add_child(hit)
	actor.position=Vector3(Stair.LOW_X,.98,.70)
	root.add_child(actor)
	await physics_frame
	var path:Array[Vector3]=[]
	for level in range(Core.LEVELS):
		var y:=level*Stair.FLOOR_HEIGHT
		path.append(Vector3(Stair.LOW_X,y+Stair.FLOOR_HEIGHT*.5,5.05))
		path.append(Vector3(Stair.HIGH_X,y+Stair.FLOOR_HEIGHT*.5,5.05))
		path.append(Vector3(Stair.HIGH_X,y+Stair.FLOOR_HEIGHT,.70))
		if level<Core.LEVELS-1:
			path.append(Vector3(Stair.LOW_X,y+Stair.FLOOR_HEIGHT,.70))
	# Turn around and descend using the same verified cross-floor route.
	for level in range(Core.LEVELS-1,-1,-1):
		var y:=level*Stair.FLOOR_HEIGHT
		if level<Core.LEVELS-1:
			path.append(Vector3(Stair.HIGH_X,y+Stair.FLOOR_HEIGHT,.70))
		path.append(Vector3(Stair.HIGH_X,y+Stair.FLOOR_HEIGHT*.5,5.05))
		path.append(Vector3(Stair.LOW_X,y+Stair.FLOOR_HEIGHT*.5,5.05))
		path.append(Vector3(Stair.LOW_X,y,.70))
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
		if not reached or absf(actor.global_position.y-destination.y-.95)>.09:
			_fail("Connected capsule route failed at "+str(destination)+" actual "+str(actor.global_position))
			return
	print("CONNECTED_STAIR PASS: two connected levels, shared slab apertures, crossovers and bidirectional capsule traversal")
	actor.free()
	core.free()
	quit(0)
