extends SceneTree
const Coach = preload("res://scripts/civilian_car_coachwork.gd")
func _initialize()->void:
	create_timer(40.0,true,false,true).timeout.connect(func()->void:quit(1))
	call_deferred("_verify")
func _check(ok:bool,msg:String)->bool:
	if not ok:
		push_error("CIVILIAN_CAR_COACHWORK: "+msg)
		quit(1)
	return ok
func _verify()->void:
	var packed:PackedScene=load("res://scenes/main.tscn")
	var world:Node3D=packed.instantiate()
	root.add_child(world)
	await process_frame
	var traffic:Node=world.get("traffic")
	var fleet:Array=traffic.get("fleet")
	var models := {}
	var cars := 0
	for car in fleet:
		if car.buses:
			continue
		cars += 1
		var id: String = car.traffic_model
		if not _check(Coach.Cars.POOL.has(id) and Coach.model_for(car.vehicle_id) == id, "stable motor pool identity"):
			return
		var data: Dictionary = Coach.Bank.get_meta(id)
		var body := car.get_node("CivilianCarCoachwork") as MeshInstance3D
		var mesh := body.mesh as ArrayMesh
		if not _check(mesh == data.body and mesh.get_surface_count() == 4, "shared baked fleet body"):
			return
		for slot in ["paint","glass","trim","plate"]:
			if not _check(mesh.surface_find_by_name(slot) >= 0, slot + " missing on " + id):
				return
		var paint := body.get_active_material(mesh.surface_find_by_name("paint")) as ShaderMaterial
		if not _check(paint.get_shader_parameter("enamel") == car.paint, "seeded livery"):
			return
		var bounds := mesh.get_aabb()
		var extent := bounds.position.abs().max(bounds.end.abs())
		if not _check(extent.x < 1.125 and extent.z < 2.275 and bounds.position.y >= -.992, "road footprint and clearance"):
			return
		var colliders: Array = car.find_children("*","CollisionShape3D",false,false)
		if not _check(colliders.size()==1 and colliders[0].shape.size==Vector3(2.25,1.55,4.55) and not car.is_boardable(),"original car gameplay"):
			return
		var batch: MultiMesh = car.get_node("Tires").multimesh
		if not _check(batch.mesh == data.wheel and batch.instance_count == 4 and batch.mesh.get_surface_count()==2,"source alloy and tires"):
			return
		var axles: Vector2 = Coach.Cars.DATA[id].axles
		for i in 4:
			var pose: Transform3D = car._rim_rest[i] if DisplayServer.get_name()=="headless" else batch.get_instance_transform(i)
			var at := pose.origin
			var ratio := pose.basis.y.length()
			var road_y := preload("res://scripts/photo_road_network.gd").Y
			if not _check(absf(car.position.y + at.y - data.radius - road_y)<.001 and absf(at.z - axles[int(at.z>0)] * ratio)<.001 and absf(at.x) + batch.mesh.get_aabb().size.x * ratio * .5 < 1.125, "wheel fit " + id):
				return
		models[id] = true
	if not _check(cars==25 and fleet.size()==29 and models.size()==Coach.Cars.POOL.size(),"all motor pool models in actual traffic: "+str(models)):
		return
	for label: Label3D in world.find_children("*","Label3D",true,false):
		if not _check(label.billboard == BaseMaterial3D.BILLBOARD_DISABLED, "floating text: "+str(label.get_path())):
			return
	print("CIVILIAN_CAR_COACHWORK_SMOKE PASS: 25 cars, seven authored models, shared bodies, rolling wheels, original collisions")
	await preload("res://tests/retire_fixture.gd").finish(self, world)
