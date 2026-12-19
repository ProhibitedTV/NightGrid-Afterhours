extends SceneTree
## Exercise both immediate restore and staged reentry, plus detached teardown.
const City = preload("res://scripts/city_details.gd")
const HQ = preload("res://scripts/synaxis_office.gd")
const AWAY = Vector3(0,1,203)

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error(message)
	quit(1)

func _run() -> void:
	var city := City.new()
	root.add_child(city)
	city.generate()
	city.set_process(false)
	var office := city.synaxis_headquarters()
	var doorway := office.get_node("SecurityGateCollision")
	var shapes := office.find_children("*","CollisionShape3D",true,false).size()
	var meshes := office.find_children("*","MeshInstance3D",true,false).size()
	var space := city.get_world_3d().direct_space_state
	var at := HQ.ORIGIN + Vector3(0,1.4,-7.65)
	var ray := PhysicsRayQueryParameters3D.create(at+Vector3.FORWARD,at+Vector3.BACK,1)
	for staged in [false,true]:
		city.set_focus(AWAY)
		await physics_frame
		await physics_frame
		if city.synaxis_headquarters() != null or not is_instance_valid(office) or office.is_inside_tree() or not space.intersect_ray(ray).is_empty():
			_fail("Evicted office is still resident in physics or lost its owner")
			return
		if staged:
			city.request_focus(HQ.ENTRY)
		else:
			city.set_focus(HQ.ENTRY)
		await physics_frame
		await physics_frame
		if city.synaxis_headquarters() != office or space.intersect_ray(ray).get("collider") != doorway:
			_fail("Reentry failed to restore the gate collider")
			return
		if shapes != office.find_children("*","CollisionShape3D",true,false).size() or meshes != office.find_children("*","MeshInstance3D",true,false).size():
			_fail("Reentry changed office geometry")
			return
	city.set_focus(AWAY)
	city.queue_free()
	await process_frame
	await process_frame
	if is_instance_valid(office):
		_fail("Detached office outlived its city")
		return
	print("OFFICE REUSE PASS shapes=",shapes," meshes=",meshes)
	quit()
