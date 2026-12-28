extends SceneTree
## Run in an isolated profile with --script "res://tests/service_lane_smoke.gd" -- --cascadia-assembly
const Street = preload("res://scripts/high_street.gd")
const Roads = preload("res://scripts/cascadia_roads.gd")
var failures := 0
var addresses := {}
var checked_shapes := {}

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failures += 1

func _front(space: PhysicsDirectSpaceState3D, nameplate: String, at: Vector3, f: Vector3) -> void:
	var sign: Label3D = addresses.get(nameplate)
	if sign == null or sign.global_position.distance_to(at-f*4.978+Vector3.UP*3.678)>.003:
		_check(false,"Moved or missing sign "+nameplate)
		return
	# Glazed inactive shop thresholds remain closed. The arcade clear width
	# must extend to the actual door, never stop at a bounding-box collider.
	var eye := at + sign.global_basis * Vector3(-1.7,1.4,5.62)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,eye+f*3.,1))
	_check(not hit.is_empty() and hit.collider is StaticBody3D and
		hit.collider.global_position.distance_to(at)<.003 and
		absf(eye.distance_to(hit.position)-2.36)<.18,
		"Missing threshold "+nameplate)

func _run() -> void:
	if "--cascadia-assembly" not in OS.get_cmdline_user_args():
		push_error("Pass -- --cascadia-assembly in a fresh QA profile")
		quit(1)
		return
	# Campaign assets should not admit a regional mesh into the shared cache.
	Street.mesh_for("Pendant",0)
	_check(not Street._sources.has("MachineHall"),"Regional kit resident for an indoor lamp")
	var world := preload("res://scenes/main.tscn").instantiate() as Node3D
	root.add_child(world)
	await physics_frame
	await physics_frame
	var network := world.get_node("MorrowBayPerimeter/Cascadia") as Roads
	var space := world.get_world_3d().direct_space_state
	var buildings := 0
	var rear_lots := 0
	for node in network.get_children():
		if node is Label3D:
			addresses[node.text] = node
		if not node is StaticBody3D or not node.has_node("Model"):
			continue
		var view := node.get_node("Model") as MeshInstance3D
		if view.visibility_range_end < 800.:
			continue
		buildings += 1
		var hit := node.get_child(1) as CollisionShape3D
		_check(hit != null and hit.shape is ConcavePolygonShape3D,"Missing shell "+str(node.name))
		var key := view.mesh
		if checked_shapes.has(key):
			_check(checked_shapes[key] == hit.shape,"Collision duplication "+str(node.name))
		checked_shapes[key] = hit.shape
		# Geometry determines land use. A missing or different fixture must
		# never turn a public threshold into a rear foundation probe.
		var rear := false
		for profile in ["Duplex","Residence","MachineHall","AirPlant"]:
			if hit!=null and Street._facades.get(profile)==hit.shape:
				rear=true
		var fixtures := node.find_children("*","Light3D",false,false)
		if rear:
			_check(fixtures.is_empty(),"Unexpected rear fixture")
			rear_lots += 1
			var base: Vector3 = node.global_position
			for dx in [-6.,6.]:
				for dz in [-3.9,3.9]:
					var ground := network.habitat.surface_y(node.to_global(Vector3(dx,0,dz)))
					_check(absf(base.y-ground)<.09,"Unsupported rear slab "+str(base))
		else:
			_check(fixtures.size()==1 and fixtures[0] is SpotLight3D,"Missing entry light")
			if fixtures.size()==1:
				var spot:Light3D=fixtures[0]
				_check(spot.position.distance_to(Vector3(-1.70,3.354,3.73))<.001 and
					spot.distance_fade_enabled and not spot.shadow_enabled,"Entry mount or budget")
	_check(buildings==52 and rear_lots==20, "32 public fronts and 20 rear lots required")
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height=1.8
	capsule.radius=.32
	query.shape=capsule
	query.collision_mask=1
	var probes := 0
	for id: String in network.promenades.routes:
		var p: Vector3=network.graph.sites[id]+Vector3.UP*.008
		for route: Array in network.promenades.routes[id]:
			for i in 33:
				var point: Vector3=route[0].lerp(route[1],float(i)/32)
				query.transform=Transform3D(Basis.IDENTITY,point+Vector3.UP*.95)
				_check(space.intersect_shape(query,1).is_empty(),id+" obstructed public strip")
				probes+=1
		if id=="ironhaven":
			_front(space,"SHIFT CANTEEN",p+Vector3(-17.21,.022,32.1),Vector3.BACK)
			_front(space,"PORT DISPATCH",p+Vector3(17.21,.022,32.1),Vector3.BACK)
			continue
		for row in Roads.FRONTS[id]:
			var f: Vector3=row.normal
			var s := f.cross(Vector3.UP)
			for i in 3:
				var at := p+f*(31.5 if i==1 else 31.2)+s*(i-1)*14.28+Vector3.UP*.021
				_front(space,row.shops[i][0],at,f)
			for i in range(-18,19):
				var point := p+f*39.1+s*i
				point.y=network.habitat.surface_y(point)+.95
				query.transform=Transform3D(Basis.IDENTITY,point)
				_check(space.intersect_shape(query,1).is_empty(),id+" obstructed service lane")
				probes+=1
	_check(probes==766,"Lost a public or service route")
	for key in ["Oak","Veneer","Plaster0","Kiln0","Gunmetal","Slate"]:
		var mat: StandardMaterial3D=Street._materials.get(key)
		_check(mat != null and mat.albedo_texture != null and mat.normal_enabled and
			mat.normal_texture != null and mat.ao_enabled and mat.ao_texture==mat.roughness_texture and
			mat.roughness_texture != null and not mat.uv1_triplanar,key+" missing mapped channels")
	var clock := world.get_node("DayNight")
	var lamp: StandardMaterial3D=Street._materials["Opal0"]
	_check(Street._windows.size()==3,"Expected three exterior light temperatures")
	for hour in [12.,0.,12.]:
		clock.call("set_hour",hour)
		for window in Street._windows:
			var power:float=window.get_shader_parameter("power")
			_check(power==0. if hour==12. else power>.5,
				"Exterior practical out of sync")
		_check(is_equal_approx(lamp.emission_energy_multiplier,1.32),"Interior pendant changed with exterior")
	print("SERVICE LANE buildings=",buildings," rear=",rear_lots," probes=",probes," failures=",failures)
	await preload("res://tests/retire_fixture.gd").finish(self, world, int(failures>0))
