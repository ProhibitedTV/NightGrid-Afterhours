extends SkeletonModifier3D
## Subtle inertia applied to the upper body only. Does not alter feet,
## collision, camera facing or authored action poses.
const MAX_PITCH = deg_to_rad(8.0)
const MAX_ROLL = deg_to_rad(10.0)
var _spine := -1
var _head := -1
var _look := 0.0
var _breath := 0.0
var _previous_velocity := Vector3.ZERO
var _initialized := false
var lean := Vector2.ZERO

func configure() -> bool:
	_spine = get_skeleton().find_bone("Spine")
	_head = get_skeleton().find_bone("Head")
	return _spine>=0

func reset() -> void:
	_initialized = false
	_previous_velocity = Vector3.ZERO
	lean = Vector2.ZERO
	_look = 0.0
	_breath = 0.0
	active = false

static func target_lean(acceleration: Vector3,speed: float,yaw_rate: float) -> Vector2:
	var pitch := clampf(acceleration.z*.006,-MAX_PITCH,MAX_PITCH)
	var roll := clampf(-acceleration.x*.006-yaw_rate*minf(speed,8.0)*.008,-MAX_ROLL,MAX_ROLL)
	return Vector2(pitch,roll)*smoothstep(.2,1.5,speed)

func update_posture(velocity: Vector3,yaw_rate: float,delta: float,enabled: bool,world_to_body: Basis = Basis.IDENTITY) -> void:
	if not enabled or _spine<0:
		reset()
		return
	active = true
	var acceleration := Vector3.ZERO
	var speed := Vector2(velocity.x,velocity.z).length()
	var load_speed := speed
	if _initialized:
		# Differentiate in a common frame. Turning the character alone must
		# never generate acceleration. Preserve the final braking impulse.
		acceleration = world_to_body * ((velocity-_previous_velocity)/maxf(delta,.001))
		load_speed = maxf(speed,Vector2(_previous_velocity.x,_previous_velocity.z).length())
	_previous_velocity = velocity
	_initialized = true
	var target := target_lean(acceleration,load_speed,yaw_rate)
	_breath = fposmod(_breath+delta*TAU/4.1,2.0*TAU)
	var resting := 1.0-smoothstep(.04,.65,speed)
	target.x += resting*.009*sin(_breath)
	target.y += resting*.012*sin(_breath*.5)
	_look = lerpf(_look,clampf(yaw_rate*.095,-.30,.30),1.0-exp(-12.0*delta))
	lean = lean.lerp(target,1.0-exp(-8.0*delta))

func _process_modification_with_delta(_delta: float) -> void:
	if _spine<0 or (lean.length_squared()<.000001 and absf(_look)<.001):
		return
	var rig := get_skeleton()
	var spine := rig.get_bone_global_pose(_spine)
	# Imported courier faces local +Z. X rotation pitches forward,
	# Z rotation inclines the torso sideways. Preserve authored translation.
	spine.basis = Basis.from_euler(Vector3(lean.x,0,lean.y))*spine.basis
	rig.set_bone_global_pose(_spine,spine)
	if _head >= 0:
		# Lead the turn and stabilize the horizon while the torso banks.
		var head := rig.get_bone_global_pose(_head)
		head.basis = Basis.from_euler(Vector3(-lean.x*.45,_look,-lean.y*.72))*head.basis
		rig.set_bone_global_pose(_head,head)
