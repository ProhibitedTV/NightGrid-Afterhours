extends Node3D
## One reusable visual rider at the authored sidewalk waiting position.
## The same skinned actor walks to the S6, blends into the passenger
## hardpoint and steps back out. No crowd lease or player input lock.
const Visual=preload("res://scripts/pedestrian_rig_visual.gd")
const MODELS = preload("res://scripts/resident_cast.gd").MODELS
var _visual:Node3D
var _style:=-1
var _departing:=false
var _departure_elapsed:=0.0
var _seat_parent:Node
var _seated:=false
var _boarding:=false
var _path:Array[Vector3]=[]
var _station:=Transform3D.IDENTITY
var _transfer:=0.0
var _start_pose:Transform3D
var _end_pose:Transform3D
var _standing:Array[Transform3D]=[]
var _sitting:Array[Transform3D]=[]
var _rig:Skeleton3D
const TRANSFER_SECONDS := .85
const STEP_SPEED := 1.55
const DOOR := Vector3(1.75, 0, .64)
const SWING_SECONDS := .46
var _swing:=0.0

func _ready()->void:
	hide()

func show_rider(style:int,rider:String,point:Vector3)->void:
	if not point.is_finite():
		hide_rider()
		return
	leave_seat()
	_reset_walk()
	var selected:=posmod(style,MODELS.size())
	if selected!=_style:
		if is_instance_valid(_visual):
			_visual.hide()
			remove_child(_visual)
			_visual.queue_free()
		_visual=Visual.new()
		_visual.call("set_pedestrian_model",MODELS[selected])
		add_child(_visual)
		var rigs:=_visual.find_children("*","Skeleton3D",true,false)
		_rig=rigs[0] if not rigs.is_empty() else null
		_visual.call("set_activity","STOREFRONT")
		_style=selected
	_departing=false
	_visual.call("set_locomotion",0.0)
	_visual.call("set_motion_identity",rider.hash())
	_visual.call("set_activity","STOREFRONT")
	global_position=point
	rotation.y=PI
	_visual.process_mode=Node.PROCESS_MODE_INHERIT
	show()

func _reset_walk()->void:
	_path.clear()
	_transfer=0.0
	_swing=0.0
	_boarding=false
	_departing=false
	_standing.clear()
	_sitting.clear()

# Up to three legs around the parked S6. A far-side kerb must connect
# around the nearer bumper, never straight across the cabin.
static func door_path(car:Node3D,kerb:Vector3)->Array[Vector3]:
	var at:=car.to_local(kerb)
	var path:Array[Vector3]=[]
	if absf(at.x)<1.35 and absf(at.z)<2.8:
		return path
	var bumper:=3.1 if at.z>=0.0 else -3.1
	if at.x<DOOR.x:
		if absf(at.z)<3.1 and at.x<=-1.35:
			path.append(car.to_global(Vector3(-DOOR.x,0,bumper)))
		path.append(car.to_global(Vector3(DOOR.x,0,bumper)))
	path.append(car.to_global(DOOR))
	for index in path.size():
		path[index].y=kerb.y
	return path

func begin_boarding(style:int,rider:String,point:Vector3,car:Node3D,path:Array[Vector3])->void:
	show_rider(style,rider,point)
	_station=car.global_transform
	_path=path.duplicate()
	_boarding=true
	_visual.call("set_activity","WALK")

func is_boarding()->bool:
	return _boarding

func parked_for_boarding(car:Node3D)->bool:
	return car.global_position.distance_to(_station.origin)<.45 and car.global_basis.x.dot(_station.basis.x)>.99

func _walk(delta:float)->void:
	if _path.is_empty():
		return
	var offset:=_path[0]-global_position
	if offset.length()>.001:
		var heading:=atan2(offset.x,offset.z)
		rotation.y=rotate_toward(rotation.y,heading,delta*8.0)
		_visual.call("anticipate_turn",angle_difference(rotation.y,heading))
		_visual.call("set_locomotion",STEP_SPEED)
		global_position=global_position.move_toward(_path[0],STEP_SPEED*delta)
	if global_position.distance_to(_path[0])<.001:
		_path.pop_front()
		if _path.is_empty():
			_visual.call("anticipate_turn",0.0)
			_visual.call("set_locomotion",0.0)

func _capture_pose(target:Array[Transform3D])->void:
	target.clear()
	for i in _rig.get_bone_count():
		target.append(_rig.get_bone_pose(i))

# The seat pose disables the animation player. Blend only this rider,
# only for the transfer. The normal walk/idle player owns the sidewalk.
func _blend_seat(weight:float)->void:
	for i in _sitting.size():
		_rig.set_bone_pose(i,_standing[i].interpolate_with(_sitting[i],weight))

func advance_boarding(delta:float,car:Node3D,ignore:RID)->bool:
	if not _path.is_empty():
		_walk(delta)
		return true
	if _swing<SWING_SECONDS:
		if _swing==0.0:
			if not car.get("hero_visual").call("passenger_clear",ignore):
				return false
			car.get("hero_visual").call("cycle_passenger_door")
		_swing+=delta
		return true
	if not _seated:
		_start_pose=global_transform
		if not _attach(car):
			return false
		_end_pose=transform
	_transfer=minf(1.0,_transfer+delta/TRANSFER_SECONDS)
	var t:=smoothstep(.0,1.0,_transfer)
	global_transform=_start_pose.interpolate_with(car.global_transform*_end_pose,t)
	_blend_seat(t)
	if _transfer>=1.0:
		transform=_end_pose
		_boarding=false
		_swing=0.0
		_transfer=0.0
	return true

# Detach immediately on payment. A departing car cannot drag the
# pedestrian with it. Walk the checked approach in reverse to the kerb.
func step_out(path:Array[Vector3],goal:Vector3)->void:
	var car:=get_parent() as Node3D
	car.get("hero_visual").call("cycle_passenger_door")
	_swing=SWING_SECONDS
	_start_pose=global_transform
	reparent(_seat_parent,true)
	_seat_parent=null
	_seated=false
	_path=path.duplicate()
	_end_pose=Transform3D(Basis(Vector3.UP,car.global_rotation.y+PI/2),_path.pop_back())
	_path.reverse()
	_path.append(goal)
	_departing=true
	_departure_elapsed=0.0
	_transfer=1.0

func begin_departure(style:int,rider:String,point:Vector3,goal:Vector3)->void:
	show_rider(style,rider,point)
	if not visible or not goal.is_finite() or point.distance_to(goal)>5.0:
		hide_rider()
		return
	_departing=true
	_departure_elapsed=0.0
	_path.append(goal)
	_visual.call("set_activity","WALK")

func advance_departure(delta:float)->bool:
	if not _departing or not is_finite(delta) or delta<=0.0 or delta>.1:
		return false
	if _swing>0.0:
		_swing=maxf(0.0,_swing-delta)
		return true
	if _transfer>0.0:
		_transfer=maxf(0.0,_transfer-delta/TRANSFER_SECONDS)
		var t:=smoothstep(.0,1.0,_transfer)
		global_transform=_end_pose.interpolate_with(_start_pose,t)
		_blend_seat(t)
		if _transfer<=0.0:
			_visual.call("resume_taxi_standing")
			_visual.call("set_activity","WALK")
	elif not _path.is_empty():
		_walk(delta)
	else:
		_visual.call("set_activity","STOREFRONT")
		_departure_elapsed+=delta
		if _departure_elapsed>=3.0:
			hide_rider()
			return false
	return true

func is_departing()->bool:
	return _departing

func seat_rider(style:int,rider:String,car:Node3D)->bool:
	if not is_instance_valid(car):
		return false
	show_rider(style,rider,car.global_position)
	return _attach(car)

func _attach(car:Node3D)->bool:
	if not is_instance_valid(_rig):
		return false
	_capture_pose(_standing)
	var pose:Dictionary=_visual.call("pose_taxi_seated")
	if pose.is_empty():
		hide_rider()
		return false
	_capture_pose(_sitting)
	_seat_parent=get_parent()
	reparent(car,false)
	rotation=Vector3(0,PI,0)
	var factor:float=pose["scale"]
	scale=Vector3.ONE*factor
	var hip:Vector3=pose["hip"]
	# Passenger hip above the fleet S6 SeatPassenger hardpoint.
	position=Vector3(.52,-.10,-.43)-Basis(Vector3.UP,PI)*hip*factor
	_seated=true
	return true

func is_seated()->bool:
	return _seated and not _boarding

func leave_seat()->void:
	if not _seated:
		return
	_seated=false
	if is_instance_valid(_seat_parent):
		reparent(_seat_parent,false)
	# Discard the complete scaled/rotated seat-local basis. The next
	# waiting/departure call sets its own world position and heading.
	transform=Transform3D.IDENTITY
	_visual.call("resume_taxi_standing")
	_seat_parent=null

func hide_rider()->void:
	if _departing and _transfer>0.0:
		_visual.call("resume_taxi_standing")
		transform=Transform3D.IDENTITY
	leave_seat()
	_reset_walk()
	hide()
	if is_instance_valid(_visual):
		_visual.process_mode=Node.PROCESS_MODE_DISABLED
