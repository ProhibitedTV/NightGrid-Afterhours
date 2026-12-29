extends SceneTree
## Deform the actual boot vertices with the same inverse binds as Godot.
## Headless rendering cannot read back a baked GPU skin.
const Cars = preload("res://scripts/road_car_catalog.gd")
const Fit = preload("res://scripts/driver_footwell.gd")
const Vehicle = preload("res://scripts/car.gd")
const Visual = preload("res://scripts/courier_visual.gd")
var boots := []
var bones := PackedInt32Array()
var skin: Skin
var failed := false
var body := []

func _initialize() -> void:
	call_deferred("_run")

func _load_boots(visual: Node3D, rig: Skeleton3D) -> void:
	for part: MeshInstance3D in visual.find_children("*","MeshInstance3D",true,false):
		if not part.skin:
			continue
		skin = part.skin
		for i in skin.get_bind_count():
			var label := skin.get_bind_name(i)
			bones.append(skin.get_bind_bone(i) if label.is_empty() else rig.find_bone(label))
		for i in part.mesh.get_surface_count():
			var a := part.mesh.surface_get_arrays(i)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var stride: int = a[Mesh.ARRAY_BONES].size()/v.size()
			for j in v.size():
				if v[j].y > 1.12:
					continue
				var links := []
				for k in range(j*stride, (j+1)*stride):
					var w: float = a[Mesh.ARRAY_WEIGHTS][k]
					if w > 0:
						links.append([a[Mesh.ARRAY_BONES][k],w])
				body.append([v[j],links])
				if v[j].y < .26:
					boots.append([v[j],links])
		break

func _bottom(rig: Skeleton3D, car: Node3D, points: Array) -> float:
	rig.force_update_all_bone_transforms()
	var local := car.global_transform.affine_inverse()*rig.global_transform
	var pose: Array[Transform3D] = []
	for i in bones.size():
		pose.append(local*rig.get_bone_global_pose(bones[i])*skin.get_bind_pose(i))
	var low := INF
	for boot in points:
		var y := 0.0
		for link in boot[1]:
			y += (pose[link[0]] * (boot[0] as Vector3)).y * link[1]
		low = minf(low,y)
	return low

func _run() -> void:
	var pedestrian := Node3D.new()
	root.add_child(pedestrian)
	var visual := Visual.new()
	pedestrian.add_child(visual)
	var rig := visual.skeleton
	var anim := visual.animations
	_load_boots(visual,rig)
	var library := anim.get_animation_library(&"")
	for model: String in [Cars.S6,Cars.R9]:
		var suffix := "_%s_%d" % [model,roundi(-Cars.DATA[model].seat.y*1000.)]
		for action in ["drive_car","board_car"]:
			if not library.has_animation(action+suffix):
				push_error("Street seat was not fitted during courier initialization")
				quit(1)
				return
		var fitted := library.get_animation("drive_car"+suffix)
		if Fit.prepare(library,rig,model,Cars.DATA[model].seat.y)!=suffix or library.get_animation("drive_car"+suffix)!=fitted:
			push_error("Seat fit was rebuilt on entry")
			quit(1)
			return
	print("BOOT VERTICES ",boots.size())
	var cockpit := false
	for key: String in ["",Cars.R9,Cars.KITE,Cars.V2,Cars.R9,Cars.LX,Cars.S6,Cars.TOR,Cars.RELAY]:
		var car := Vehicle.new()
		if not key.is_empty():
			car.configure_road_car(key)
		if key == Cars.R9:
			if cockpit:
				car.driver_station = car
			cockpit = true
		root.add_child(car)
		car.set_physics_process(false)
		visual.sit_in_vehicle(car,false,-.825)
		var floor_y: float = Fit.WELLS[Cars.S6 if key.is_empty() else key].x
		var floor_pan := -.565 if key in [Cars.V2,Cars.R9] else floor_y
		var low := _bottom(rig,car,boots)
		var seated := _bottom(rig,car,body)
		for phase in [0.0,.26,.51,.89]:
			anim.seek(phase*anim.current_animation_length,true)
			low = minf(low,_bottom(rig,car,boots))
		print("DRIVER ",key," ",anim.current_animation," sole ",low," clearance ",low-floor_y)
		if boots.size()<100 or low < floor_y or low > floor_y+.125 or seated < floor_pan:
			push_error("Boot outside footwell "+key)
			failed = true
		visual.return_to_player(pedestrian)
		visual.sit_in_vehicle(car,true,-.825)
		for phase in [.68,.78,.91]:
			anim.seek(phase*anim.current_animation_length,true)
			visual._physics_process(.016)
			var clearance := _bottom(rig,car,boots)-floor_pan
			if clearance < -.001:
				push_error("Boarding "+key+" "+str(phase)+" "+str(clearance))
				failed = true
		anim.seek(.18*anim.current_animation_length,true)
		car.speed = 4
		visual._physics_process(.016)
		if visual.current_pose != &"drive_car" or _bottom(rig,car,boots) < floor_y:
			push_error("Pull-away interruption "+key)
			failed = true
		visual.return_to_player(pedestrian)
		car.free()
	visual.free()
	print("DRIVER FOOTWELL ", "FAIL" if failed else "PASS")
	quit(1 if failed else 0)
