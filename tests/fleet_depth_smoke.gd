extends "res://tests/exchange_depth_smoke.gd"
## Compare each of the actual moving depth parts with the original topology.
const Cars = preload("res://scripts/road_car_catalog.gd")
const Finishes = preload("res://scripts/fleet_finishes.gd")
const Fleet = preload("res://scripts/imported_vehicle_visual.gd")
const Cinder = preload("res://scripts/road_car_visual.gd")
const Bank = preload("res://assets/models/nightgrid/motor_pool/rigid_depth.res")

func _verify() -> void:
	var seen := {}
	var attachments := 0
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
			var original := part.mesh
			if not Depth.attach_baked(part,Bank):
				continue
			var child := part.get_node("RigidDepth") as MeshInstance3D
			_check(child.transform == Transform3D.IDENTITY and child.layers == part.layers, "caster pose")
			_check(child.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "caster mode")
			_check(part.mesh == original and part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "visible mesh")
			_check(not Depth.attach_baked(part,Bank), "duplicated caster")
			var slots := Depth.opaque_slots(original,part)
			_check(_faces(original,slots) == _faces(child.mesh,[0]), "fleet triangles "+original.resource_name)
			if not seen.has(child.mesh):
				_lods(child.mesh)
				seen[child.mesh] = true
			attachments += 1
		rig.free()
	_check(seen.size() == Bank.get_meta_list().size() and attachments == 119, "coverage")
	print("FLEET DEPTH parts=",attachments," unique=",seen.size()," levels=",levels," failures=",failures)
	quit(int(failures>0))
