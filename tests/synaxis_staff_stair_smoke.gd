extends SceneTree
const Stair = preload("res://scripts/synaxis_staff_stair.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _fail(message: String) -> void:
	push_error("STAFF_STAIR FAIL: "+message)
	quit(1)

func _blocked(stage: Node3D,a: Vector3,b: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(a,b)
	return not stage.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

func _verify() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var floor := StaticBody3D.new()
	floor.position=Vector3(2,-.15,3)
	var shape := BoxShape3D.new()
	shape.size=Vector3(8,.30,9)
	var collider := CollisionShape3D.new()
	collider.shape=shape
	floor.add_child(collider)
	stage.add_child(floor)
	var stair := Stair.new()
	stair.name="StaffStairCore"
	stage.add_child(stair)
	await physics_frame
	await physics_frame
	if not _verify_stair(stage):
		return
	if not await _walk_stair(stage):
		return
	print("STAFF_STAIR PASS: reusable two-flight structural and physical traversal contract")
	quit(0)

func _verify_stair(stage: Node3D) -> bool:
	var stair := stage.get_node_or_null("StaffStairCore") as Node3D
	var spec = Stair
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
	var spec = Stair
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
