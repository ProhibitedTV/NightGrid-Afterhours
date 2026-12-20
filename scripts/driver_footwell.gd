extends RefCounted
## Fit the existing Courier drive and entry clips once per seat. All distances
## are metres in car space. The imported courier looks along its local +Z.
const Cars = preload("res://scripts/road_car_catalog.gd")
# Measured cabin floor Y and forward reach to the right ankle. Shorter,
# higher seats have more upright legs than the two low sports seats.
const WELLS = {
	Cars.KITE: Vector2(-.565, .71), Cars.LX: Vector2(-.565, .72),
	Cars.S6: Vector2(-.50, .68), Cars.TOR: Vector2(-.435, .61),
	Cars.RELAY: Vector2(-.48, .55), Cars.V2: Vector2(-.425, .83),
	Cars.R9: Vector2(-.505, .855),
}

static func _track(clip: Animation, bone: String, type: int) -> int:
	return clip.find_track(NodePath("Armature/Skeleton3D:" + bone), type)

static func _basis(clip: Animation, bone: String) -> Basis:
	return Basis(clip.rotation_track_interpolate(_track(clip,bone,Animation.TYPE_ROTATION_3D),0.0))

static func _orient(source: Basis, axis: Vector3, target: Vector3) -> Basis:
	return Basis(Quaternion((source * axis).normalized(),target.normalized())) * source

static func _pose(clip: Animation, rig: Skeleton3D, side: String, well: Vector2, seat_y: float) -> Dictionary:
	var thigh := side + "UpLeg"
	var shin := side + "Leg"
	var foot := side + "Foot"
	var hips := _basis(clip,"Hips")
	var hip := clip.position_track_interpolate(_track(clip,"Hips",Animation.TYPE_POSITION_3D),0.0)
	hip += hips * rig.get_bone_rest(rig.find_bone(thigh)).origin
	var upper := rig.get_bone_rest(rig.find_bone(shin)).origin
	var lower := rig.get_bone_rest(rig.find_bone(foot)).origin
	var ankle := Vector3(.132 if side=="Left" else -.132, well.x + .144 - seat_y,
		well.y - (.055 if side=="Left" else 0.0))
	# Two-link solution with a slightly outward knee. Preserve the exact
	# thigh and shin lengths and the original hip, torso and hand animation.
	var reach := ankle - hip
	var d := clampf(reach.length(),.05,upper.length()+lower.length()-.005)
	var along := reach.normalized()
	var pole := Vector3(.12 if side=="Left" else -.12,1,0)
	var projection := (upper.length_squared()-lower.length_squared()+d*d)/(2.0*d)
	var bend := sqrt(maxf(0.0,upper.length_squared()-projection*projection))
	var knee := along * projection + pole.slide(along).normalized() * bend
	var old_upper := hips * _basis(clip,thigh)
	var old_lower := old_upper * _basis(clip,shin)
	var upper_pose := _orient(old_upper,upper,knee)
	var lower_pose := _orient(old_lower,lower,along*d-knee)
	var boot := Basis(Vector3.RIGHT,-.58) * old_lower * _basis(clip,foot)
	return {thigh:(hips.inverse()*upper_pose).get_rotation_quaternion(),
		shin:(upper_pose.inverse()*lower_pose).get_rotation_quaternion(),
		foot:(lower_pose.inverse()*boot).get_rotation_quaternion()}

static func prepare(library: AnimationLibrary, rig: Skeleton3D, model: String, seat_y: float) -> String:
	if model.is_empty():
		model = Cars.S6
	var suffix := "_%s_%d" % [model,roundi(-seat_y*1000.0)]
	if library.has_animation("drive_car"+suffix):
		return suffix
	var source := library.get_animation("drive_car")
	var poses := _pose(source,rig,"Left",WELLS[model],seat_y)
	poses.merge(_pose(source,rig,"Right",WELLS[model],seat_y))
	for action: String in ["board_car","drive_car"]:
		var original := library.get_animation(action)
		var fitted := original.duplicate(true) as Animation
		for bone: String in poses:
			var t := _track(original,bone,Animation.TYPE_ROTATION_3D)
			# The boarding clip may only have a single constant key. Sample
			# the transition explicitly so each leg clears the sill in turn.
			while fitted.track_get_key_count(t):
				fitted.track_remove_key(t,0)
			if action == "drive_car":
				fitted.rotation_track_insert_key(t,0,poses[bone])
				continue
			var start := .24 if bone.begins_with("Right") else .38
			for i in 49:
				var u := float(i)/48
				var time := u*original.length
				var rotation := original.rotation_track_interpolate(t,time)
				fitted.rotation_track_insert_key(t,time,rotation.slerp(poses[bone],smoothstep(start,start+.25,u)))
		library.add_animation(action+suffix,fitted)
	return suffix
