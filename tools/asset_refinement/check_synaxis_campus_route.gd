extends SceneTree
## Runs in a temporary Godot project against the freshly imported DCC shell.
## Mesh-derived collision is a review witness, not the production collider.
func _initialize() -> void:
	call_deferred("_verify")

func _fail(reason: String) -> void:
	push_error("CAMPUS_GLTF_ROUTE FAIL: "+reason)
	quit(1)

func _point(v: Array) -> Vector3:
	return Vector3(float(v[0]),.95,float(v[1]))

func _verify() -> void:
	var plan: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("campus_layout.json")))
	var packed := load("res://" + "ground_envelope_campus_candidate.glb") as PackedScene
	if packed==null:
		_fail("No imported campus mesh")
		return
	var shell := packed.instantiate() as Node3D
	root.add_child(shell)
	var meshes := shell.find_children("*","MeshInstance3D",true,false)
	var count := 0
	for child in meshes:
		var mesh := child as MeshInstance3D
		if mesh.mesh==null:
			continue
		mesh.create_trimesh_collision()
		count+=1
	if count<3:
		_fail("Missing imported architecture surfaces")
		return
	await physics_frame
	await physics_frame
	var space := shell.get_world_3d().direct_space_state
	var capsule := CapsuleShape3D.new()
	capsule.radius=.32
	capsule.height=1.8
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape=capsule
	for key in ["route","egress_route"]:
		var route: Array = plan[key]
		for i in range(route.size()-1):
			var a := _point(route[i])
			var b := _point(route[i+1])
			# Test overlaps at closely spaced positions plus swept motion.
			var steps := maxi(1,ceili(a.distance_to(b)/.15))
			for j in range(steps+1):
				probe.transform=Transform3D(Basis.IDENTITY,a.lerp(b,float(j)/float(steps)))
				probe.motion=Vector3.ZERO
				if not space.intersect_shape(probe,1).is_empty():
					_fail(key+" capsule intersects imported shell at "+str(probe.transform.origin))
					return
			probe.transform=Transform3D(Basis.IDENTITY,a)
			probe.motion=b-a
			var sweep := space.cast_motion(probe)
			if sweep.size()!=2 or sweep[0]<.999:
				_fail(key+" swept capsule blocked "+str(a)+" -> "+str(b))
				return
	# Positive witnesses prevent an empty/misoriented collider from passing.
	for pair in [[Vector3(7,1,-2),Vector3(10,1,-2)],[Vector3(27,1,10),Vector3(30,1,10)],[Vector3(23,1,22),Vector3(23,1,24)],[Vector3(20,1,10),Vector3(20,-1,10)]]:
		var ray := PhysicsRayQueryParameters3D.create(pair[0],pair[1])
		if space.intersect_ray(ray).is_empty():
			_fail("Missing wall or floor collision witness "+str(pair))
			return
	print("CAMPUS_GLTF_ROUTE PASS: ",count," imported mesh colliders, continuous capsule clearance and four positive witnesses")
	quit()
