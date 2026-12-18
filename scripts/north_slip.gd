extends Node3D
## Campaign-only North Quay. All movement runs on the normal player tick.
const Bay=preload("res://scripts/slip_basin.gd")
const Boat=preload("res://scripts/slip_craft.gd")
const Dock=preload("res://scripts/north_slip_dock.gd")
const Models=preload("res://assets/models/nightgrid/north_slip/north_slip.glb")
const Mix=preload("res://scripts/audio_mix.gd")
const WAKE=preload("res://shaders/slip_wake.gdshader")
var world
var rider: CharacterBody3D
var basin:=Bay.new()
var boats: Dictionary={}
var _moorings: Array[Boat]=[]
var craft: Boat
var wet:=false
var swimming:=false
var _stroke
var water: ShaderMaterial
var foam: Array[MeshInstance3D]=[]
var _life:=PackedFloat32Array()
var emitted:=0
var _trail:=0.
var _sound:=AudioStreamPlayer3D.new()
var _wash:=AudioStreamPlayer3D.new()
var _check:=PhysicsShapeQueryParameters3D.new()
var _pending: Dictionary={}
var _mask:=1
var _layer:=1

func setup(game) -> void:
	name="NorthSlipFleet"
	world=game
	rider=game.player
	game.add_child(self)
	_mask=rider.collision_mask
	_layer=rider.collision_layer
	_check.shape=rider.get_node("CollisionShape3D").shape
	_check.exclude=[rider.get_rid()]
	_stroke=preload("res://scripts/swim_stroke.gd").new()
	_stroke.active=false
	rider.visual.skeleton.add_child(_stroke)
	var models:=Models.instantiate()
	for id: String in Bay.FLEET:
		var boat:=Boat.new()
		boat.build(id,models.get_node(Bay.FLEET[id].model).mesh)
		boats[id]=boat
		_moorings.append(boat)
		add_child(boat)
	models.free()
	# Update before the player's fixed step, even on a multi-tick render frame.
	process_physics_priority=rider.process_physics_priority-1
	water=game.city_perimeter.get_node("NorthQuay_OpenHarbor").material_override
	water.set_shader_parameter("pilot",true)
	water.set_shader_parameter("swell",Bay.SWELL)
	water.set_shader_parameter("crossing",Bay.CROSS)
	water.set_shader_parameter("chop",Bay.CHOP)
	var ripple:=PlaneMesh.new()
	ripple.size=Vector2.ONE
	var froth:=ShaderMaterial.new()
	froth.shader=WAKE
	ripple.material=froth
	for i in 24:
		var particle:=MeshInstance3D.new()
		particle.mesh=ripple
		particle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(particle)
		particle.hide()
		foam.append(particle)
		_life.append(0.)
	for emitter in [_sound,_wash]:
		emitter.bus=Mix.EFFECTS
		emitter.unit_size=5.
		emitter.max_distance=27.
		add_child(emitter)
	_wash.stream=_spray()
	_sound.stream=load("res://assets/audio/road_cars/cinder_load.wav")

func _spray() -> AudioStreamWAV:
	var rng:=RandomNumberGenerator.new()
	rng.seed=7766
	var bytes:=PackedByteArray()
	var low:=0.
	for i in 22050:
		low=low*.71+rng.randf_range(-.29,.29)
		bytes.append(clampi(roundi(128+low*(60.+54.*exp(-float(i%11025)/2600.))),0,255))
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate=22050
	stream.data=bytes
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	stream.loop_end=bytes.size()
	return stream

func _physics_process(dt: float) -> void:
	if not _pending.is_empty():
		for id: String in _pending:
			var pose: Array=_pending[id]
			var boat: Boat=boats[id]
			var at:=Vector3(pose[0],Bay.SEA,pose[1])
			if boat.fits(at,Basis(Vector3.UP,pose[2])):
				boat.park(at,pose[2])
		_pending.clear()
	basin.advance(dt)
	water.set_shader_parameter("elapsed",basin.time)
	if rider.global_position.z> -155. and not active() and _life.count(0.)==_life.size():
		return
	for boat: Boat in _moorings:
		if boat!=craft:
			if boat.position.distance_squared_to(rider.position)<180.*180.:
				boat.afloat(basin)
	for i in foam.size():
		if _life[i]<=0.:
			continue
		_life[i]=maxf(.0,_life[i]-dt)
		var ring:=foam[i]
		ring.visible=_life[i]>0.
		if not ring.visible:
			continue
		var age:=1.-_life[i]/1.22
		var width: float=ring.get_meta("width")
		var drift: Vector3=ring.get_meta("drift")
		ring.position+=drift*dt
		ring.position.y=Bay.SEA+basin.lift(ring.position)+.035
		ring.set_instance_shader_parameter("age",age)
		ring.scale=Vector3(width*(.46+age),1.,width*.57)

func _wake(dt: float,amount: float) -> void:
	var motor:=craft!=null and craft.id!="surf"
	if motor:
		_sound.global_position=craft.global_position
		_sound.pitch_scale=(.52 if craft.id=="cruiser" else (.76 if craft.id=="skiff" else 1.05))+.69*amount
		_sound.volume_db=-22.+amount*9.
		if not _sound.playing:
			_sound.play()
	if amount<.04:
		_wash.stop()
		return
	_wash.global_position=rider.global_position
	_wash.pitch_scale=(.89 if swimming else 1.25)+.4*amount
	_wash.volume_db=-23.+9.*amount
	if not _wash.playing:
		_wash.play()
	_trail-=dt
	if _trail>0.:
		return
	_trail=.085 if motor else .17
	var width:=1.2
	var at:=rider.global_position
	if craft!=null:
		width=craft.spec.size.x+1.
		at=craft.global_position+craft.global_basis.z*(craft.spec.size.z*.49)
	var slot:=emitted%foam.size()
	foam[slot].set_meta("width",width)
	var side:=1. if emitted%2==0 else -1.
	var heading:=craft.global_basis.z if craft!=null else -rider.velocity.normalized()
	var lateral:=Vector3.UP.cross(heading)*side
	foam[slot].position=at+lateral*width*.14
	foam[slot].rotation.y=atan2(heading.x,heading.z)+side*.41
	foam[slot].set_meta("drift",lateral*width*.38)
	_life[slot]=1.22
	emitted+=1

func active() -> bool:
	return wet or craft!=null

func _reachable(boat: Boat,at: Vector3,afloat: bool) -> bool:
	var p:=boat.to_local(at)
	var reach: float=boat.spec.size.x*.5+(1.34 if afloat else (4.2 if boat.id=="surf" else 3.2))
	return absf(p.x)<reach and absf(p.z)<boat.spec.size.z*.5+.78 and absf(p.y)<2.2

func nearby() -> Boat:
	if rider.global_position.z> -248 or rider.global_position.x<41.:
		return null
	for boat: Boat in _moorings:
		if _reachable(boat,rider.global_position,swimming):
			return boat
	return null

func ladder() -> float:
	var p:=rider.global_position
	if p.x<46.65 or p.x>49.3:
		return 0.
	for z: float in Dock.LADDERS:
		if absf(z-p.z)<1.7:
			return z
	return 0.

func _missing() -> Boat:
	var p:=rider.global_position
	if active() or p.x<37. or p.x>46.65 or p.z> -269. or not rider.is_on_floor():
		return null
	for id: String in boats:
		var mooring:=Bay.berth(id)
		if absf(p.z-mooring.z)<2.6 and boats[id].position.distance_to(mooring)>1.:
			return boats[id]
	return null

func _recall(boat: Boat) -> void:
	var home:=Bay.berth(boat.id)
	if not boat.fits(home,Basis.IDENTITY):
		world._notify("Berth blocked. Clear the water first.")
		return
	boat.park(home,0.)
	world._notify("Harbor patrol returned "+boat.spec.title+".")

func _clear(at: Vector3) -> bool:
	_check.transform=Transform3D(Basis.IDENTITY,at)
	return get_world_3d().direct_space_state.intersect_shape(_check,1).is_empty()

func _on_foot() -> void:
	world.skate.stance.active=false
	if craft!=null:
		if rider.visual.get_parent()!=rider:
			rider.visual.return_to_player(rider)
		craft.park(Vector3(craft.position.x,Bay.SEA,craft.position.z),craft.rotation.y)
		craft.afloat(basin)
		craft=null
	rider.collision_mask=_mask
	rider.collision_layer=_layer
	rider.velocity=Vector3.ZERO
	rider.visual.position=Vector3.DOWN*.95
	rider.visual.rotation=Vector3(0,world.yaw+PI,0)
	_stroke.active=false
	swimming=false
	wet=false
	_sound.stop()
	_wash.stop()

func _exit_at(at: Vector3) -> void:
	_on_foot()
	rider.global_position=at
	rider.reset_physics_interpolation()
	world._snap_camera()

func recover() -> void:
	for offset in [0.,-2.,2.]:
		var at:=Vector3(42,1.16,-259.+offset)
		if _clear(at):
			_exit_at(at)
			world._notify("Harbor patrol • recovered at North Slip.")
			return

func _board(boat: Boat) -> void:
	world.skate.stop()
	world.weapons.holster()
	rider.visual.reset_terrain()
	_stroke.active=false
	_wash.stop()
	swimming=false
	wet=false
	craft=boat
	boat.depart()
	rider.collision_layer=0
	rider.collision_mask=0
	rider.velocity=Vector3.ZERO
	rider.global_position=boat.global_position+Vector3.UP
	if boat.id!="surf":
		rider.visual.sit_in_vehicle(boat,false,0.)
	else:
		_prone(0.,0.)
	world.yaw=boat.rotation.y
	world.pitch=.35
	rider.reset_physics_interpolation()
	world._snap_camera()
	world._notify(boat.spec.title+"   •   "+("Paddle northeast past the calm water. Turn south to catch a crest." if boat.id=="surf" else "Slow down to leave the helm."))

func _leave(wipe:=false) -> void:
	if not wipe and absf(craft.speed)>1.65:
		world._notify("Brake before stepping off.")
		return
	var p:=craft.global_position
	if not wipe and p.x<51. and p.z< -255 and p.z> -343:
		var landing:=Vector3(45.9,1.16,p.z)
		if _reachable(craft,landing,false) and _clear(landing):
			_exit_at(landing)
			return
	for s: float in [1.,-1.]:
		var exit: Vector3=p+craft.global_basis.x*s*(craft.spec.size.x*.5+1.03)
		exit.y=Bay.SEA+basin.lift(exit)-.11
		if Bay.depth(exit)+basin.lift(exit)>1.35 and _clear(exit):
			_exit_at(exit)
			wet=true
			swimming=true
			if wipe:
				world._notify("Wipeout   •   Swim back to the board or call patrol.")
			return
	if wipe:
		recover()
	else:
		world._notify("No clear exit. Move away from the obstruction.")

func handle(event: InputEvent) -> bool:
	if event.is_action_pressed("interact"):
		var missing:=_missing()
		if missing!=null:
			_recall(missing)
			return true
	if event.is_action_pressed("car_toggle"):
		if craft!=null:
			_leave()
			return true
		var boat:=nearby()
		if boat!=null:
			_board(boat)
			return true
	if event.is_action_pressed("interact") and craft==null and ladder()!=0.:
		var landing:=Vector3(45.35,1.16,ladder())
		if _clear(landing):
			_exit_at(landing)
		return true
	if active() and event.is_action_pressed("interior_toggle"):
		recover()
		return true
	return active() and (event.is_action_pressed("skate_toggle") or event.is_action_pressed("interact") or event.is_action_pressed("transit_toggle") or event.is_action_pressed("car_toggle") or event.is_action_pressed("use_supply"))

func _prone(dt: float,power: float) -> void:
	_stroke.active=true
	_stroke.phase+=dt*(2.1+power*4.7)
	_stroke.power=power
	rider.visual.update_motion(Vector3.ZERO,true,false,false,false,dt)
	rider.visual.rotation.x=1.11 if swimming else 1.35
	if craft!=null:
		rider.visual.rotation.y=craft.rotation.y+PI
		rider.visual.position=craft.global_basis.z*.74-Vector3.UP*.91
	else:
		rider.visual.position=-rider.visual.basis.y*.91

func catchable() -> bool:
	if craft==null or craft.id!="surf" or craft.riding:
		return false
	basin.sample(craft.position,craft.face)
	return Bay.takeoff(craft.face,-craft.global_basis.z,craft.speed)

func _surf_hint() -> String:
	if catchable():
		return "CATCH NOW"
	if craft.face.exposure<=.48:
		return "Paddle offshore • NE of ramp" if craft.position.z> -300. else "Find swell between piers"
	if (-craft.global_basis.z).dot(craft.face.direction)<.55:
		return "Turn south toward shore"
	return "Paddle with the next crest"

func _pilot(dt: float,axis: Vector2) -> void:
	var surf:=craft.id=="surf"
	var brake:=Input.is_action_pressed("drive_brake") and not surf
	var throttle: float=-axis.y
	if not surf:
		throttle+=Input.get_action_strength("drive_accelerate")-Input.get_action_strength("drive_reverse")
	if surf and Input.is_action_just_pressed("jump"):
		if craft.riding:
			_leave(true)
			return
		if catchable():
			craft.riding=true
			world.skate.stance.push_phase=0.
			world.skate.stance.active=true
			_stroke.active=false
			world._notify("On the face   •   carve inside the white water.")
		else:
			world._notify("Missed it • paddle south with the next white crest.")
	var hits:=craft.contacts
	craft.drive(dt,basin,clampf(throttle,-1.,1.),axis.x,brake)
	rider.velocity=craft.velocity
	rider.global_position=craft.global_position+Vector3.UP
	if surf:
		if craft.riding:
			if craft.face.exposure<.24 or craft.face.phase<-.9 or craft.face.phase>1.68 or hits!=craft.contacts or is_zero_approx(craft.speed):
				_leave(true)
				return
			world.skate.stance.turn=axis.x
			world.skate.stance.tuck=.42
			rider.visual.rotation=Vector3(0,craft.rotation.y+PI*.56,-axis.x*.14)
			rider.visual.position=Vector3.DOWN*.92
			rider.visual.update_motion(Vector3.ZERO,true,false,false,false,dt)
		else:
			_prone(dt,clampf(absf(craft.speed)/3.,0.,1.))
	if absf(craft.speed)>.7 and Input.get_vector("look_left","look_right","look_up","look_down").length()<.1:
		world.yaw=lerp_angle(world.yaw,craft.rotation.y,1.-exp(-3.1*dt))
	_wake(dt,minf(1.,absf(craft.speed)/craft.spec.speed))

func step(dt: float) -> bool:
	var p:=rider.global_position
	if craft!=null:
		_pilot(dt,Input.get_vector("move_left","move_right","move_forward","move_backward"))
		return true
	if p.z> -246. or p.x<34. or p.x>151.:
		if wet:
			_on_foot()
		return false
	if p.y< -2. or p.z< -382:
		recover()
		return true
	var depth:=Bay.depth(p)
	if depth<=0. or p.y>1.15:
		if wet:
			_on_foot()
		return false
	if not wet:
		world.skate.stop()
		world.weapons.holster()
		rider.visual.reset_terrain()
		wet=true
	var axis:=Input.get_vector("move_left","move_right","move_forward","move_backward")
	var dir:=Vector3(axis.x,0,axis.y).rotated(Vector3.UP,world.yaw)
	var water:=Bay.SEA+basin.lift(p)
	# Separate entry/exit thresholds prevent chatter on the sloping apron.
	var immersed:=depth+water-Bay.SEA
	swimming=immersed>(1.04 if swimming else 1.23) and (swimming or p.y<water+.48)
	var motion:=dir*(3.18 if swimming else 2.26)
	var vertical:=clampf((water-.143-p.y)*9.,-4.3,5.) if swimming else maxf(-6.,minf(0.,rider.velocity.y)-24.*dt)
	rider.velocity=Vector3(motion.x,vertical,motion.z)
	if dir.length_squared()>.01:
		rider.visual.rotation.y=lerp_angle(rider.visual.rotation.y,atan2(dir.x,dir.z),dt*9.)
	rider.move_and_slide()
	if swimming:
		_prone(dt,axis.length())
	else:
		_stroke.active=false
		rider.visual.position=Vector3.DOWN*.95
		rider.visual.rotation.x=0.
		rider.visual.update_motion(motion,true,false,false,false,dt)
	_wake(dt,axis.length()*.62)
	return true

func prompt(pad: bool) -> String:
	var board:="Y" if pad else "E"
	var rescue:="LB patrol" if pad else "H patrol"
	if craft!=null:
		if craft.id=="surf":
			if craft.riding:
				return "SURF   •   Carve   •   "+("LS back" if pad else "S")+" stall   •   "+("A" if pad else "Space")+" bail   •   "+rescue
			return _surf_hint()+"   •   "+("LS paddle   A stand" if pad else "W paddle   A/D turn   Space stand")+"   •   "+board+" leave   •   "+rescue
		return craft.spec.title+"   %d km/h   •   "%roundi(absf(craft.speed)*3.6)+("RT/LT   LS turn   B brake" if pad else "W/S   A/D turn   Space brake")+"   •   "+board+" exit   •   "+rescue
	if ladder()!=0.:
		return ("X" if pad else "G")+" climb dock ladder   •   "+rescue
	var missing:=_missing()
	if missing!=null:
		return ("X" if pad else "G")+" recall to berth   •   "+missing.spec.title
	var target:=nearby()
	if target!=null:
		return board+"   Borrow / reboard   •   "+target.spec.title
	if wet:
		return ("SWIM" if swimming else "WADE")+"   •   "+("Left stick" if pad else "WASD")+"   •   Yellow ladders on west pier   •   "+rescue
	if absf(rider.position.x-41.)<6. and rider.position.z< -233.:
		return "NORTH SLIP   •   Ramp east   /   Surf, jet ski, skiff & cruiser along pier"
	return ""

func snapshot() -> Dictionary:
	var saved: Dictionary={}
	for id in boats:
		var boat: Boat=boats[id]
		if Vector2(boat.position.x-Bay.berth(id).x,boat.position.z-Bay.berth(id).z).length()>.03 or absf(boat.rotation.y)>.01:
			saved[id]=[boat.position.x,boat.position.z,wrapf(boat.rotation.y,-PI,PI)]
	return saved

func restore(data: Dictionary) -> void:
	if active():
		_on_foot()
	for id in boats:
		boats[id].park(Bay.berth(id),0.)
	_pending=data.duplicate(true)
