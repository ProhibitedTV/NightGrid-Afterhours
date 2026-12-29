extends SceneTree
const Lot = preload("res://scripts/walk_in_lot.gd")
const Home = preload("res://scripts/starter_home.gd")
func _initialize() -> void:
	call_deferred("_verify")
func check(ok: bool, label: String) -> bool:
	if not ok:
		push_error("WALK_IN_LOT: "+label)
		quit(1)
	return ok
func _check_interior_upload() -> bool:
	var material := StandardMaterial3D.new()
	var baseline := Lot.new()
	var candidate := Lot.new()
	baseline.set("_bulk_interior_upload", false)
	candidate.set("_bulk_interior_upload", true)
	for fixture: Node3D in [baseline, candidate]:
		# Include nonuniform, rotated fixtures on each floor, in real lot-local coordinates.
		fixture.call("_visual", "Furnishing", Vector3(-3, 1, 2), Vector3(2, .4, .8), material, .35)
		fixture.call("_visual", "Worktop", Vector3(2, 2, 5), Vector3(.6, .2, 1.2), material)
		fixture.call("_visual", "UpperFixture", Vector3(1, 5, 3), Vector3(.8, .2, 2), material, -.2)
		fixture.call("_flush_interior_visuals")
	var valid: bool = baseline.call("get_interior_batch_stats") == candidate.call("get_interior_batch_stats") and baseline.get_child_count() == 2 and candidate.get_child_count() == 2
	if valid:
		for i in range(2):
			var a := baseline.get_child(i) as MultiMeshInstance3D
			var b := candidate.get_child(i) as MultiMeshInstance3D
			valid = valid and a.multimesh.instance_count == b.multimesh.instance_count and a.material_override == b.material_override and a.visibility_range_end == b.visibility_range_end and a.visibility_range_end_margin == b.visibility_range_end_margin and a.cast_shadow == b.cast_shadow
			if DisplayServer.get_name() != "headless":
				valid = valid and a.multimesh.buffer == b.multimesh.buffer and a.multimesh.get_aabb() == b.multimesh.get_aabb()
	baseline.free()
	candidate.free()
	return valid

func _check_occluder_pilot() -> bool:
	var opaque := Lot.new()
	var glass := Lot.new()
	var baseline := Lot.new()
	opaque.set("_quay_culling",false)
	baseline.set("_quay_culling",false)
	opaque.set("_opaque_occlusion_pilot", true)
	glass.set("_opaque_occlusion_pilot", true)
	baseline.set("_opaque_occlusion_pilot", false)
	opaque.configure(16.0, 24.0, 23.0, Color("777777"), "CONCRETE")
	glass.configure(16.0, 24.0, 23.0, Color("777777"), "GLASS")
	baseline.configure(16.0, 24.0, 23.0, Color("777777"), "CONCRETE")
	var occluders := opaque.find_children("*", "OccluderInstance3D", false, false)
	var valid: bool = occluders.size() == 4 and glass.find_children("*", "OccluderInstance3D", false, false).is_empty() and baseline.find_children("*", "OccluderInstance3D", false, false).is_empty()
	var matched := {}
	for node in occluders:
		var instance := node as OccluderInstance3D
		var solid: MeshInstance3D
		for mesh: MeshInstance3D in opaque.find_children("*Mass*", "MeshInstance3D", false, false):
			if instance.position == mesh.position and not matched.has(mesh):
				solid = mesh
				matched[mesh] = true
				break
		if solid == null or not instance.occluder is BoxOccluder3D:
			valid = false
			break
		var box := instance.occluder as BoxOccluder3D
		valid = valid and box.size.is_equal_approx(solid.scale - Vector3.ONE * .20)
		var bounds := AABB(instance.position - box.size * .5, box.size)
		var room := Vector3(Lot.ROOM_WIDTH, Lot.UPPER_HEIGHT, Lot.ROOM_DEPTH)
		valid = valid and not bounds.intersects(AABB(Vector3(-room.x*.5,0,0),room))
	valid = valid and opaque.find_children("*", "CollisionShape3D", true, false).size() == baseline.find_children("*", "CollisionShape3D", true, false).size()
	# Test actual imported extents against the moving solid. The hinge
	# rotates both, so a local mismatch is also a mismatch when open.
	var leaf := baseline.get_node("EntryDoor/DoorLeaf") as MeshInstance3D
	var collider := baseline.door.get_child(0) as CollisionShape3D
	var bounds := leaf.transform * leaf.mesh.get_aabb()
	var size := (collider.shape as BoxShape3D).size
	valid = valid and absf(bounds.position.y)<.003 and absf(bounds.end.y-size.y)<.003
	valid = valid and absf(bounds.size.x-size.x)<.003 and absf(bounds.get_center().x-collider.position.x)<.003
	opaque.free()
	glass.free()
	baseline.free()
	return valid

func _check_quay_sides() -> bool:
	for kind in ["CONCRETE","GLASS"]:
		var lot := Lot.new()
		lot.set("_opaque_occlusion_pilot",false)
		lot.set("_quay_culling",true)
		lot.configure(16.0,24.0,23.0,Color("777777"),kind)
		var blockers := lot.find_children("*","OccluderInstance3D",false,false)
		var ok := blockers.size() == (4 if kind == "CONCRETE" else 0)
		for blocker: OccluderInstance3D in blockers:
			var contained := false
			for collision: CollisionShape3D in lot.find_children("*","CollisionShape3D",false,false):
				if not collision.shape is BoxShape3D or collision.position != blocker.position:
					continue
				var size := (blocker.occluder as BoxOccluder3D).size
				if (collision.shape.size-size).is_equal_approx(Vector3.ONE*.2):
					contained = true
			ok = ok and contained
		lot.free()
		if not ok:
			return false
	return true

func _verify() -> void:
	if not check(_check_quay_sides(),"Tideway blockers require fully opaque inset solids"):
		return
	if not check(_check_occluder_pilot(), "opaque parcel occluders stay inside solid geometry and exclude glass"):
		return
	if not check(_check_interior_upload(), "scalar and bulk interior submission parity"):
		return
	var expanded_catalog=preload("res://scripts/wardrobe_catalog.gd")
	var expanded_store=preload("res://scripts/clothing_store.gd")
	var sold:Dictionary={}
	var patch_count:=0
	if not check(expanded_catalog.IDS.size()>=35 and expanded_catalog.PIECE_IDS.size()>=37,"expanded catalog counts"):
		return
	for shop_id in expanded_store.IDS:
		var inventory:Array=expanded_store.STORES[shop_id]["stock"]
		var unique:Dictionary={}
		for item_id in inventory:
			if not check(not unique.has(item_id) and not expanded_catalog.listing(item_id).is_empty() and int(expanded_catalog.listing(item_id)["price"])>0,"unique priced shop stock"):
				return
			unique[item_id]=true
			sold[item_id]=true
		for day in range(3):
			for item_id in expanded_store.stock_for_day(shop_id,day):
				if not check(unique.has(item_id),"daily stock is sold by its shop"):
					return
	for item_id in expanded_catalog.IDS+expanded_catalog.PIECE_IDS:
		if expanded_catalog.piece_valid(item_id) and expanded_catalog.PIECES[item_id]["slot"]=="patch":
			patch_count+=1
			if not check(ResourceLoader.exists("res://assets/textures/fashion/"+item_id+".svg","Texture2D"),"patch texture available"):
				return
		if not check(sold.has(item_id),"every cosmetic is available at a physical retailer"):
			return
	if not check(patch_count==12,"twelve original patch designs"):
		return
	for item_id in expanded_store.EXCLUSIVE:
		var retailer_count:=0
		for shop_id in expanded_store.IDS:
			if expanded_store.carries(shop_id,item_id):
				retailer_count+=1
		if not check(retailer_count==1,"exclusive item has exactly one retailer"):
			return
	if not check("signal_overprint" in expanded_store.stock_for_day(expanded_store.THRIFT,0) and "signal_scrapyard" in expanded_store.stock_for_day(expanded_store.THRIFT,1) and "signal_deadstock" in expanded_store.stock_for_day(expanded_store.THRIFT,2),"expanded thrift drop cadence"):
		return
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(world)
	await process_frame
	world.set_process(false)
	var city := world.get_node("CityDetails")
	var player: CharacterBody3D = world.get("player")
	player.set_physics_process(false)
	var block := Vector2i(3,1)
	city.call("_run_build_stage",block)
	var chunk: Node3D = city.get("_staging")[block]["node"]
	var lot := chunk.get_node("WalkInLot_0") as StaticBody3D
	var early_colliders := lot.find_children("*","CollisionShape3D",true,false).size()
	if not check(early_colliders>=20,"all interior furniture collision is prepared in stage zero"):
		return
	var entry := lot.to_global(Vector3(0,1.15,-1.5))
	player.global_position = entry
	player.velocity = Vector3.ZERO
	await physics_frame
	var door: AnimatableBody3D = lot.get("door")
	for i in 40:
		player.velocity = Vector3(0,0,5)
		player.move_and_slide()
		await physics_frame
	if not check(not lot.call("contains",player.global_position),"closed door physically blocks entry"):
		return
	player.global_position = entry
	player.velocity = Vector3.ZERO
	if not check(door.call("request_toggle"),"real door toggle"):
		return
	for i in 48:
		await physics_frame
	if not check(float(door.call("openness"))>.95,"door opens without teleport"):
		return
	for i in 90:
		player.velocity = Vector3(0,0,5)
		player.move_and_slide()
		await physics_frame
	if not check(lot.call("contains",player.global_position) and player.global_position.z>entry.z+4.0,"real player walks through stage-zero opening"):
		return
	# Walk the center corridor to a side room and return using the actual
	# doorway. The test never sets a new player position for this traversal.
	for i in 25:
		player.velocity = Vector3(0,0,5)
		player.move_and_slide()
		await physics_frame
	if not check(absf(lot.to_local(player.global_position).z-Lot.SIDE_PASSAGE_CENTER)<.55,"aligned with internal passage"):
		return
	for i in 40:
		player.velocity = Vector3(5,0,0)
		player.move_and_slide()
		await physics_frame
	if not check(lot.call("room_at",player.global_position)=="east_room","walked continuously into a second room"):
		return
	for i in 40:
		player.velocity = Vector3(-5,0,0)
		player.move_and_slide()
		await physics_frame
	if not check(lot.call("room_at",player.global_position)=="corridor","returned through internal passage"):
		return
	# At the west passage, cross to the physical ramp and climb it with
	# the same CharacterBody3D collision and floor snap as normal gameplay.
	for i in 39:
		player.velocity = Vector3(-5,0,0)
		player.move_and_slide()
		await physics_frame
	if not check(lot.call("room_at",player.global_position)=="west_room","west room connects to ramp"):
		return
	for i in 180:
		player.velocity = Vector3(0,-1,4)
		player.move_and_slide()
		await physics_frame
		if lot.to_local(player.global_position).z>Lot.RAMP_END+.65:
			break
	if not check(lot.to_local(player.global_position).y>Lot.ROOM_HEIGHT+.7 and lot.call("room_at",player.global_position)=="upper_floor","physical climb reaches upper landing"):
		return
	for i in 49:
		player.velocity = Vector3(4,-1,0)
		player.move_and_slide()
		await physics_frame
	if not check(lot.call("room_at",player.global_position)=="upper_floor" and absf(lot.to_local(player.global_position).x)<1.0,"upper landing opens onto second storey"):
		return
	var upper_at := player.global_position
	city.call("set_focus",upper_at)
	city.call("update_walk_in_light",upper_at)
	var light := lot.get_node("NearInteriorLight") as OmniLight3D
	if not check(light.position.y>Lot.ROOM_HEIGHT,"same light follows player to upper level"):
		return
	var upper_save: Dictionary = world.call("_capture_snapshot")
	world.call("_apply_snapshot",upper_save)
	if not check(player.global_position.distance_to(upper_at)<.1 and lot.call("room_at",player.global_position)=="upper_floor","upper level save restores exact physical elevation"):
		return
	for i in 49:
		player.velocity = Vector3(-4,-1,0)
		player.move_and_slide()
		await physics_frame
	for i in 180:
		player.velocity = Vector3(0,-2,-4)
		player.move_and_slide()
		await physics_frame
		if lot.to_local(player.global_position).z<Lot.SIDE_PASSAGE_CENTER+.12:
			break
	if not check(lot.to_local(player.global_position).y<1.5,"continuous descent returns to ground floor"):
		return
	city.call("update_walk_in_light",player.global_position)
	if not check(light.position.y<Lot.ROOM_HEIGHT,"light returns to ground level"):
		return
	for i in 39:
		player.velocity = Vector3(5,0,0)
		player.move_and_slide()
		await physics_frame
	if not check(lot.call("room_at",player.global_position)=="corridor","return through west passage"):
		return
	for i in 150:
		player.velocity = Vector3(0,0,5)
		player.move_and_slide()
		await physics_frame
	if not check(lot.to_local(player.global_position).z < Lot.ROOM_DEPTH,"rear mass blocks player"):
		return
	city.call("set_focus",entry)
	if not check(city.get("_loaded")[block] == chunk and lot.call("contains",player.global_position),"decorative completion preserves occupied shell"):
		return
	if not check(lot.find_children("*","CollisionShape3D",true,false).size()==early_colliders,"later stages cannot add occupied room obstacles"):
		return
	var batch_stats: Dictionary = lot.call("get_interior_batch_stats")
	if not check(int(batch_stats["instances"])>=16 and int(batch_stats["batches"])<int(batch_stats["instances"]),"furnishing and fixture batches reduce decorative draw instances"):
		return
	var observed := 0
	for child in lot.get_children():
		# The exterior floor courses remain visible beyond the room budget.
		if child is MultiMeshInstance3D and str(child.name).begins_with("InteriorBatch"):
			observed += child.multimesh.instance_count
			if not check(child.visibility_range_end == 45.0,"interior detail visibility budget"):
				return
	if not check(observed==int(batch_stats["instances"]),"real multimesh instance accounting"):
		return
	city.call("update_walk_in_light",player.global_position)
	if not check(lot.get_node_or_null("NearInteriorLight") != null and lot.get_node("NearInteriorLight").visible,"nearby room receives budgeted light"):
		return
	city.call("update_walk_in_light",Vector3.INF)
	if not check(not lot.get_node("NearInteriorLight").visible,"departed room light disabled"):
		return
	var record: Dictionary = world.call("_capture_snapshot")
	if not check(record.get("interior",{}).is_empty(),"physical room uses ordinary world save, not remote interior"):
		return
	var inside := player.global_position
	world.call("_apply_snapshot",record)
	if not check(player.global_position.distance_to(inside)<.1,"physical room save preserves world coordinates"):
		return
	lot = city.get("_loaded")[block].get_node("WalkInLot_0") as StaticBody3D
	door = lot.get("door")
	door.call("restore_open",true)
	for i in 245:
		player.velocity = Vector3(0,0,-5)
		player.move_and_slide()
		await physics_frame
	if not check(lot.to_local(player.global_position).z < -.4,"real player exits through the same physical opening"):
		return
	# Saved on the threshold with a closed transient door: restore the
	# exact position and ensure the regenerated leaf cannot trap the player.
	door.call("restore_open",false)
	player.global_position = lot.to_global(Vector3(0,1.15,.16))
	var threshold_save: Dictionary = world.call("_capture_snapshot")
	world.call("_apply_snapshot",threshold_save)
	if not check(float(door.call("openness"))>.95,"threshold restore leaves safe passage"):
		return
	var doors: Dictionary = world.call("_capture_snapshot")
	if not check(doors.get("open_doors",{}).get("3,1:0",false),"ordinary open door keyed by permanent address"):
		return
	city.call("restore_doors",{})
	if not check(not door.call("is_requested_open"),"fresh game forgets prior door state"):
		return
	city.call("restore_doors",doors)
	city.call("restore_doors",doors)
	if not check(door.call("is_requested_open") and lot.get_node_or_null("NearInteriorLight") != null,"repeat restore keeps the existing door and light"):
		return
	# A named café has been migrated into its real lot. Walk in and buy
	# from its existing service catalog without activating remote interiors.
	var venues: Node = world.get("venue_system")
	var cafe_street: Vector3 = venues.call("venue_position","helix_espresso")
	city.call("set_focus",cafe_street)
	var cafe: Node3D = city.get("_loaded")[Vector2i(0,-3)].get_node("WalkInLot_1")
	if not check(str(cafe.get("physical_venue_id"))=="helix_espresso","named café bound to physical lot"):
		return
	var cafe_props := cafe.get_node_or_null("AnubisHospitality")
	if not check(cafe_props != null and cafe_props.get_child_count()==14,"actual streamed cafe has fourteen furnished sites"):
		return
	var cafe_plate_fallbacks := 0
	for item in cafe_props.get_children():
		var view := item as MeshInstance3D
		if not check(view != null and view.mesh != null,"physical cafe uses real furnishings"):
			return
		if view.get_meta("anubis_authored_fallback","") == "plates" and not view.has_meta("anubis_dressing_asset"):
			cafe_plate_fallbacks += 1
		elif view.get_meta("anubis_authored_fallback","") == "grinder" and not view.has_meta("anubis_dressing_asset"):
			pass
		elif not check(str(view.get_meta("anubis_dressing_asset","")) in ["cup","espresso"],"physical cafe excludes rejected plate and grinder mesh"):
			return
		var bounds: AABB = view.transform * view.mesh.get_aabb()
		if not check(absf(bounds.position.y-1.12)<.002 or absf(bounds.position.y-2.09)<.002,"physical cafe props rest on authored worktops"):
			return
	if not check(cafe_plate_fallbacks==6,"six physical cafe plate fallbacks"):
		return
	player.global_position = cafe.to_global(Vector3(0,1.15,-1.5))
	player.velocity = Vector3.ZERO
	world.call("_toggle_interaction")
	if not check(not world.get("venue_panel").visible,"no sidewalk purchase"):
		return
	world.get_node("GameMenus").call("hide_for_game")
	var use_door := InputEventJoypadButton.new()
	use_door.button_index = JOY_BUTTON_Y
	use_door.pressed = true
	world.call("_unhandled_input",use_door)
	var cafe_door: AnimatableBody3D = cafe.get("door")
	for i in 48:
		await physics_frame
	if not check(float(cafe_door.call("openness"))>.95 and not world.get("interiors").call("is_inside"),"Y opens actual named entrance, not remote room"):
		return
	# Start grounded on the lower street plane. A high-speed scripted
	# move can clear a lip that blocks normal analog walking input.
	player.set("camera_yaw",PI)
	player.set_physics_process(true)
	Input.action_press("move_forward",.37)
	for i in 180:
		await physics_frame
		if cafe.to_local(player.global_position).z>=2.75:
			break
	Input.action_release("move_forward")
	player.set_physics_process(false)
	if not check(cafe.to_local(player.global_position).z>=2.75 and player.is_on_floor(),"normal walking input crosses the open café threshold"):
		return
	for i in 25:
		player.velocity = Vector3(-5,0,0)
		player.move_and_slide()
		await physics_frame
	if not check(cafe.call("service_reachable",player.global_position),"walked from street to actual counter"):
		return
	world.set("cash",100)
	world.set("health",50.0)
	venues.call("set_hour",12.0)
	world.call("_toggle_interaction")
	if not check(str(world.get("venue_selected_id"))=="helix_espresso" and world.get("venue_panel").visible,"physical counter opens existing service UI"):
		return
	world.call("_venue_action",1)
	if not check(int(world.get("cash"))==80 and is_equal_approx(float(world.get("health")),70.0),"existing purchase economics preserved"):
		return
	world.call("_close_venue")
	# Real gameplay entry point must refuse a street/shop save without touching the slot.
	var session_for_save := root.get_node("GameSession")
	var original_slot: Dictionary = session_for_save.call("read_snapshot")
	if not check(not bool(world.call("save_availability")["allowed"]) and not bool(world.call("_save_game")) and session_for_save.call("read_snapshot") == original_slot,"non-property save rejected without replacing slot"):
		return
	var home_entry := Home.entry()
	var save_menu := world.get_node("GameMenus")
	save_menu.call("open_pause")
	var save_buttons: Dictionary = save_menu.call("get_buttons")
	if not check(save_buttons["save"].disabled and save_buttons.has("save_waypoint"),"pause exposes blocked save and hotel route"):
		return
	save_buttons["save_waypoint"].pressed.emit()
	if not check(not paused and world.get("navigation_waypoint") == Vector2(home_entry.x,home_entry.z) and str(world.call("navigation_text")).contains("FREE CHECK-IN"),"hotel route works before tenancy"):
		return
	world.call("clear_navigation_waypoint")
	city.call("set_focus",home_entry)
	var home: Node3D = city.get("_loaded")[Home.BLOCK].get_node("WalkInLot_0")
	player.global_position = home_entry
	world.call("_toggle_interior")
	var home_door: AnimatableBody3D = home.get("door")
	if not check(home.get("home_id") == Home.ID and not home_door.call("is_requested_open"),"locked home uses stable physical parcel"):
		return
	var ledger = world.get("progression")
	world.set("heat",0.0)
	if not check(not ledger.owns_home() and bool(world.call("save_availability")["allowed"]),"free entrance checkpoint before tenancy"):
		return
	world.set("heat",1.0)
	if not check(not bool(world.call("save_availability")["allowed"]) and not bool(world.call("_save_game")),"wanted checkpoint save blocked"):
		return
	world.set("heat",0.0)
	ledger.credit_once(Home.ACCESS_RECEIPT,100)
	world.get("story_mission").restore({"version":1,"id":Home.ACCESS_RECEIPT,"status":"complete","step":3})
	world.set("cash",Home.move_in_price()-1)
	world.call("_toggle_interior")
	world.call("_venue_action",3)
	if not check(not ledger.owns_home() and world.get("cash")==Home.move_in_price()-1,"unaffordable tenancy refused"):
		return
	world.set("cash",Home.move_in_price())
	world.call("_venue_action",3)
	if not check(ledger.owns_home() and world.get("cash")==0,"paid tenancy activated at door"):
		return
	if not check(not bool(world.call("save_availability")["allowed"]),"rented capsule requires inside save desk"):
		return
	world.call("_toggle_interior")
	for i in 48:
		await physics_frame
	if not check(float(home_door.call("openness"))>.95,"earned key opens physical home door"):
		return
	for i in 60:
		player.velocity = Vector3(0,0,5)
		player.move_and_slide()
		await physics_frame
	if not check(home.call("contains",player.global_position) and not world.get("interiors").call("is_inside"),"continuous entry without remote room"):
		return
	player.global_position = home.call("home_action_point","save")
	if not check(bool(world.call("save_availability")["allowed"]),"actual rented capsule save desk eligible"):
		return
	save_menu.call("open_pause")
	save_buttons = save_menu.call("get_buttons")
	if not check(not save_buttons["save"].disabled,"pause save enabled at desk"):
		return
	save_menu.call("hide_for_game")
	var checkpoint_path := "user://saves/property_checkpoint_regression.json"
	if not check(session_for_save.call("save_snapshot_to",world.call("_capture_snapshot"),checkpoint_path),"eligible checkpoint snapshot persists"):
		return
	var checkpoint: Dictionary = session_for_save.call("read_snapshot_from",checkpoint_path)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(checkpoint_path))
	if not check(not checkpoint.is_empty() and checkpoint["progression"]["home_tenancy_paid"],"checkpoint retains tenancy"):
		return
	player.global_position = home.call("home_action_point","rest")
	if not check(not bool(world.call("save_availability")["allowed"]),"bed does not bypass desk save rule"):
		return
	world.set("health",40.0)
	world.set("heat",0.0)
	player.call("restore_stamina",20.0)
	world.call("_toggle_interaction")
	if not check(world.get("health")==100.0 and float(player.get("stamina"))==100.0,"home bed restores player"):
		return
	player.global_position = home.call("home_action_point","storage")
	world.set("ration_packs",3)
	world.call("_toggle_interaction")
	world.call("_venue_action",1)
	world.call("_venue_action",2)
	world.call("_venue_action",1)
	world.call("_close_venue")
	if not check(world.get("ration_packs")==2 and ledger.home_supplies==1,"storage conserves carried and stored provisions"):
		return
	# Storage transfer boundaries and stale panel actions must conserve inventory.
	if not check(ledger.deposit_supply(100)==0 and ledger.deposit_supply(-1)==0 and ledger.withdraw_supply(-1)==0 and ledger.withdraw_supply(99)==0 and ledger.home_supplies==1,"invalid carried counts cannot transfer provisions"):
		return
	ledger.home_supplies=Home.MAX_STORAGE
	if not check(ledger.deposit_supply(2)==0 and ledger.home_supplies==Home.MAX_STORAGE,"full storage rejects deposit"):
		return
	ledger.home_supplies=1
	world.call("_toggle_interaction")
	world.set("current_car",(world.get("cars") as Array)[0])
	world.call("_venue_action",1)
	world.set("current_car",null)
	if not check(not world.get("venue_panel").visible and world.get("ration_packs")==2 and ledger.home_supplies==1,"stale storage panel in vehicle cannot transfer"):
		return
	world.set("cash",Home.STORAGE_UPGRADE_PRICE)
	world.call("_toggle_interaction")
	world.call("_venue_action",3)
	if not check(world.get("_storage_upgrade_quote") and world.get("cash")==Home.STORAGE_UPGRADE_PRICE,"upgrade review does not charge"):
		return
	world.call("_venue_action",1)
	if not check(not ledger.home_storage_expanded and world.get("cash")==Home.STORAGE_UPGRADE_PRICE,"cancel retains original storage and cash"):
		return
	world.call("_venue_action",3)
	world.set("cash",Home.STORAGE_UPGRADE_PRICE-1)
	world.call("_venue_action",3)
	if not check(not ledger.home_storage_expanded and world.get("cash")==Home.STORAGE_UPGRADE_PRICE-1,"recheck affordability at confirmation"):
		return
	world.set("cash",Home.STORAGE_UPGRADE_PRICE)
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	if not check(ledger.home_capacity()==Home.EXPANDED_STORAGE and world.get("cash")==0 and ledger.home_supplies==1,"capacity upgrade paid once without losing stored supplies"):
		return
	world.call("_close_venue")
	player.global_position = home.call("home_action_point","wardrobe")
	world.call("_toggle_interaction")
	world.call("_venue_action",2)
	world.call("_venue_action",3)
	if not check(ledger.outfit_id=="dispatch" and not ledger.owns_outfit("tideline") and world.get("cash")==0,"common clothing is not free"):
		return
	world.set("cash",47)
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	if not check(ledger.outfit_id=="tideline" and player.get_node("Visual").get("outfit_id")=="tideline" and world.get("cash")==0,"paid common colorway"):
		return
	world.set("cash",403)
	for i in range(3):
		world.call("_venue_action",2)
	world.call("_venue_action",3)
	if not check(world.get("_wardrobe_quote_id")=="vesper_tailored" and world.get("cash")==403,"rare wardrobe purchase review"):
		return
	world.call("_venue_action",1)
	if not check(not ledger.owns_outfit("vesper_tailored") and world.get("cash")==403,"cancel cosmetic purchase"):
		return
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	if not check(ledger.owns_outfit("vesper_tailored") and ledger.outfit_id=="vesper_tailored" and world.get("cash")==0,"rare item paid once and equipped"):
		return
	world.call("_close_venue")
	player.global_position = home.call("home_action_point","exchange")
	world.set("cash",100)
	world.call("_toggle_interaction")
	world.call("_venue_action",1)
	if not check(ledger.bitcoin_sats==39200 and world.get("cash")==0,"real exchange action charges fee"):
		return
	world.call("_close_venue")
	player.global_position = home.call("home_action_point","wardrobe")
	world.call("_toggle_interaction")
	world.call("_venue_action",1)
	world.call("_venue_action",1)
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	if not check(ledger.owns_outfit("rustline") and ledger.bitcoin_sats==15200 and world.get("cash")==0,"paid common clothing with BTC"):
		return
	world.call("_close_venue")
	player.global_position = home.call("home_action_point","storage")
	var home_save: Dictionary = world.call("_capture_snapshot")
	var session := root.get_node("GameSession")
	if not check(session.call("is_valid_snapshot",session.call("make_snapshot",home_save)),"home state valid on disk schema"):
		return
	ledger.home_supplies=0
	ledger.home_storage_expanded=false
	ledger.outfit_id="dispatch"
	player.get_node("Visual").call("set_outfit","dispatch")
	world.set("ration_packs",0)
	world.call("_apply_snapshot",home_save)
	if not check(ledger.home_supplies==1 and ledger.owns_home() and ledger.home_capacity()==Home.EXPANDED_STORAGE and ledger.outfit_id=="vesper_tailored" and ledger.owns_outfit("vesper_tailored") and ledger.owns_outfit("rustline") and ledger.bitcoin_sats==15200 and player.get_node("Visual").get("outfit_id")=="vesper_tailored" and world.get("ration_packs")==2 and player.global_position.distance_to(home.call("home_action_point","storage"))<.1,"home entitlement and stash round trip"):
		return
	# A new renter can shop before unlocking the pod. Existing save schema
	# must preserve the paid cosmetic without a home entitlement.
	var fresh=preload("res://scripts/progression_ledger.gd").new()
	ledger.restore(75,fresh.snapshot())
	player.get_node("Visual").call("set_outfit","dispatch")
	var Store=preload("res://scripts/clothing_store.gd")
	city.call("set_focus",Store.entry())
	var store:Node3D=city.call("nearby_walk_in",Store.entry())
	if not check(is_instance_valid(store) and store.get("clothing_store_id")==Store.ID,"fixed Threadline physical shop"):
		return
	player.global_position=store.call("clothing_counter")
	store.call("set_local_light",true,player.global_position)
	var clerk:Node3D=store.get_node("ThreadlineClerk")
	if not check(clerk.has_node("ResidentVisual") and clerk.get_node("ResidentVisual").is_pedestrian_visual_ready() and clerk.visible and clerk.process_mode!=Node.PROCESS_MODE_DISABLED and clerk.call("get_staff_state")["attention"],"clerk active at checkout"):
		return
	world.call("_toggle_interaction")
	if not check(world.get("_clothing_retail") and world.get("_wardrobe_panel") and not ledger.owns_home(),"retail available before pod"):
		return
	var before_filter_cash:int=world.get("cash")
	var before_filter_sats:int=ledger.bitcoin_sats
	world.set("_wardrobe_category","UNOWNED")
	var unowned:Array=world.call("_wardrobe_visible_ids")
	if not check("tideline" in unowned and not "dispatch" in unowned and not "reset_hat" in unowned,"unowned filter excludes owned and reset entries"):
		return
	ledger.bitcoin_sats=0
	world.set("cash",0)
	world.set("_wardrobe_category","AFFORDABLE")
	world.call("_update_venue_panel")
	if not check(world.call("_wardrobe_visible_ids").is_empty() and world.get("venue_talk_button").disabled,"empty affordable results safely disable checkout"):
		return
	world.call("_step_wardrobe",1)
	ledger.bitcoin_sats=40000
	world.call("_update_venue_panel")
	if not check("tideline" in world.call("_wardrobe_visible_ids") and not "dispatch" in world.call("_wardrobe_visible_ids"),"affordable filter supports BTC"):
		return
	ledger.bitcoin_sats=before_filter_sats
	world.set("cash",before_filter_cash)
	world.set("_wardrobe_category","ALL")
	world.set("_wardrobe_index",0)
	world.call("_update_venue_panel")
	world.call("_venue_action",2)
	world.call("_venue_action",3)
	if not check(world.get("_wardrobe_quote_id")=="tideline" and world.get("cash")==75,"retail quote is not debit"):
		return
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	if not check(ledger.owns_outfit("tideline") and ledger.outfit_id=="tideline" and world.get("cash")==28,"retail purchase and equip before tenancy"):
		return
	world.call("_close_venue")
	# Individual purchases preserve the original full outfit and other slots.
	world.set("cash",100)
	player.global_position=store.call("clothing_counter")
	world.call("_toggle_interaction")
	var catalog=preload("res://scripts/wardrobe_catalog.gd")
	world.set("_wardrobe_index",catalog.browse_ids().find("jacket_ash"))
	world.call("_update_venue_panel")
	if not check(ledger.clothing_slots.is_empty() and player.get_node("Visual").get("clothing_slots").get("jacket")=="jacket_ash","preview does not mutate saved look"):
		return
	world.call("_venue_action",3)
	world.call("_venue_action",1)
	if not check(world.get("cash")==100 and not ledger.owns_piece("jacket_ash"),"cancel piece quote without debit"):
		return
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	world.set("_wardrobe_index",catalog.browse_ids().find("pants_charcoal"))
	world.call("_update_venue_panel")
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	world.call("_close_venue")
	if not check(ledger.outfit_id=="tideline" and ledger.clothing_slots=={"jacket":"jacket_ash","pants":"pants_charcoal"} and world.get("cash")==100-catalog.piece_price("jacket_ash")-catalog.piece_price("pants_charcoal"),"independent paid pieces mix and persist"):
		return
	world.set("cash",200)
	world.call("_toggle_interaction")
	world.set("_wardrobe_index",catalog.browse_ids().find("glasses_night"))
	world.call("_update_venue_panel")
	var visual:Node3D=player.get_node("Visual")
	if not check(visual.get("_accessories").has("glasses_night") and not ledger.owns_piece("glasses_night"),"live accessory preview is separate from ownership"):
		return
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	world.set("_wardrobe_index",catalog.browse_ids().find("watch_shift"))
	world.call("_update_venue_panel")
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	world.set("_wardrobe_index",catalog.browse_ids().find("reset_glasses"))
	world.call("_update_venue_panel")
	world.call("_venue_action",3)
	world.call("_close_venue")
	if not check(ledger.owns_piece("glasses_night") and not ledger.clothing_slots.has("glasses") and ledger.clothing_slots.get("watch")=="watch_shift" and ledger.clothing_slots.get("jacket")=="jacket_ash" and not visual.get("_accessories")["glasses_night"].visible and visual.get("_accessories")["watch_shift"].visible and world.get("cash")==200-catalog.piece_price("glasses_night")-catalog.piece_price("watch_shift"),"accessories removable without losing ownership or other slots"):
		return
	world.call("_toggle_interaction")
	world.call("_cycle_wardrobe_category",1)
	if not check(world.get("_wardrobe_category")=="OUTFITS","category navigation selects outfits"):
		return
	world.call("_cycle_wardrobe_category",1)
	if not check(world.get("_wardrobe_category")=="JACKETS" and catalog.browse_ids()[world.get("_wardrobe_index")]=="jacket_ash","category navigation filters jackets"):
		return
	world.call("_venue_action",2)
	if not check(catalog.browse_ids()[world.get("_wardrobe_index")]=="jacket_oxide","category next advances within jackets"):
		return
	world.call("_toggle_fitting_compare")
	if not check(visual.get("clothing_slots")==ledger.clothing_slots and world.get("_fitting_compare"),"compare restores actual equipped look"):
		return
	world.call("_toggle_fitting_compare")
	if not check(visual.get("clothing_slots").get("jacket")=="jacket_oxide" and ledger.clothing_slots.get("jacket")=="jacket_ash","compare returns to nonpersistent try-on"):
		return
	world.call("_close_venue")
	if not check(visual.get("clothing_slots")==ledger.clothing_slots,"closing fitting restores committed look"):
		return
	store.call("set_local_light",false,Vector3.INF)
	if not check(not clerk.visible and clerk.process_mode==Node.PROCESS_MODE_DISABLED,"unoccupied shop pauses clerk"):
		return
	for id in Store.IDS:
		var spec:Dictionary=Store.STORES[id]
		if not check(Store.for_lot(spec["block"],spec["lot"])==id and Store.entry(id).is_finite(),"fixed fashion parcel directory"):
			return
		var theme:Dictionary=Store.THEMES[id]
		if not check(Store.carries(id,theme["featured"]) and not str(theme["clerk"]).is_empty(),"featured product and clerk authored"):
			return
		for item in spec["stock"]:
			if not check(not catalog.listing(item).is_empty(),"valid stock item"):
				return
	if not check(not Store.carries(Store.ID,"obscura_sable") and Store.carries("obscura","obscura_sable"),"exclusive designer stock"):
		return
	city.call("set_focus",Store.entry("quay_standard"))
	var quay:Node3D=city.call("nearby_walk_in",Store.entry("quay_standard"))
	if not check(is_instance_valid(quay) and quay.get("clothing_store_id")=="quay_standard","North Quay physical clothing store"):
		return
	player.global_position=quay.call("clothing_counter")
	quay.call("set_local_light",true,player.global_position)
	if not check(quay.get_node("ThreadlineClerk").call("get_staff_state")["name"]=="Ren Ives","Quay has distinct employee"):
		return
	world.call("_on_menu_action","fashion_waypoint:obscura")
	world.get("game_menu").call("hide_for_game")
	world.set("cash",500)
	world.call("_toggle_interaction")
	world.set("_wardrobe_quote_id","obscura_sable")
	world.call("_venue_action",3)
	if not check(not ledger.owns_outfit("obscura_sable") and world.get("cash")==500,"wrong-store quote cannot debit"):
		return
	world.call("_close_venue")
	world.call("_toggle_interaction")
	world.call("_cycle_wardrobe_category",-1)
	if not check(world.get("_wardrobe_category")=="LOOKS","personal looks accessible at any shop"):
		return
	world.call("_save_fitting_look")
	if not check(ledger.saved_look("look_1").get("slots")==ledger.clothing_slots,"save complete committed combination"):
		return
	var saved_slots:Dictionary=ledger.clothing_slots.duplicate()
	ledger.clear_piece("watch",true)
	world.call("_save_fitting_look")
	if not check(world.get("_look_save_pending") and ledger.saved_look("look_1")["slots"]==saved_slots,"replace requires confirmation"):
		return
	world.call("_venue_action",3)
	if not check(ledger.clothing_slots==saved_slots and not world.get("_look_save_pending"),"equip saved look without paying"):
		return
	world.call("_cycle_wardrobe_category",-1)
	if not check(world.get("_wardrobe_category")=="OWNED" and "tideline" in world.call("_wardrobe_visible_ids") and not "obscura_sable" in world.call("_wardrobe_visible_ids"),"owned-only inventory spans retailers"):
		return
	world.call("_close_venue")
	var first:Array=Store.stock_for_day(Store.THRIFT,0)
	var next:Array=Store.stock_for_day(Store.THRIFT,1)
	if not check("signal_rivet" in first and not "signal_rivet" in next and "signal_static" in next and Store.stock_for_day(Store.THRIFT,3)==first,"three deterministic thrift drops"):
		return
	city.call("set_focus",Store.entry(Store.THRIFT))
	var thrift:Node3D=city.call("nearby_walk_in",Store.entry(Store.THRIFT))
	if not check(is_instance_valid(thrift) and thrift.get("clothing_store_id")==Store.THRIFT,"Brickwater thrift shop physical"):
		return
	player.global_position=thrift.call("clothing_counter")
	var clock:Node=world.get("day_night")
	clock.set("day_index",0)
	clock.call("set_hour",23.5)
	world.set("cash",100)
	world.call("_toggle_interaction")
	world.set("_wardrobe_index",catalog.browse_ids().find("signal_rivet"))
	world.call("_update_venue_panel")
	world.call("_venue_action",3)
	clock.call("advance_hour",1.0)
	if not check(clock.get("day_index")==1 and "signal_rivet" in world.call("_wardrobe_visible_ids"),"midnight retains open checkout stock"):
		return
	world.call("_venue_action",3)
	if not check(ledger.owns_outfit("signal_rivet") and world.get("cash")==100-catalog.price("signal_rivet"),"quoted secondhand item purchased once"):
		return
	world.call("_close_venue")
	world.call("_toggle_interaction")
	if not check(not "signal_rivet" in world.call("_wardrobe_visible_ids") and "signal_static" in world.call("_wardrobe_visible_ids"),"reopen rotates stock"):
		return
	world.call("_close_venue")
	world.call("_toggle_interaction")
	world.set("_wardrobe_index",catalog.browse_ids().find("patch_deadcarrier"))
	world.call("_update_venue_panel")
	if not check(visual.get("clothing_slots").get("patch")=="patch_deadcarrier" and not ledger.owns_piece("patch_deadcarrier"),"fitted patch preview"):
		return
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	world.call("_venue_action",3)
	world.call("_close_venue")
	if not check(ledger.owns_piece("patch_deadcarrier") and ledger.clothing_slots.get("patch")=="patch_deadcarrier","collectible patch purchase and equip"):
		return
	world.call("_toggle_interaction")
	world.set("_wardrobe_index",catalog.browse_ids().find("patch_voltage"))
	world.call("_update_venue_panel")
	world.call("_close_venue")
	if not check(visual.get("clothing_slots").get("patch")=="patch_deadcarrier" and not ledger.owns_piece("patch_voltage"),"unbought patch preview restores paid art"):
		return
	var retail_save:Dictionary=ledger.snapshot()
	var invalid_look:Dictionary=retail_save.duplicate(true)
	invalid_look["saved_looks"]["look_2"]={"outfit":"obscura_sable","slots":{}}
	if not check(not fresh.valid_snapshot(invalid_look),"unowned preset rejected"):
		return
	if not check(fresh.restore(world.get("cash"),retail_save) and fresh.outfit_id=="tideline" and fresh.clothing_slots==ledger.clothing_slots and fresh.saved_look("look_1")==ledger.saved_look("look_1") and not fresh.owns_home(),"pre-tenancy wardrobe save round trip"):
		return
	print("WALK_IN_LOT PASS: physical doors, multiple rooms, upper floor ascent/descent, bounded walls, streamed finish, world-coordinate restore and exit")
	await preload("res://tests/retire_fixture.gd").finish(self, world)
