extends SceneTree
## Survey the actual campaign's streamed lots without forcing a permanent
## full-city load. The same collision shapes must survive every art stage.
const Plan = preload("res://scripts/world_plan.gd")
const Lot = preload("res://scripts/walk_in_lot.gd")
const Row = preload("res://scripts/shop_row.gd")
var failures := 0
var by_area := {}
var shop_count := 0
var shared := {}
var profiles := {}
var structure_buffers := {}

func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)

func _check_lot(site: Vector3i, lot: Node3D, district: String, front: Vector3, profile: Dictionary) -> void:
	var desc := str(site)
	_expect(lot.global_position.is_equal_approx(front), desc+" street datum")
	_expect(lot.doorway_reachable(front + Vector3(0,1,-1.5)), desc+" approach")
	_expect(lot.contains(front + Vector3(0,1,1.5)), desc+" lobby")
	_expect(lot.has_node("EntryDoor/DoorLeaf"),desc+" hinged leaf")
	if not lot.has_node("Clerestory"):
		_expect(site in [Vector3i(-3,-3,0),Vector3i(-3,-3,1),Vector3i(-2,-3,0)],desc+" unconverted lot")
		return
	shop_count += 1
	by_area[district] = by_area.get(district,0)+1
	var displays := 0
	var levels := 0
	var roofs := 0
	var solid_front := 0
	var leaders := 0
	var partitions := 0
	var batches := 0
	var shaft: Array[Transform3D] = []
	var solids: Array[Transform3D] = []
	for child in lot.get_children():
		if child is CollisionShape3D and child.name in [&"UpperMainFloorCollision",&"UpperWestFrontCollision",
				&"UpperLandingCollision",&"AccessRampCollision",&"UpperGuardCollision",
				&"UpperGuardFrontCollision",&"RampRailCollision"]:
			solids.append(child.transform.scaled_local(child.shape.size))
		if child is CollisionShape3D and str(child.name).begins_with("FrontWall"):
			solid_front += 1
			var size: Vector3 = child.shape.size
			_expect(is_equal_approx(absf(child.position.x)-size.x*.5,Lot.DOOR_WIDTH*.5)
				and is_equal_approx(size.z,.26) and is_equal_approx(size.y,Lot.ROOM_HEIGHT),desc+" clear jamb")
		if child is MeshInstance3D:
			_expect(not str(child.name).begins_with("FrontWall") and child.name != &"UpperFrontWall",desc+" opaque blocker")
			if child.name in [&"Steel",&"Textile",&"Gallery",&"Clerestory"]:
				var model: Mesh = child.mesh
				var clear := false
				var mapped := false
				for i in model.get_surface_count():
					var mat := model.surface_get_material(i) as StandardMaterial3D
					if mat == null:
						continue
					if mat.resource_name == "Display":
						clear = mat.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and mat.albedo_color.a < .4
					if mat.resource_name == "Cast":
						mapped = mat.normal_enabled and mat.ao_enabled and mat.roughness_texture != null and mat.albedo_texture != null
				_expect(clear and mapped and model is ArrayMesh,desc+" imported glazing and PBR")
				_expect(is_equal_approx(child.position.y,Lot.ROOM_HEIGHT if child.name == &"Clerestory" else 0.),desc+" level")
				displays += 1
			if child.name in [&"Monitor",&"Plant",&"Stair"]:
				roofs += 1
				var bounds: AABB = child.transform*child.mesh.get_aabb()
				_expect(absf(bounds.position.y-profile.height)<.03 and absf(bounds.size.x-profile.width)<.35
					and absf(bounds.size.z-profile.depth)<.35,desc+" roof fit")
			if str(child.name).begins_with("Leader"):
				leaders += 1
				var pipe: AABB = child.transform*child.mesh.get_aabb()
				_expect(absf(pipe.position.y)<.01 and absf(pipe.end.y-profile.height)<.01
					and absf(pipe.get_center().x)>5.,desc+" drainage")
		if child is MultiMeshInstance3D and str(child.name).begins_with("PartitionBatch"):
			batches += 1
			partitions += child.multimesh.instance_count
			var material := child.material_override as StandardMaterial3D
			var key := [material,batches]
			_expect(structure_buffers.get(key,child.multimesh) == child.multimesh,desc+" duplicate partition buffer")
			structure_buffers[key] = child.multimesh
			if material.albedo_color in [Color("747b80"),Color("47555d")]:
				for i in child.multimesh.instance_count:
					shaft.append(child.multimesh.get_instance_transform(i))
			_expect(child.visibility_range_end == 0. and child.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
				desc+" opaque interior batch")
		elif child is MultiMeshInstance3D and not str(child.name).begins_with("InteriorBatch"):
			levels += 1
			var label := str(child.name)
			var batch: MultiMesh = child.multimesh
			var key := [label,profile.width,profile.height,profile.depth]
			_expect(batch.instance_count >= 1 and batch.mesh is ArrayMesh,desc+" upper floors")
			_expect(shared.get(key,batch) == batch,desc+" duplicate material/mesh stack")
			shared[key] = batch
			profiles[label] = true
	_expect(partitions == 21 and batches == 5,desc+" fourteen wall panels and seven shaft parts")
	_expect(shaft.size() == 7 and solids.size() == 7,desc+" complete ramp")
	# Dummy RenderingServer returns identity for every instance transform.
	if DisplayServer.get_name() != "headless":
		for pose in solids:
			_expect(shaft.any(func(t: Transform3D) -> bool: return t.is_equal_approx(pose)),desc+" visible shaft matches collision")
	_expect(solid_front == 2 and displays == 2 and roofs == 1 and levels == 1 and leaders == 2,
		desc+" jambs %d, displays %d, roofs %d, stacks %d, drains %d"%[solid_front,displays,roofs,levels,leaders])

func _run() -> void:
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	var city: Node3D = world.get_node("CityDetails")
	var signature := Plan.manifest_signature(city.world_manifest)
	var cells := 0
	var walked := 0
	for iz in range(-Plan.GRID_RADIUS,Plan.GRID_RADIUS):
		for ix in range(-Plan.GRID_RADIUS,Plan.GRID_RADIUS):
			var block := Vector2i(ix,iz)
			var center := Vector3(ix+.5,0.,iz+.5)*Plan.BLOCK_SIZE
			city.set_focus(center)
			var chunk: Node3D = city._loaded[block]
			cells += 1
			for which in 2:
				var lot := chunk.get_node_or_null("WalkInLot_%d"%which) as Node3D
				if lot == null:
					continue
				walked += 1
				var front := center+Vector3(-10.5 if which == 0 else 10.5,.15,-Plan.PUBLIC_FACADE_SETBACK)
				_check_lot(Vector3i(ix,iz,which),lot,Plan.district_at(center),front,Plan.lot_profile(ix,iz,which))
			await process_frame
	_expect(cells == 64 and walked == 101 and shop_count == 98,"campaign lot census")
	_expect(by_area.size() == 8 and profiles.size() == 8 and shared.size() <= 32,"all districts, shared models")
	_expect(signature == Plan.manifest_signature(city.world_manifest),"manifest drift")
	var row: RefCounted = city._row
	for light in [1.,0.]:
		city.set_night_factor(light)
		_expect(is_equal_approx(row._window.get_shader_parameter("night"),light)
			and is_equal_approx(row._lens.emission_energy_multiplier,light*1.85),"clock synchronisation")
	print("SHOP ROW cells=",cells," walk-ins=",walked," retrofits=",shop_count," stacks=",shared.size(),
		" areas=",by_area," failures=",failures)
	await preload("res://tests/retire_fixture.gd").finish(self, world, 1 if failures else 0)
