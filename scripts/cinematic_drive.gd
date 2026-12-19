extends RefCounted
## Presentation-only. Samples the occupied body after each fixed step.
enum Shot { HERO, SIDE, REAR, PASS }
const DWELL = [4.5, 4.0, 2.6, 5.0]
const CHASE_DISTANCES = [1.45, .85, .60]
const CAMERA_RADIUS: float = 0.23
var shot := Shot.HERO
var age := 0.0
var held := false
var skip := false
var fallback := false
var chase_distance := 0
var previous: Transform3D
var latest: Transform3D
var turn_rate := 0.0
var size: Vector3
var center: Vector3
var anchor: Transform3D
var start_heading: Vector3
var pass_end: Vector3
var query := PhysicsShapeQueryParameters3D.new()

func begin(body: CollisionObject3D, hull: CollisionShape3D) -> void:
	size = (hull.shape as BoxShape3D).size
	center = hull.position
	previous = body.global_transform
	latest = previous
	start_heading = -latest.basis.z
	var sphere := SphereShape3D.new()
	sphere.radius = CAMERA_RADIUS
	query.shape = sphere
	query.exclude = [body.get_rid()]

func sample(pose: Transform3D, delta: float) -> void:
	previous = latest
	latest = pose
	turn_rate = previous.basis.z.angle_to(latest.basis.z) / maxf(delta, .001)

func next_shot(speed: float) -> Shot:
	if turn_rate > .33 and (shot != Shot.REAR or not skip):
		return Shot.REAR
	match shot:
		Shot.HERO: return Shot.SIDE
		Shot.SIDE: return Shot.REAR
		Shot.REAR:
			if speed >= 5 and speed <= 16 and turn_rate < .16:
				return Shot.PASS
	return Shot.HERO

func frame(body: CharacterBody3D, camera: Camera3D, delta: float, fraction: float) -> bool:
	var pose := previous.interpolate_with(latest, fraction)
	var pivot := pose * center
	var forward := -pose.basis.z
	var speed := body.velocity.dot(forward)
	age += delta
	var pass_ended := shot == Shot.PASS and (speed < 2 or forward.dot(start_heading) < .94
			or not held and (pivot - pass_end).dot(start_heading) >= 0 or pivot.distance_to(anchor.origin) > 32)
	var turning := turn_rate > .33 and shot != Shot.REAR and age >= 2
	var cut_due: bool = not held and (turning or age >= DWELL[shot])
	if pass_ended or skip or cut_due:
		shot = next_shot(speed)
		age = 0
		fallback = false
		chase_distance = 0
		if shot == Shot.PASS:
			start_heading = forward
			var lead := 8.2 + size.z * .5
			var crossing := pivot + forward * lead
			pass_end = crossing + forward * lead
			var position := crossing - pose.basis.x * (6 + size.z * .7) + Vector3.UP * 1.45
			anchor = Transform3D(Basis.looking_at(crossing - position), position)
	skip = false
	var base := pivot - Vector3.UP * size.y * .5
	var right := pose.basis.x
	var position: Vector3
	var target := pivot
	var lens: float
	match shot:
		Shot.HERO:
			position = base + right * size.z * .78 + forward * size.z * 1.05 + Vector3.UP * size.y * .51
			target += forward * size.z * .09
			lens = 43
		Shot.SIDE:
			position = base - right * size.z * 1.18 + forward * size.z * .19 + Vector3.UP * .44
			target += forward * size.z * .12
			lens = 40
		Shot.PASS:
			position = anchor.origin
			lens = 40
		Shot.REAR:
			position = pivot - forward * (size.z * 1.4 + clampf(speed * .09, 0, 2)) + right * size.x * .92 + Vector3.UP * 2.6
			target += forward * (size.z * .3 + clampf(speed * .12, 0, 3))
			lens = 60
	var space := body.get_world_3d().direct_space_state
	if fallback or _inside_body(position) or not _clear(space, pivot, position):
		if not fallback:
			age = 0
		fallback = true
		shot = Shot.REAR
		target = pivot + forward * size.z * .25
		lens = 68
		# Try the centerline behind the roof, then a tighter elevated chase.
		for index in range(chase_distance, CHASE_DISTANCES.size()):
			var scale_factor: float = CHASE_DISTANCES[index]
			position = pivot - forward * size.z * scale_factor + Vector3.UP * (size.y * .5 + scale_factor)
			if not _inside_body(position) and _clear(space, pivot, position):
				chase_distance = index
				break
			position = Vector3.INF
		if not position.is_finite():
			return false
	camera.global_transform = Transform3D(anchor.basis if shot == Shot.PASS else Basis.looking_at(target - position), position)
	camera.fov = lens
	return true

func _inside_body(position: Vector3) -> bool:
	var offset := (latest.affine_inverse() * position - center).abs()
	return offset.x < size.x * .5 + CAMERA_RADIUS and offset.y < size.y * .5 + CAMERA_RADIUS and offset.z < size.z * .5 + CAMERA_RADIUS

func _clear(space: PhysicsDirectSpaceState3D, start: Vector3, end: Vector3) -> bool:
	query.transform = Transform3D(Basis.IDENTITY, end)
	query.motion = Vector3.ZERO
	if not space.intersect_shape(query, 1).is_empty():
		return false
	query.transform.origin = start
	query.motion = end - start
	var travel := space.cast_motion(query)
	return travel.size() == 2 and travel[0] >= 1.0
