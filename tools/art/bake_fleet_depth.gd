extends "res://tools/art/bake_exchange_depth.gd"
## Use the live assembly order and actual post-fit material overrides.
## Rigid components stay in their own moving coordinate systems.
const Cars = preload("res://scripts/road_car_catalog.gd")
const Finishes = preload("res://scripts/fleet_finishes.gd")
const Fleet = preload("res://scripts/imported_vehicle_visual.gd")
const Cinder = preload("res://scripts/road_car_visual.gd")
const FILE = "res://assets/models/nightgrid/motor_pool/rigid_depth.res"

func _build() -> void:
	var bank := Resource.new()
	var instances := 0
	for key: String in Cars.CITY_BAYS:
		var rig: Node3D
		var color := Color(Cars.POOL[key][1])
		if key == Cars.R9:
			rig = Cinder.new()
			rig.call("configure",color)
		else:
			rig = Fleet.new()
			rig.call("configure",key,color)
		root.add_child(rig)
		Finishes.mount(rig,key)
		for part: MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):
			if key == Cars.R9 and rig.get("_crash_sources").has(part):
				continue
			var mesh := part.mesh as ArrayMesh
			if not mesh or mesh.resource_name.is_empty() or mesh.get_surface_count() < 3:
				continue
			if part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or part.skin:
				continue
			var slots := Depth.opaque_slots(mesh,part)
			if slots.size() < 3: continue
			var id := mesh.resource_name
			if not id.is_valid_identifier():
				push_error("Invalid resource name "+id)
				quit(1)
				return
			var signature := Depth.row_signature(mesh,slots)
			instances += 1
			if bank.has_meta(id):
				assert(bank.get_meta(id).get_meta("signature") == signature)
				continue
			_append(mesh,slots,Transform3D.IDENTITY)
			bank.set_meta(id,_finish(id,signature))
		rig.free()
	var error := ResourceSaver.save(bank,FILE,ResourceSaver.FLAG_COMPRESS)
	print("FLEET DEPTH ",error_string(error)," meshes=",bank.get_meta_list().size()," instances=",instances)
	quit(int(error!=OK or instances == 0))
