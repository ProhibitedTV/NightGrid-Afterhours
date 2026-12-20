extends SceneTree
const Hero = preload("res://scripts/kestrel_s6_visual.gd")
func _initialize()->void:
	call_deferred("_run")

func _run()->void:
	for reason in ["motion","damage","occupy","steering","detach"]:
		var parked:=Hero.new()
		parked.start_parked=true
		root.add_child(parked)
		parked.update_motion(0.,0.,false,false,false,.05)
		var caster:=parked.get_node("DisplayDepth") as MeshInstance3D
		var saved:=parked._rest_parts.duplicate()
		assert(caster.visible and saved.size()>1)
		match reason:
			"damage": parked.apply_damage(Vector4(.1,0,0,0))
			"motion": parked.update_motion(-3.,0.,false,false,false,.05)
			"occupy": parked.update_motion(0.,0.,false,true,false,.05)
			"steering": parked.update_motion(0.,.5,false,false,false,.05)
			"detach": parked.detaching_parts(Vector4.ZERO,Vector4.ONE)
		assert(not caster.visible and parked._rest_parts.is_empty())
		for part in saved:
			assert(part[0].visible and part[0].cast_shadow==part[1])
		parked.free()
	for police:bool in [false,true]:
		var car := Hero.new()
		car.configure(Color("51728b"),police)
		root.add_child(car)
		var stock: Dictionary = Hero.Stock.get_meta(Hero.Cars.S6)
		assert(car.get_node("KestrelMonocoque").mesh == stock.body)
		assert(car.has_node("PursuitRoofBase") == police)
		for part: MeshInstance3D in car.find_children("*","MeshInstance3D",true,false):
			for i in part.mesh.get_surface_count():
				assert(part.get_active_material(i) != null)
		car.apply_damage(Vector4(.97,.88,.83,.45))
		car.update_motion(13.,.43,true,true,police,.05)
		assert(not car.get_node("FrontSplitter").visible)
		assert(car.get_node("KestrelMonocoque").mesh != stock.body)
		for pivot in ["SteeringLeft","SteeringRight","RearLeft","RearRight"]:
			var rotor := car.get_node(pivot + "/WheelSpin") as Node3D
			assert(rotor.get_node("Wheel").mesh == stock.wheel and not is_zero_approx(rotor.rotation.x))
		car.apply_damage(Vector4.ZERO)
		assert(car.get_node("KestrelMonocoque").mesh == stock.body)
		car.free()
	print("EXCHANGE TRIM PASS rigid geometry, shadows, material slots, damage and wheels")
	quit()
