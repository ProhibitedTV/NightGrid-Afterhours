extends SceneTree
const Hero = preload("res://scripts/kestrel_s6_visual.gd")
func _initialize()->void:
	call_deferred("_run")

# Compare triangle multiplicity and winding in each articulated local space.
func _faces(parent:Node,shadow:bool)->Dictionary:
	var result:={}
	for item in parent.get_children():
		if not item is MeshInstance3D or item.name==&"KestrelMonocoque": continue
		if shadow and item.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
		if not shadow and item.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var verts:PackedVector3Array=item.transform*item.mesh.get_faces()
		for i in range(0,verts.size(),3):
			var key:=[(verts[i]*10000.).round(),(verts[i+1]*10000.).round(),(verts[i+2]*10000.).round()]
			result[key]=int(result.get(key,0))+1
	return result

func _run()->void:
	for police:bool in [false,true]:
		var cars:=[]
		for optimize:bool in [false,true]:
			var car:=Hero.new()
			car.configure(Color("51728b"),police)
			car.batch_trim=optimize
			root.add_child(car)
			cars.append(car)
		for path in [".","SteeringLeft/WheelSpin","SteeringRight/WheelSpin","RearLeft/WheelSpin","RearRight/WheelSpin"]:
			var original:Node=cars[0].get_node(path)
			var merged:Node=cars[1].get_node(path)
			for shadow:bool in [true,false]:
				if _faces(original,shadow)!=_faces(merged,shadow):
					push_error("Rigid triangles changed at %s shadow=%s"%[path,shadow])
					quit(1)
					return
			var batch:=merged.get_node("RigidTrim") as MeshInstance3D
			for i in batch.mesh.get_surface_count():
				if batch.get_active_material(i)==null:
					push_error("Missing material")
					quit(1)
					return
		for car in cars:
			car.apply_damage(Vector4(.97,.88,.83,.45))
			car.update_motion(13.,.43,true,true,police,.05)
		for path in ["FrontSplitter","SteeringLeft/WheelSpin","RearRight/WheelSpin","RearAssembly/BrakeLensL"]:
			var a:Node3D=cars[0].get_node(path)
			var b:Node3D=cars[1].get_node(path)
			if a.global_transform!=b.global_transform or a.visible!=b.visible:
				push_error("Motion changed "+path)
				quit(1)
				return
		for car in cars: car.free()
	print("EXCHANGE TRIM PASS rigid geometry, shadows, material slots, damage and wheels")
	quit()
