extends Node3D
## Campaign-only North Quay. All movement runs on the normal player tick.
const Bay=preload("res://scripts/slip_basin.gd")
const Boat=preload("res://scripts/slip_craft.gd")
const Dock=preload("res://scripts/north_slip_dock.gd")
const Models=preload("res://assets/models/nightgrid/north_slip/north_slip.glb")
const Mix=preload("res://scripts/audio_mix.gd")
const WAKE=preload("res://shaders/slip_wake.gdshader")
const WIND_SEA=preload("res://assets/models/nightgrid/north_slip/wind_sea.png")
var _spray:=GPUParticles3D.new()
var _mist:=ParticleProcessMaterial.new()
var _surge:=AudioStreamPlayer3D.new()
var _froth:=ShaderMaterial.new()
var _volume:=MeshInstance3D.new()
var _fog:=ShaderMaterial.new()
var _width:=PackedFloat32Array()
var _length:=PackedFloat32Array()
var _drift:=PackedVector3Array()
var _pontoon:MeshInstance3D
var _port:=false
var _audio_clock:=0.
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
var _splash_time:=0.
var _landing:=Vector3.ZERO
var _climb:=0.
var _reach:=0.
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
	var hardware:=Dock.FITTINGS.instantiate()
	for id: String in Bay.FLEET:
		var boat:=Boat.new()
		boat.build(id,models.get_node(Bay.FLEET[id].model).mesh)
		if id=="skiff" or id=="cruiser":
			var prop:=hardware.get_node("Twins" if id=="cruiser" else "Outboard") as MeshInstance3D
			prop.owner=null
			prop.reparent(boat.hull,false)
			prop.visibility_range_end=40.
		boats[id]=boat
		_moorings.append(boat)
		add_child(boat)
	hardware.free()
	models.free()
	# Update before the player's fixed step, even on a multi-tick render frame.
	process_physics_priority=rider.process_physics_priority-1
	water=game.city_perimeter.get_node("NorthQuay_OpenHarbor").material_override
	water.set_shader_parameter("pilot",true)
	var dock=game.city_perimeter.get_node("NorthSlip")
	_pontoon=dock.service_float
	water.set_shader_parameter("lanterns",dock.lanterns)
	water.set_shader_parameter("lamp_color",Dock.LAMP_COLOR)
	var ripple:=PlaneMesh.new()
	ripple.size=Vector2.ONE
	ripple.subdivide_width=9
	ripple.subdivide_depth=13
	_froth.shader=WAKE
	ripple.material=_froth
	for material:ShaderMaterial in [water,_froth]:
		material.set_shader_parameter("wind_sea",WIND_SEA)
		material.set_shader_parameter("swell",Bay.SWELL)
		material.set_shader_parameter("crossing",Bay.CROSS)
		material.set_shader_parameter("chop",Bay.CHOP)
	for i in 24:
		var particle:=MeshInstance3D.new()
		particle.mesh=ripple
		particle.extra_cull_margin=1.6
		_width.append(0.)
		_length.append(0.)
		_drift.append(Vector3.ZERO)
		particle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(particle)
		particle.hide()
		foam.append(particle)
		_life.append(0.)
	for emitter in [_sound,_wash]:
		emitter.bus=Mix.OUTSIDE_EFFECTS
		emitter.unit_size=5.
		emitter.max_distance=27.
		add_child(emitter)
	_wash.stream=preload("res://assets/audio/road_cars/tire_spray.wav")
	_sound.stream=preload("res://assets/audio/road_cars/cinder_load.wav")
	_surge.bus=Mix.OUTSIDE_BEDS
	_surge.unit_size=6.
	_surge.max_distance=32.
	var lap:=load("res://assets/audio/morrow_bay/harbor.ogg") as AudioStreamOggVorbis
	lap.loop=true
	_surge.stream=lap
	add_child(_surge)
	_setup_waterline()
	_setup_spray()

func _setup_spray() -> void:
	# One emitter for the occupied craft or entry burst. World space
	# droplets retain momentum independently of the moving transom.
	_spray.emitting=false
	_spray.amount=112
	_spray.lifetime=.46
	_spray.visibility_aabb=AABB(Vector3(-12,-3,-12),Vector3(24,8,24))
	_spray.visibility_range_end=38.
	_spray.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mist.gravity=Vector3.DOWN*9.81
	_mist.direction=Vector3.UP
	_mist.spread=48.
	_mist.initial_velocity_min=1.65
	_mist.initial_velocity_max=3.58
	_mist.scale_min=.42
	_mist.scale_max=1.46
	_mist.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_mist.emission_sphere_radius=.19
	_spray.process_material=_mist
	var bead:=QuadMesh.new()
	bead.size=Vector2(.019,.035)
	var coat:=ShaderMaterial.new()
	coat.shader=preload("res://shaders/slip_spray.gdshader")
	bead.material=coat
	_spray.draw_pass_1=bead
	add_child(_spray)

func _setup_waterline() -> void:
	var screen:=QuadMesh.new()
	screen.size=Vector2(2.,2.)
	_fog.shader=preload("res://shaders/slip_immersion.gdshader")
	_fog.set_shader_parameter("particles",WIND_SEA)
	_fog.render_priority=90
	_volume.mesh=screen
	_volume.material_override=_fog
	_volume.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_volume.extra_cull_margin=12.
	_volume.hide()
	add_child(_volume)

func _process(_dt:float) -> void:
	var camera:=get_viewport().get_camera_3d()
	if camera==null:
		return
	var eye:=camera.global_position
	var depth:=Bay.depth(eye)
	var immersion:=0.
	if depth>0. and eye.y>Bay.SEA-depth:
		immersion=Bay.SEA+basin.lift(eye)-eye.y
	if immersion<=0. and not _volume.visible:
		return
	_volume.visible=immersion>0.
	world.world_audio.immersion=smoothstep(.0,.17,immersion)
	if _volume.visible:
		_volume.position=eye
		_fog.set_shader_parameter("elapsed",basin.time)
		_fog.set_shader_parameter("immersion",immersion)
		_fog.set_shader_parameter("sunlight",world.day_night.daylight_amount())
		_fog.set_shader_parameter("sediment",basin.wind)

func _exit_tree() -> void:
	if is_instance_valid(world) and is_instance_valid(world.world_audio):
		world.world_audio.immersion=0.

func _sea_audio() -> void:
	# The nearest length of the actual wall, or the shoulder while riding.
	var p:=rider.global_position
	var at:=Vector3(Bay.EDGE,Bay.SEA,clampf(p.z,-380.,-254.))
	var surf:=Bay.exposure(p) if active() else 0.
	if surf>.32:
		at=p+Vector3.FORWARD*1.6
	if at.distance_squared_to(p)>32.*32.:
		if _surge.playing:
			_surge.stop()
		return
	var energy:=clampf(absf(basin.lift(at))*(1.1 if surf>.32 else 12.),0.,1.)
	_surge.position=at
	_surge.volume_db=-18.+5.*basin.wind+4.*energy
	_surge.pitch_scale=.89+surf*.21+basin.wind*.13
	if not _surge.playing:
		_surge.play()

func _publish_wash() -> void:
	var at:=basin.wake_origin
	var packet:=Vector4(at.x,at.z,basin.wake_beam,basin.wake_strength)
	var axis:=Vector2(basin.wake_aft.x,basin.wake_aft.z)
	water.set_shader_parameter("transom",packet)
	water.set_shader_parameter("aft",axis)
	_froth.set_shader_parameter("transom",packet)
	_froth.set_shader_parameter("aft",axis)

func _physics_process(dt: float) -> void:
	if not _pending.is_empty():
		for id: String in _pending:
			var pose: Array=_pending[id]
			var boat: Boat=boats[id]
			var at:=Vector3(pose[0],Bay.SEA,pose[1])
			if boat.fits(at,Basis(Vector3.UP,pose[2])):
				boat.park(at,pose[2])
		_pending.clear()
	var wind_before:=basin.wind
	basin.sea_state(world.day_night.get_weather(),dt)
	basin.advance(dt)
	water.set_shader_parameter("elapsed",basin.time)
	if wind_before!=basin.wind:
		water.set_shader_parameter("wind",basin.wind)
		_froth.set_shader_parameter("wind",basin.wind)
	_audio_clock-=dt
	if _audio_clock<=0.:
		_audio_clock=.1
		_sea_audio()
		water.set_shader_parameter("daylight",world.day_night.daylight_amount())
	if basin.wake_strength>0. and (craft==null or craft.id=="surf"):
		basin.wake_strength=move_toward(basin.wake_strength,0.,dt)
		_publish_wash()
	if rider.global_position.z> -155. and not active() and _life.count(0.)==_life.size():
		return
	if _pontoon.position.distance_squared_to(rider.position)<120.*120.:
		var fwd:=basin.lift(_pontoon.position+Vector3.FORWARD*2.8)
		var aft:=basin.lift(_pontoon.position+Vector3.BACK*2.8)
		_pontoon.position.y=Bay.SEA+.5*(fwd+aft)
		_pontoon.rotation.x=atan2(fwd-aft,5.6)
	_froth.set_shader_parameter("elapsed",basin.time)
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
		ring.position+=_drift[i]*dt
		ring.set_instance_shader_parameter("age",age)
		ring.scale=Vector3(_width[i]*(.72+age*1.45),1.,_length[i]*(.91+.42*age))

func _wake(dt: float,amount: float) -> void:
	var motor:=craft!=null and craft.id!="surf"
	if motor:
		var aft:=craft.global_basis.z
		var stern:Vector3=craft.position+aft*craft.spec.size.z*.47
		basin.set_wash(stern,aft,craft.spec.size.x,smoothstep(.08,1.,amount))
		_publish_wash()
		_sound.global_position=stern
		_sound.pitch_scale=(.52 if craft.id=="cruiser" else (.76 if craft.id=="skiff" else 1.05))+.69*amount
		_sound.volume_db=-22.+amount*9.
		if not _sound.playing:
			_sound.play()
	if _splash_time>0.:
		_splash_time=maxf(0.,_splash_time-dt)
	var spraying:=motor and amount>.31
	if spraying:
		_spray.position=basin.wake_origin+Vector3.UP*.04
		_mist.direction=Vector3.UP+basin.wake_aft*(.35 if craft.id=="jet" else 1.3)
		_spray.amount_ratio=amount
	if _spray.emitting!=(spraying or _splash_time>.13):
		_spray.emitting=spraying or _splash_time>.13
	if _splash_time>0. and not motor:
		return
	if amount<.04:
		_wash.stop()
		return
	_wash.global_position=rider.global_position
	_wash.pitch_scale=(.89 if swimming else 1.25)+.4*amount
	var pulse:=absf(sin(_stroke.phase)) if swimming or not motor else 1.
	_wash.volume_db=-27.+10.*amount+4.*pulse+2.*basin.wind
	if not _wash.playing:
		_wash.play()
	_trail-=dt
	if _trail>0.:
		return
	_trail=.075 if motor else .145
	var heading:=craft.global_basis.z if craft!=null else -rider.velocity.slide(Vector3.UP).normalized()
	var lateral:=Vector3.UP.cross(heading)
	var at:=rider.global_position
	if motor:
		var beam:float=craft.spec.size.x
		var length:float=craft.spec.size.z
		at=craft.position+heading*length*.46
		var jet:=craft.id=="jet"
		_patch(at,heading,Vector3.ZERO,(.76 if jet else .94)*beam,1.55+1.36*amount,.57+.37*amount)
		if amount>.24:
			var side:=1. if _port else -1.
			_port=not _port
			# One side every other emission. Span the swept distance even
			# for the short waterline of the jet at full throttle.
			var strip:=maxf(length*.66,absf(craft.speed)*.32)
			var bow:=craft.position-heading*(length*.4-strip*.39)+lateral*beam*.44*side
			_patch(bow,heading+lateral*side*.21,lateral*side*(.64+amount*2.6),.41+beam*.32,strip,amount*.64)
	else:
		var side:=1. if sin(_stroke.phase)>0. else -1.
		if craft!=null:
			at=craft.position+heading*.98
		_patch(at+lateral*side*.24,heading,lateral*side*.31,.82,1.18,amount*.81)

func _patch(at:Vector3,heading:Vector3,drift:Vector3,width:float,length:float,power:float) -> void:
	var slot:=emitted%foam.size()
	var ring:=foam[slot]
	_width[slot]=width
	_length[slot]=length
	_drift[slot]=drift
	ring.position=Vector3(at.x,Bay.SEA,at.z)
	ring.rotation.y=atan2(heading.x,heading.z)
	ring.set_instance_shader_parameter("power",power)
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
	_stroke.influence=1.
	_stroke.climbing=false
	_climb=0.
	_reach=0.
	swimming=false
	wet=false
	_sound.stop()
	_wash.stop()
	_splash_time=0.
	_spray.emitting=false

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
	_climb=0.
	_stroke.climbing=false
	_stroke.influence=1.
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
			_reach=1.
			swimming=true
			_splash(exit)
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
			# Keep the validated landing and collider immediately available.
			# The courier's hands and boots finish the climb against the rungs.
			_landing=landing
			_climb=.55
			_stroke.climbing=true
			_stroke.active=true
		return true
	if active() and event.is_action_pressed("interior_toggle"):
		recover()
		return true
	return active() and (event.is_action_pressed("skate_toggle") or event.is_action_pressed("interact") or event.is_action_pressed("transit_toggle") or event.is_action_pressed("car_toggle") or event.is_action_pressed("use_supply"))

func _splash(at:Vector3) -> void:
	for side:float in [-1.,1.]:
		_patch(at,Vector3.BACK,Vector3.RIGHT*side*.69,1.08,1.44,.95)
	_wash.global_position=at
	_wash.volume_db=-13.
	_wash.pitch_scale=1.18
	_wash.play()
	_spray.position=at+Vector3.UP*.14
	_mist.direction=Vector3.UP
	_spray.amount_ratio=1.
	_spray.emitting=true
	_splash_time=.28

func _prone(dt: float,power: float) -> void:
	_stroke.active=true
	_stroke.phase+=dt*(2.1+power*4.7)
	_stroke.power=power
	rider.visual.update_motion(Vector3.ZERO,true,false,false,false,dt)
	rider.visual.rotation.x=1.21 if swimming else 1.35
	rider.visual.rotation.z=.104*power*sin(_stroke.phase) if swimming else 0.
	if craft!=null:
		var deck:=craft.global_basis*craft.hull.basis
		rider.visual.basis=deck*Basis.from_euler(Vector3(1.35,PI,0.))
		rider.visual.position=deck*Vector3(0,.09,.74)-Vector3.UP
	else:
		rider.visual.position=-rider.visual.basis.y*.91+Vector3.UP*(.092+.038*power*cos(2.*_stroke.phase))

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
			craft.take_wave()
			world.skate.stance.push_phase=0.
			world.skate.stance.catch_lift=0.
			world.skate.stance.active=true
			_stroke.active=false
			world._notify("On the face   •   carve inside the white water.")
		else:
			world._notify("Missed it • paddle south with the next white crest.")
	var hits:=craft.contacts
	craft.drive(dt,basin,clampf(throttle,-1.,1.),axis.x,brake)
	rider.velocity=craft.velocity
	rider.global_position=craft.global_position+Vector3.UP
	if not surf:
		rider.visual.basis=craft.hull.basis*Basis(Vector3.UP,PI)
		rider.visual.position=craft.hull.basis*craft.driving_seat()
	if surf:
		if craft.riding:
			if craft.face.exposure<.24 or craft.face.phase<-.9 or craft.face.phase>1.68 or hits!=craft.contacts or is_zero_approx(craft.speed):
				_leave(true)
				return
			world.skate.stance.turn=axis.x
			world.skate.stance.tuck=.63+.26*absf(axis.x)
			rider.visual.basis=craft.global_basis*craft.hull.basis*Basis.from_euler(Vector3(0,PI*.56,-axis.x*.14))
			rider.visual.position=craft.global_basis*craft.hull.basis*Vector3.UP*.08-Vector3.UP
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
	if _climb>0.:
		_climb=maxf(0.,_climb-dt)
		if p.distance_squared_to(_landing)>.16:
			_climb=0.
		var phase:=1.-_climb/.55
		_stroke.phase=phase*TAU
		var offset:=Vector3(1.87*(1.-smoothstep(.44,1.,phase)),-1.84*(1.-smoothstep(0.,.76,phase)),0.)
		rider.visual.position=offset+Vector3.DOWN*.95
		rider.visual.rotation.y=-PI*.5
		_stroke.active=_climb>0.
		_stroke.climbing=_climb>0.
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
	var was_swimming:=swimming
	swimming=immersed>(1.04 if swimming else 1.23) and (swimming or p.y<water+.48)
	if swimming and not was_swimming:
		_splash(p)
	var motion:=dir*(3.18 if swimming else 2.26)
	var vertical:=clampf((water-.143-p.y)*9.,-4.3,5.) if swimming else maxf(-6.,minf(0.,rider.velocity.y)-24.*dt)
	rider.velocity=Vector3(motion.x,vertical,motion.z)
	if dir.length_squared()>.01:
		rider.visual.rotation.y=lerp_angle(rider.visual.rotation.y,atan2(dir.x,dir.z),dt*9.)
	rider.move_and_slide()
	_reach=move_toward(_reach,1. if swimming else 0.,dt*4.6)
	if swimming or _reach>0.:
		_prone(dt,axis.length()*_reach)
		rider.visual.position=(Vector3.DOWN*.95).lerp(rider.visual.position,_reach)
		rider.visual.rotation.x=1.21*_reach
		_stroke.influence=_reach
	else:
		_stroke.active=false
		_stroke.influence=1.
		rider.visual.position=Vector3.DOWN*.95
		rider.visual.rotation.x=0.
		rider.visual.rotation.z=0.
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
