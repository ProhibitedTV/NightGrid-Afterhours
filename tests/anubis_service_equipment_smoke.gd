extends SceneTree
const Interior = preload("res://scripts/interior_system.gd")
const Civic = preload("res://scripts/civic_services.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _fail(reason: String) -> void:
	push_error("ANUBIS_SERVICE: "+reason)
	quit(1)

func _verify() -> void:
	var rooms := Interior.new()
	root.add_child(rooms)
	var total := 0
	var shared: Dictionary = {}
	for id in ["crane_supply","south_bus_yard","power_annex","freight_control"]:
		var site: Dictionary = {}
		for candidate in Civic.SITES:
			if candidate["id"] == id:
				site = candidate
				break
		if site.is_empty():
			_fail("Missing authored service "+id)
			return
		rooms.enter(site,"CIVIC",Vector3(2,1,3))
		var room: Node3D = rooms.get("_room")
		var group := room.get_node_or_null("AnubisServiceEquipment")
		var count := 0
		var expected := 5 if site["kind"]=="GARAGE" else (2 if site["kind"]=="UTILITY" else 0)
		if expected == 0 and group != null:
			_fail("Unrelated warehouse changed")
			return
		if expected > 0 and group == null:
			_fail("No equipment at "+id)
			return
		if group != null:
			for child in group.get_children():
				if child is StaticBody3D:
					continue
				var view := child as MeshInstance3D
				if view == null or view.mesh == null or not view.has_meta("anubis_authored_fallback") or view.has_meta("anubis_dressing_asset"):
					_fail("Missing authored service fallback")
					return
				var asset := str(view.get_meta("anubis_authored_fallback"))
				var bounds: AABB = view.transform * view.mesh.get_aabb()
				var on_bench := asset in ["welder","junction"]
				var bottom := 1.805 if on_bench else 0.0
				if absf(bounds.position.y-bottom)>.002 or not bounds.position.is_finite() or not bounds.size.is_finite() or bounds.size.length()<=.001 or absf(bounds.get_center().x)<4.0:
					_fail("Invalid fit or aisle obstruction "+asset)
					return
				var body := group.get_node_or_null(str(view.name)+"Collision") as StaticBody3D
				if on_bench:
					if body != null:
						_fail("Unneeded bench collision")
						return
				else:
					if body == null or not body.position.is_equal_approx(bounds.get_center()) or not (body.get_child(0).shape as BoxShape3D).size.is_equal_approx(bounds.size):
						_fail("Missing fitted floor collision "+asset)
						return
				if shared.has(asset) and shared[asset]!=view.mesh:
					_fail("Mesh cache not reused "+asset)
					return
				shared[asset]=view.mesh
				count+=1
		if count != expected:
			_fail("Wrong placement count at "+id)
			return
		total+=count
		if rooms.leave()!=Vector3(2,1,3) or rooms.is_inside():
			_fail("Room exit changed")
			return
		await process_frame
		if is_instance_valid(room):
			_fail("Room leaked after exit")
			return
	if total!=12 or shared.size()!=7:
		_fail("Incomplete service equipment coverage")
		return
	print("ANUBIS_SERVICE PASS: 12 authored fallback sites, 3 service rooms, 7 shared meshes")
	quit(0)
