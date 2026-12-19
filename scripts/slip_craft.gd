extends CharacterBody3D
## One driver and four sparse, uncrewed moorings. Positive throttle is -Z.
const Bay=preload("res://scripts/slip_basin.gd")
var id: String
var spec: Dictionary
var speed:=0.
var heave:=0.
var riding:=false
var contacts:=0
var shoals:=0
var hull:=MeshInstance3D.new()
var _shape:=CollisionShape3D.new()
var _probe:=PhysicsShapeQueryParameters3D.new()
var _yaw_rate:=0.
var face:=Bay.Face.new()
var _launching:=false

func depart() -> void:
	_launching=position.distance_to(Bay.berth(id))<.35 and absf(rotation.y)<.05

# The four stations sit inside the chines. Bias the centre for boards
# and the waterplane for displacement craft. The driver shares this pose.
var _pitch:=0.
var _roll:=0.
var _leeway:=0.
var _planing:=0.
var _run:=0.
var _carve:=0.
var _response:=0.

func afloat(basin: Bay) -> void:
	position.y=_waterplane(basin,position)
	_trim(1.)

func _waterplane(basin:Bay,at:Vector3) -> float:
	var fore:Vector3=-global_basis.z*spec.size.z*.34
	var across:Vector3=global_basis.x*spec.size.x*.34
	var bow_r:=basin.lift(at+fore+across)
	var bow_l:=basin.lift(at+fore-across)
	var aft_r:=basin.lift(at-fore+across)
	var aft_l:=basin.lift(at-fore-across)
	_pitch=atan2(bow_r+bow_l-aft_r-aft_l,4.*fore.length())+.061*_planing
	_roll=atan2(bow_r+aft_r-bow_l-aft_l,4.*across.length())
	var mean:=(bow_r+bow_l+aft_r+aft_l)*.25
	var contact:=lerpf(basin.lift(at),mean,.27 if id=="surf" else .64)
	return Bay.SEA+contact+float(spec.draft)*.26*_planing

func _trim(blend:float) -> void:
	var bank:=_yaw_rate*(.115 if id=="surf" or id=="jet" else .058)
	hull.rotation.x=lerpf(hull.rotation.x,clampf(_pitch,-.34,.34),blend)
	hull.rotation.z=lerpf(hull.rotation.z,clampf(_roll-bank,-.4,.4),blend)

func take_wave() -> void:
	riding=true
	_run=maxf(0.,velocity.dot(face.direction))
	_carve=velocity.dot(Vector3.UP.cross(face.direction))

func _ride(dt:float,forward:Vector3,throttle:float) -> void:
	var along:=Vector3.UP.cross(face.direction)
	var grade:=clampf(-face.slope.dot(face.direction),-.18,.32)
	var back:=maxf(0.,-throttle)
	# Integrate gravity down the face and the pressure from the moving
	# shoulder. Outside the face there is no speed lock or catch-up impulse.
	var pressure:=smoothstep(-.85,.05,face.phase)*(1.-smoothstep(1.14,1.7,face.phase))
	var trim:=clampf((.58-face.phase)*1.8,-1.6,1.3)
	var force:=clampf((face.speed+trim-_run)*3.7,-6.,7.)*pressure
	var resistance:=.044*_run*_run+.043*_carve*_carve
	_run=maxf(0.,_run+dt*(9.81*grade+force*(1.-back)-resistance-6.8*back))
	var rail:=forward.dot(along)
	_carve=lerpf(_carve,rail*minf(7.,_run*1.27),1.-exp(-5.2*dt))
	velocity=face.direction*_run+along*_carve
	speed=velocity.length()

func build(key: String,model: Mesh) -> void:
	id=key
	name=key
	spec=Bay.FLEET[key]
	# Damped response around the authored running waterline. Effective
	# waterplane area excludes fine ends and accounts for entrained water.
	var area:float=spec.size.x*spec.size.z*.62
	_response=clampf(sqrt(1025.*9.81*area/(float(spec.mass)*1.32))*2.,7.8,float(spec.spring))
	hull.mesh=model
	hull.name="Hull"
	hull.visibility_range_end=180.
	add_child(hull)
	var box:=BoxShape3D.new()
	box.size=spec.size
	_shape.shape=box
	_shape.position.y=spec.size.y*.5-spec.draft
	add_child(_shape)
	_probe.shape=box
	_probe.exclude=[get_rid()]
	_probe.collision_mask=1
	motion_mode=MOTION_MODE_FLOATING
	position=Bay.berth(key)

func driving_seat() -> Vector3:
	return spec.seat

func park(at: Vector3,angle: float) -> void:
	speed=0.
	_yaw_rate=0.
	riding=false
	_launching=false
	heave=0.
	_leeway=0.
	_planing=0.
	_run=0.
	_carve=0.
	velocity=Vector3.ZERO
	hull.rotation=Vector3.ZERO
	global_position=at
	rotation.y=angle
	reset_physics_interpolation()

func navigable(p: Vector3,basis: Basis) -> bool:
	var draft: float=spec.draft
	for j in range(-1,2):
		var q: Vector3=p+basis.z*float(j)*(spec.size.z*.49)
		var beam: Vector3=basis.x*spec.size.x*.49
		for side in range(-1,2):
			if Bay.depth(q+beam*side)<draft+.1:
				return false
	return true

func fits(p: Vector3,basis: Basis) -> bool:
	if not navigable(p,basis):
		return false
	_probe.transform=Transform3D(basis,p+_shape.position)
	return get_world_3d().direct_space_state.intersect_shape(_probe,1).is_empty()

func drive(dt: float,basin: Bay,throttle: float,steer: float,brake: bool) -> void:
	var surf:=id=="surf"
	var response: float=spec.turn
	var max_speed: float=spec.speed
	var at:=global_position
	basin.sample(at,face)
	# Give a straight launch enough eastward clearance to miss the next berth.
	# Manual helm input always takes over.
	if absf(steer)>.08 or throttle<0. or at.x>55.:
		_launching=false
	if _launching and throttle>0.:
		steer=clampf((rotation.y+.86)*2.,0.,1.)
	var turn:=steer*response*clampf(absf(speed)/maxf(1.1,max_speed*.25),.54 if surf else .08,1.)
	if riding:
		# A held stick sets a carving angle relative to this moving face.
		var angle:=(-global_basis.z).signed_angle_to(face.direction,Vector3.UP)
		turn=clampf((steer*1.08-angle)*3.8,-2.6,2.6)
	if speed<0:
		turn=-turn
	_yaw_rate=lerpf(_yaw_rate,turn,minf(1.,dt*(8. if id=="jet" else 4.5)))
	var next_yaw:=rotation.y-_yaw_rate*dt
	if absf(_yaw_rate)>.001:
		if fits(at,Basis(Vector3.UP,next_yaw)):
			rotation.y=next_yaw
		else:
			_yaw_rate=0.
	var forward:=-global_basis.z
	if riding:
		_ride(dt,forward,throttle)
	else:
		var thrust: float=spec.thrust
		var resistance: float=spec.drag
		var wanted:=max_speed*throttle*(.26 if throttle<0 else 1.)
		var ratio:=absf(speed)/max_speed
		var froude:=absf(speed)/sqrt(9.81*float(spec.size.z))
		_planing=smoothstep(.47,1.42,froude)*float(spec.plane)
		var drag:=resistance*absf(speed)*(.58+.42*ratio)*(1.-.21*_planing)
		if brake or is_zero_approx(throttle) or speed*throttle<0.:
			speed=move_toward(speed,0.,dt*(.36+drag+(thrust*1.51 if brake or speed*throttle<0 else .0)))
		else:
			speed=move_toward(speed,wanted,dt*thrust*(1.-.43*ratio*ratio-.14*ratio))
		# Preserve transverse momentum after yaw. The loaded keel damps
		# sideslip more strongly than the planing jet. No drift in a berth.
		if not surf:
			var starboard:=global_basis.x
			var slip:=velocity.dot(starboard)-dt*face.slope.dot(starboard)*3.2*minf(absf(speed),1.)
			_leeway=clampf(slip*exp(-float(spec.keel)*dt),-absf(speed)*.28,absf(speed)*.28)
		velocity=forward*speed+global_basis.x*_leeway
	var predicted:=at+velocity*dt
	if not navigable(predicted,global_basis):
		shoals+=1
		speed=0.
		velocity=Vector3.ZERO
	var water:=_waterplane(basin,at+velocity*dt)
	# Implicit critically damped heave remains bounded on short waves.
	var w:=_response
	heave=(heave+dt*w*w*(water-at.y))/((1.+w*dt)*(1.+w*dt))
	velocity.y=heave
	var collided:=move_and_slide()
	if collided:
		contacts+=1
		speed*=.3
	if surf:
		basin.sample(position,face)
	_trim(1.-exp(-dt*_response))
