extends "res://scripts/courier_terrain_feet.gd"
## Use the existing courier's two-bone solver, with targets in the moving
## deck frame rather than foot rays that would pin the skater to the road.
var turn:=0.
var tuck:=0.
var push_phase:=0.
var catch_lift:=0.
var contact_error:=0.
var samples:=0
var _upper: Array[int]=[]

func _ready() -> void:
	if not configure():
		return
	for bone in ["LeftArm","RightArm","Spine","Head"]:
		_upper.append(get_skeleton().find_bone(bone))

func _process_modification_with_delta(_delta: float) -> void:
	if not _ready_rig:
		return
	var rig:=get_skeleton()
	var push:=sin(push_phase*PI)
	var hips:=rig.get_bone_global_pose(_pelvis)
	hips.origin.y-=.045+.14*tuck+.13*push
	rig.set_bone_global_pose(_pelvis,hips)
	contact_error=0.
	for i in 2:
		var chain:=_chains[i]
		var here:=rig.get_bone_global_pose(chain.z).origin
		var side:=signf(rig.get_bone_global_rest(chain.z).origin.x)
		var target:=Vector3(side*.202,_ankle_rest[i],-.046)
		target.y+=catch_lift*(.15 if side>0 else .115)
		target.x+=side*.035*catch_lift
		if side<0:
			target+=Vector3(.19*sin(TAU*push_phase),-.105*push,.278*push)
		var offset:=rig.global_basis*(target-here)
		_solve_leg(rig,chain,0.,Quaternion.IDENTITY,offset)
		contact_error=maxf(contact_error,rig.get_bone_global_pose(chain.z).origin.distance_to(target))
	samples+=1
	for i in _upper.size():
		var bone:=_upper[i]
		if bone<0:
			continue
		var pose:=rig.get_bone_global_pose(bone)
		var angle:=Vector3(.09,.35 if i==2 else .62,turn*.12)
		if i<2:
			var side:=signf(rig.get_bone_global_rest(bone).origin.x)
			angle=Vector3(push*side*.25,0.,side*(.35+absf(turn)*.31+catch_lift*.38))
		pose.basis=Basis.from_euler(angle)*pose.basis
		rig.set_bone_global_pose(bone,pose)
