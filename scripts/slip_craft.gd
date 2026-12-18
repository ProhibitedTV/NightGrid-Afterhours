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
		if Bay.depth(q)<draft+.04:
			return false
	return true

func fits(p: Vector3,basis: Basis) -> bool:
	if not navigable(p,basis):
		return false
	_probe.transform=Transform3D(basis,p+_shape.position)
	return get_world_3d().direct_space_state.intersect_shape(_probe,1).is_empty()

func drive(dt: float,basin,throttle: float,steer: float,brake: bool) -> void:
	var surf:=id=="surf"
	var response: float=spec.turn
	var max_speed: float=spec.speed
	var at:=global_position
	var turn:=steer*response*clampf(absf(speed)/maxf(1.1,max_speed*.25),.08,1.)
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
	var crest: float=basin.lift(at)
	if riding:
		speed=Bay.RATE
		velocity=Vector3(forward.x*6.4,0,-speed)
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
	var water:=Bay.SEA+crest
	heave+=((water-at.y)*spring*spring-1.8*spring*heave)*dt
	velocity.y=heave
	var collided:=move_and_slide()
	if collided:
		contacts+=1
		speed*=.3
	var nose: float=basin.lift(at+forward*spec.size.z*.38)
	var stern: float=basin.lift(at-forward*spec.size.z*.38)
	hull.rotation.x=clampf(atan2(nose-stern,spec.size.z*.76),-.26,.26)
	hull.rotation.z=lerpf(hull.rotation.z,-_yaw_rate*(.09 if surf else .06),dt*5.)
