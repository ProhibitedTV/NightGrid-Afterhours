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

func afloat(basin: Bay) -> void:
	basin.sample(position,face)
	position.y=face.height
	_trim(basin,1.)

func _trim(basin: Bay,blend: float) -> void:
	var span: float=spec.size.z*.76
	var offset: Vector3=-global_basis.z*span*.5
	var pitch:=atan2(basin.lift(position+offset)-basin.lift(position-offset),span)
	var roll:=atan(face.slope.dot(global_basis.x))-_yaw_rate*(.09 if id=="surf" else .06)
	hull.rotation.x=lerpf(hull.rotation.x,clampf(pitch,-.34,.34),blend)
	hull.rotation.z=lerpf(hull.rotation.z,clampf(roll,-.34,.34),blend)

func build(key: String,model: Mesh) -> void:
	id=key
	name=key
	spec=Bay.FLEET[key]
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
		var along:=Vector3.UP.cross(face.direction)
		var trim:=clampf((.63-face.phase)*2.6,-1.8,1.8)
		var drift:=forward.dot(along)*6.7
		var run:=(face.speed+trim)*(1.+minf(throttle,0.)*.87)
		velocity=face.direction*run+along*drift
		speed=velocity.length()
	else:
		var thrust: float=spec.thrust
		var resistance: float=spec.drag
		var wanted:=max_speed*throttle*(.26 if throttle<0 else 1.)
		if brake or is_zero_approx(throttle) or speed*throttle<0.:
			speed=move_toward(speed,0.,dt*(.36+absf(speed)*resistance+(thrust*1.51 if brake or speed*throttle<0 else .0)))
		else:
			speed=move_toward(speed,wanted,dt*thrust*(1.-.58*absf(speed)/max_speed))
		velocity=forward*speed
	var predicted:=at+velocity*dt
	if not navigable(predicted,global_basis):
		shoals+=1
		speed=0.
		velocity=Vector3.ZERO
	var spring: float=spec.spring
	# Follow the next contact rather than lagging a full hull length when
	# running into a wave. Larger hulls bridge short chop between stations.
	var water:=Bay.SEA+basin.lift(at+velocity*dt)
	if not surf:
		var offset: Vector3=forward*spec.size.z*.32
		var end_mean:=Bay.SEA+.5*(basin.lift(predicted+offset)+basin.lift(predicted-offset))
		water=lerpf(water,end_mean,.39)
	heave+=((water-at.y)*spring*spring-1.8*spring*heave)*dt
	velocity.y=heave
	var collided:=move_and_slide()
	if collided:
		contacts+=1
		speed*=.3
	basin.sample(position,face)
	_trim(basin,minf(1.,dt*spring))
