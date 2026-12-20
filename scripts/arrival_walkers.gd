extends Node3D
## Two local actors on surveyed pedestrian-only frontage strips. Animate
## only the nearest town. City traffic, witnesses and saves stay independent.
const Rig = preload("res://scripts/pedestrian_rig_visual.gd")
const Cast = preload("res://scripts/resident_cast.gd")
var routes := {}
var active := ""
var people: Array[CharacterBody3D] = []
var _interval := .0

func _ready() -> void:
	for i in 2:
		var walker := CharacterBody3D.new()
		walker.name="Resident"
		walker.floor_snap_length=.17
		walker.collision_layer=0
		var hit:=CollisionShape3D.new()
		hit.position.y=.902
		var shape:=CapsuleShape3D.new()
		shape.height=1.8
		shape.radius=.32
		hit.shape=shape
		walker.add_child(hit)
		people.append(walker)
		add_child(walker,true)
		walker.hide()
		walker.process_mode=Node.PROCESS_MODE_DISABLED

func _activate(id: String) -> void:
	active=id
	for i in people.size():
		var walker:=people[i]
		if id.is_empty():
			walker.hide()
			walker.process_mode=Node.PROCESS_MODE_DISABLED
			walker.collision_layer=0
			continue
		# Swap only on town admission. The same two physical walkers keep
		# their collision shapes and the original local route owner.
		var old := walker.get_node_or_null("ResidentRig")
		if old != null:
			old.free()
		var rig := Rig.new()
		rig.name = "ResidentRig"
		rig.set_pedestrian_model(Cast.MODELS[Cast.style(id,i)])
		walker.add_child(rig)
		var segment: Array=routes[id][i]
		walker.process_mode=Node.PROCESS_MODE_INHERIT
		walker.position=segment[0].lerp(segment[1],.22+.31*i)
		walker.rotation.y=atan2(segment[1].x-segment[0].x,segment[1].z-segment[0].z)
		walker.set_meta("target",1)
		walker.set_meta("wait",.0)
		walker.velocity=Vector3.ZERO
		walker.collision_layer=1
		rig.set_resident_finish(id.hash()+i)
		rig.set_locomotion(0.)
		walker.reset_physics_interpolation()
		walker.show()

func _physics_process(dt: float) -> void:
	_interval-=dt
	if _interval<=0.0:
		_interval=.34
		var cam:=get_viewport().get_camera_3d()
		if cam==null:
			return
		var next: String=""
		for key: String in routes:
			var p: Vector3=routes[key][0][0]
			if p.distance_squared_to(cam.global_position)<pow(216 if key==active else 176,2):
				next=key
				break
		if next!=active:
			_activate(next)
	if active.is_empty():
		return
	for i in people.size():
		var walker:=people[i]
		var rig:=walker.get_node("ResidentRig")
		var index: int=walker.get_meta("target")
		var rest: float=walker.get_meta("wait")
		var goal: Vector3=routes[active][i][index]
		var flat:=goal-walker.position
		flat.y=0.
		if flat.length_squared()<.12:
			walker.set_meta("target",1-index)
			rest=2.4+i*2.3
		walker.set_meta("wait",maxf(.0,rest-dt))
		var forward:=flat.normalized()
		var heading:=atan2(forward.x,forward.z)
		if rest<.68:
			walker.rotation.y=lerp_angle(walker.rotation.y,heading,minf(1.,dt*6.))
		rig.anticipate_turn(angle_difference(walker.rotation.y,heading) if rest<.90 else 0.0)
		var motion:=forward*(1.16+.13*i) if rest<=0 else Vector3.ZERO
		var previous:=walker.position
		walker.velocity=motion-Vector3.UP*.63
		# Stay on the pavement even if a player parks across the route.
		walker.move_and_slide()
		var distance: float=Vector2(walker.position.x-previous.x,walker.position.z-previous.z).length()
		rig.set_locomotion(distance/maxf(dt,.001))
		if rest<=0 and distance<dt*.3:
			walker.set_meta("target",1-index)
			walker.set_meta("wait",1.2)
