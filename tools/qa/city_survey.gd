extends SceneTree
## Read the normal campaign, including stage-zero shells and completed frontages.
## Emit only to the ignored QA directory. Never write to the checked-in atlas.
const Plan = preload("res://scripts/world_plan.gd")
const Road = preload("res://scripts/morrow_street_graph.gd")
const Walk = preload("res://scripts/sidewalk_population.gd")
const Rail = preload("res://scripts/rail_system.gd")
const City = preload("res://scripts/city_details.gd")
const Shop = preload("res://scripts/walk_in_lot.gd")
const Office = preload("res://scripts/synaxis_office.gd")
const Garage = preload("res://scripts/starter_garage.gd")
const Home = preload("res://scripts/starter_home.gd")
const Repair = preload("res://scripts/brickwater_storefront.gd")
const Venues = preload("res://scripts/venue_system.gd")
const Civic = preload("res://scripts/civic_services.gd")
const OUTPUT_FILE = "city-survey.json"
var world
var failed := false
var _swept := {}

# Sweep a bus-sized lane across both directions of every live atlas edge.
# Only permanent road obstructions count, not occupants or moving traffic.
func _check_lane(edge: String) -> void:
	if _swept.has(edge):
		return
	_swept[edge] = true
	var street: Dictionary = Road.streets()[edge]
	var a: Vector2 = street.start
	var b: Vector2 = street.end
	var along := (b-a).normalized()
	var across := Vector2(-along.y,along.x)
	var width := 2.70
	var length := a.distance_to(b)
	var shape := BoxShape3D.new()
	shape.size = Vector3(length,2.85,width) if absf(along.x)>.5 else Vector3(width,2.85,length)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = 1
	for side in [-1.0,1.0]:
		var mid: Vector2 = (a+b)*.5 + across*side*3.25
		query.transform = Transform3D(Basis.IDENTITY,Vector3(mid.x,1.75,mid.y))
		var hits: Array = world.get_world_3d().direct_space_state.intersect_shape(query,64)
		_expect(hits.size()<64,"Lane query overflow "+edge)
		for hit in hits:
			if hit.collider is StaticBody3D:
				_expect(false,"Road obstruction "+edge+" "+str(side)+" "+str(hit.collider.get_path()))


func _initialize() -> void:
	call_deferred("_run")

func _expect(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func _xyz(p: Vector3) -> Array:
	return [snappedf(p.x,.001), snappedf(p.y,.001), snappedf(p.z,.001)]

func _footprints(root_node: Node, shell: bool) -> Array:
	# Record static architectural boxes, excluding furniture and the moving leaf.
	var result := []
	for shape in root_node.get_children():
		if not shape is CollisionShape3D or not shape.shape is BoxShape3D or shape.disabled:
			continue
		var label := str(shape.name)
		if shell and not (label.begins_with("SideMass") or label.begins_with("RearMass") or
			label.begins_with("UpperMass") or label.begins_with("FrontWall") or label.begins_with("UpperFrontWall")):
			continue
		var bounds: AABB = shape.global_transform * AABB(-shape.shape.size * .5,shape.shape.size)
		result.append([_xyz(bounds.get_center()),_xyz(bounds.size)])
	return result

func _services(key: Vector3i) -> Array:
	var result := []
	for site in Venues.VENUES:
		if Vector3i(site.ix,site.iz,site.side) == key:
			result.append([site.id,site.name,_xyz(world.venue_system.venue_position(site.id))])
	for site in Civic.SITES:
		if Vector3i(site.ix,site.iz,site.side) == key:
			result.append([site.id,site.name,_xyz(world.civic_services.position_for(site.id))])
	return result

func _parcel(chunk: Node3D, block: Vector2i, slot: int, center: Vector3, district: String) -> Dictionary:
	var profile := Plan.lot_profile(block.x,block.y,slot)
	var key := Vector3i(block.x,block.y,slot)
	var id := "%d,%d:%d" % [key.x,key.y,slot]
	var front := center + Vector3(-10.5 if slot == 0 else 10.5,.15,-Plan.PUBLIC_FACADE_SETBACK)
	var size := Vector3(profile.width,profile.height,profile.depth)
	var sites := _services(key)
	var row := {"id":id,"district":district,"front":_xyz(front),"size":_xyz(size),
		"rear":_xyz(front+Vector3.BACK*size.z),"finish":profile.material,"sites":sites,
		"owner":"", "boxes":[], "access":[], "family":"", "roof":"site-specific",
		"use":"frontage" if sites.is_empty() else sites[0][0], "levels":0, "priority":"context"}
	var node := chunk.get_node_or_null("WalkInLot_%d"%slot) as Shop
	if node:
		_expect(node.global_position.is_equal_approx(front) and node.door.is_inside_tree(), id+" doorway")
		row.owner = node.get_script().resource_path
		row.boxes = _footprints(node,true)
		row.access = ["walk-in",_xyz(node.global_position),Shop.DOOR_WIDTH,Shop.DOOR_HEIGHT]
		row.hinge = _xyz(node.door.global_position)
		row.levels = 2
		row.family = "legacy"
		for child in node.get_children():
			var label := str(child.name)
			if label in ["Stair","Monitor","Plant"]:
				row.roof = label
			if child is MultiMeshInstance3D and label in ["Loft","Curtain","Mercantile","Marine","Freight","Hotel","Garden","Civic"]:
				row.family = label
				row.courses = child.multimesh.instance_count
				row.model = "res://assets/models/nightgrid/shop_row/row.glb"
		if block == Home.BLOCK and slot == Home.LOT:
			row.use = Home.ID
			row.checkpoint = _xyz(Home.entry())
		elif not node.clothing_store_id.is_empty():
			row.use = node.clothing_store_id
		elif not node.arms_id.is_empty():
			row.use = node.arms_id
		elif sites.is_empty():
			row.use = "retail"
		_expect(row.boxes.size() >= 6,id+" shell")
	elif block == Garage.BLOCK and slot == Garage.LOT:
		var garage := chunk.get_node("StarterGarage") as Node3D
		row.owner = garage.get_script().resource_path
		row.family = "garage"
		row.boxes = _footprints(garage,false)
		row.access = ["driveway",_xyz(Garage.entry())]
		row.levels = 1
		row.use = Garage.NAME
	elif block == Office.BLOCK and slot == Office.LOT:
		var office := chunk.get_node("SynaxisHeadquarters") as Node3D
		_expect(office.global_position.is_equal_approx(Office.ORIGIN),id+" HQ")
		row.family = "office"
		row.owner = office.get_script().resource_path
		row.model = Office.GROUND_ENVELOPE.resource_path
		row.access = ["lobby",_xyz(Office.ENTRY)]
		row.use = Office.ID
		row.upper_workfloors = Office.Workfloor.FLOOR_COUNT
		row.checkpoint = _xyz(office.to_global(Office.LOBBY_CHECKPOINT))
		for body in office.find_children("*","StaticBody3D",true,false):
			row.boxes.append_array(_footprints(body,false))
	else:
		var origin := front + Vector3(0,size.y*.5,size.z*.5)
		for body in chunk.get_children():
			if body is StaticBody3D and body.global_position.is_equal_approx(origin):
				row.boxes = _footprints(body,false)
		var facade := chunk.get_node_or_null("BrickwaterEnvelope_%d"%slot)
		if facade:
			row.family = "brickwater"
			row.model = preload("res://scripts/brickwater_alley_architecture.gd").FACADE.resource_path
			if block == Vector2i(-2,1) and slot == 0:
				var room: Node3D = world.city_details.repair_storefront()
				row.access = ["alley",_xyz(room.global_position),1.10,2.29]
				row.use = Repair.SITE_ID
				row.levels = 1
				row.priority = "pilot"
				row.model = Repair.WORKSHOP.resource_path
				row.counter = _xyz(room.to_global(Repair.COUNTER))
				row.room_boxes = _footprints(room.get_node("WorkshopEnclosure"),false)
		else:
			facade = chunk.get_node_or_null("PhotorealFrontage_%d_%d_%d"%[key.x,key.y,slot])
			if facade:
				row.family = "photo"
				if block.y == 0:
					var kit := preload("res://scripts/central_exchange_shopfront.gd")
					row.model = (kit.BRICK_SHOP if district == "BRICKWATER" else kit.REPAIR_SHOP).resource_path
					row.access = ["exchange",_xyz(front),kit.PORTAL_WIDTH,kit.PORTAL_CLEAR_HEIGHT]
					row.levels = 1
			else:
				facade = chunk.get_node("OriginalCraneGearWarehouse" if block.y == -2 else "WestDocksServiceFrontage")
				row.family = "docks"
				row.model = (City.CraneGearWarehouse.CRANE_GEAR_SCENE if block.y == -2 else City.WestDocksService.SHUTTER_SCENE).resource_path
		row.owner = facade.get_script().resource_path
	if not sites.is_empty():
		_expect(sites.size() == 1 and str(world.city_details._public_signs[key]) == sites[0][0],id+" placard conflict")
	_expect(not row.boxes.is_empty(),id+" no static boxes")
	return row

func _run() -> void:
	var simulation := 128733 if OS.get_cmdline_user_args().has("--alternate") else 834726
	root.get_node("GameSession").set("simulation_seed",simulation)
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	_expect(world.rng.seed == simulation,"simulation seed did not reach traffic")
	var city: Node3D = world.city_details
	var doc := {"schema":1,"layout":Plan.LAYOUT_ID,"revision":Plan.WORLD_LAYOUT_VERSION,
		"sections":City.ShopRow.SECTIONS,
		"blocks":[],"parcels":[],"streets":[],"stations":[],"walk_candidates":[]}
	for street in Road.streets().values():
		doc.streets.append([street.id,[street.start.x,street.start.y],[street.end.x,street.end.y]])
	for i in Rail.STATIONS.size():
		doc.stations.append(["m-line:%d"%i,Rail.STATION_NAMES[i],
			[Rail.STATIONS[i],Rail.PLATFORM_FLOOR,Rail.TRACK_Z],_xyz(world.rail.station_entrance(i))])
	for z in range(-Plan.GRID_RADIUS,Plan.GRID_RADIUS):
		for x in range(-Plan.GRID_RADIUS,Plan.GRID_RADIUS):
			var block := Vector2i(x,z)
			var center := Vector3(x+.5,0,z+.5)*Plan.BLOCK_SIZE
			var name := Plan.landmark_for_block(x,z)
			var district := Plan.district_at(center)
			var links := []
			var corners := [block,block+Vector2i.RIGHT,block+Vector2i.ONE,block+Vector2i.DOWN]
			for i in 4:
				links.append(Road.legacy_edge_id(corners[i],corners[(i+1)%4]))
			doc.blocks.append({"id":"%d,%d"%[x,z],"center":_xyz(center),"district":district,"landmark":name,"edges":links})
			for candidate in Walk.block_candidates(x,z):
				doc.walk_candidates.append([candidate.id,_xyz(candidate.start),_xyz(candidate.end)])
			city.set_focus(center)
			var chunk: Node3D = city._loaded[block]
			for child in chunk.get_children():
				if child is Label3D:
					_expect(not child.double_sided and child.global_basis.z.dot(Vector3.FORWARD) > .999,
						"Mirrored street sign "+child.text)
					_expect(not child.text.begins_with("NIGHTGRID "), "Detached utility label "+child.text)
					if child.text == "HORIZON COMMONS":
						_expect(child.global_position.is_equal_approx(center + Vector3(0,5.4,6.744)), "Horizon canopy face")
			if block == Vector2i(-1,-4):
				var board := chunk.get_node("NorthQuayCanopySign") as MeshInstance3D
				var signs := board.find_children("*","Label3D",false,false)
				_expect(signs.size()==2,"Both North Quay approaches")
				for sign: Label3D in signs:
					var offset := absf(sign.position.z)-board.get_aabb().size.z*.5
					_expect(not sign.double_sided and sign.basis.z.z*sign.position.z > 0 and offset>0 and offset<.02,
						"North Quay text must face away from its own panel")

			_expect(Plan.block_signature(x,z,17) == Plan.block_signature(x,z,9385),"Seed-dependent block")
			if name.is_empty():
				for slot in 2:
					doc.parcels.append(_parcel(chunk,block,slot,center,district))
			await physics_frame
			for edge in links:
				_check_lane(edge)
			await process_frame
	_expect(_swept.size()==144,"Incomplete street clearance census")
	var folder := ProjectSettings.globalize_path("res://").path_join("qa-output")
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(folder.path_join(OUTPUT_FILE),FileAccess.WRITE)
	if file == null:
		_expect(false,"No survey output")
	else:
		file.store_string(JSON.stringify(doc))
		file.close()
	print("CITY SURVEY blocks=",doc.blocks.size()," parcels=",doc.parcels.size()," failed=",failed)
	await preload("res://tests/retire_fixture.gd").finish(self,world,1 if failed else 0)
