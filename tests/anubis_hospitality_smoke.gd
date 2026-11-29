extends SceneTree
const Interior = preload("res://scripts/interior_system.gd")
const Venues = preload("res://scripts/venue_system.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _fail(reason: String) -> void:
	push_error("ANUBIS_HOSPITALITY: "+reason)
	quit(1)

func _verify() -> void:
	var rooms := Interior.new()
	root.add_child(rooms)
	var shared: Dictionary = {}
	var total := 0
	var venues := Venues.new()
	# Use the actual authored catalog rather than synthetic room IDs.
	for id in ["helix_espresso","copper_cup","ink_tonic","afterimage","dock_nine"]:
		var site: Dictionary = {}
		for candidate in venues.VENUES:
			if candidate["id"] == id:
				site = candidate
				break
		if site.is_empty():
			_fail("Missing venue "+id)
			return
		rooms.enter(site,"VENUE",Vector3(2,1,3))
		var room: Node3D = rooms.get("_room")
		var props := room.get_node_or_null("AnubisHospitality")
		var expected := 14 if site["kind"]=="CAFE" else 2
		if props == null or props.get_child_count()!=expected:
			_fail("Wrong fitted prop count at "+id)
			return
		for node in props.get_children():
			var view := node as MeshInstance3D
			if view == null or view.mesh == null or not view.has_meta("anubis_dressing_asset"):
				_fail("Missing real imported mesh")
				return
			var asset: String = str(view.get_meta("anubis_dressing_asset"))
			var bounds: AABB = view.transform * view.mesh.get_aabb()
			var bottom := .915 if asset in ["cup","plates"] else 1.885
			if absf(bounds.position.y-bottom)>.002 or not bounds.position.is_finite() or bounds.size.length()<=.001:
				_fail("Floating or invalid prop "+asset)
				return
			if shared.has(asset) and shared[asset]!=view.mesh:
				_fail("Mesh cache not reused "+asset)
				return
			shared[asset]=view.mesh
			total+=1
		if rooms.leave()!=Vector3(2,1,3) or rooms.is_inside():
			_fail("Room lifetime or exit changed")
			return
		await process_frame
		if is_instance_valid(room):
			_fail("Room and its dressing did not free")
			return
	venues.free()
	if total!=34 or shared.size()!=6:
		_fail("Incomplete venue coverage")
		return
	print("ANUBIS_HOSPITALITY PASS: 34 fitted sites, 5 real venues, 6 shared meshes")
	quit(0)
