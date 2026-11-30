extends RefCounted
## Skippable staged commute through the actual HQ. Cuts change the camera,
## never the player's route. HQ-local coordinates shared with its floor plan.
const PARTITION_NEAR_Z = -5.95
const PARTITION_FAR_Z = -.4
const HANDOFF_FADE_SECONDS = 0.36
# Acceleration/deceleration occupy the outer fifths of each walking beat.
const GAIT_RAMP = 0.20
const GATE_TRAVEL_SECONDS = .42
const SHOTS = [
	{"duration":2.7,"from":Vector3(0,1.15,-12.32),"to":Vector3(0,1.15,-8.95),"camera":Vector3(-2.2,2.65,-12.8),"camera_end":Vector3(-1.8,2.55,-12.35),"look":Vector3(0,1.65,-9.8),"caption":"MORROW BAY / GLASSLINE / SHIFT CHANGE"},
	{"duration":2.0,"from":Vector3(0,1.15,-8.95),"to":Vector3(0,1.15,-8.95),"camera":Vector3(-1.12,2.35,-9.60),"look":Vector3(0,1.45,-8.2),"caption":"SYNAXIS OMNISYSTEMS / EMPLOYEE ACCESS"},
	{"duration":2.2,"from":Vector3(0,1.15,-8.95),"to":Vector3(0,1.15,-6.85),"camera":Vector3(1.0,2.7,-9.35),"look":Vector3(0,1.7,-7.7),"caption":"CAM 004 / EMPLOYEE INGRESS","surveillance":true,"fov":76.0},
	{"duration":1.7,"from":Vector3(0,1.15,-6.85),"to":Vector3(2.15,1.15,-6.85),"camera":Vector3(2.9,2.55,-6.55),"look":Vector3(1.0,1.5,-6.85),"caption":""},
	{"duration":4.0,"from":Vector3(2.15,1.15,-6.85),"to":Vector3(2.15,1.15,-.95),"camera":Vector3(1.08,2.65,-5.6),"camera_end":Vector3(1.08,2.65,.3),"look":Vector3(2.15,1.55,-5.75),"look_end":Vector3(2.15,1.55,.15),"caption":""},
	{"duration":3.5,"from":Vector3(2.15,1.15,-.95),"to":Vector3(2.15,1.15,3.8),"camera":Vector3(3.0,2.6,3.85),"look":Vector3(2.15,1.5,1.6),"caption":"CORPORATE IP SECURITY"},
	{"duration":1.8,"from":Vector3(2.15,1.15,3.8),"to":Vector3(4.5,1.15,3.8),"camera":Vector3(6.85,2.6,4.8),"look":Vector3(4.0,1.55,2.8),"caption":"DESK 04"},
	{"duration":.9,"from":Vector3(4.5,1.15,3.8),"to":Vector3(4.5,1.15,2.95),"camera":Vector3(3.0,2.45,3.95),"look":Vector3(4.5,1.45,1.8),"caption":""},
	{"duration":1.7,"from":Vector3(4.5,1.15,2.95),"to":Vector3(4.5,1.15,2.95),"camera":Vector3(3.0,2.45,3.95),"camera_end":Vector3(3.25,2.35,3.75),"look":Vector3(4.5,1.45,1.8),"caption":"JUST ANOTHER SHIFT"}
]
var index := 0
var elapsed := 0.0

func advance(delta: float) -> bool:
	elapsed += maxf(0.0,delta)
	while index < SHOTS.size() and elapsed >= float(SHOTS[index]["duration"]):
		elapsed -= float(SHOTS[index]["duration"])
		index += 1
	return index < SHOTS.size()

# Adjacent straight walking beats share a boundary speed; a stop or a
# direction change comes to rest before the next beat. No corner cutting.
static func _segment_velocity(shot_index: int) -> Vector3:
	if shot_index < 0 or shot_index >= SHOTS.size():
		return Vector3.ZERO
	var shot: Dictionary = SHOTS[shot_index]
	var displacement: Vector3 = shot["to"] - shot["from"]
	return displacement / float(shot["duration"])

static func _boundary_speed(a: Vector3, b: Vector3) -> float:
	if a.is_zero_approx() or b.is_zero_approx():
		return 0.0
	if a.normalized().dot(b.normalized()) < .999:
		return 0.0
	return minf(a.length(), b.length())

# Integral of smoothstep, used to keep the reported animation velocity
# equal to the derivative of the authored position, not just an estimate.
static func _ramp_area(t: float) -> float:
	return t * t * t * (1.0 - .5 * t)

# x: fraction of the exact original segment; y: instantaneous m/s.
static func walk_sample(shot_index: int, progress: float) -> Vector2:
	var velocity := _segment_velocity(shot_index)
	var mean_speed := velocity.length()
	if is_zero_approx(mean_speed):
		return Vector2.ZERO
	var t := clampf(progress, 0.0, 1.0)
	var entry := _boundary_speed(_segment_velocity(shot_index - 1), velocity)
	var exit := _boundary_speed(velocity, _segment_velocity(shot_index + 1))
	var ramp := GAIT_RAMP
	# The integrated speed over normalized time must equal mean_speed.
	var cruise := (mean_speed - .5 * ramp * (entry + exit)) / (1.0 - ramp)
	var distance: float
	var speed: float
	if t < ramp:
		var u := t / ramp
		distance = ramp * (entry * u + (cruise - entry) * _ramp_area(u))
		speed = lerpf(entry, cruise, smoothstep(0.0, 1.0, u))
	elif t > 1.0 - ramp:
		var u := (1.0 - t) / ramp
		distance = mean_speed - ramp * (exit * u + (cruise - exit) * _ramp_area(u))
		speed = lerpf(exit, cruise, smoothstep(0.0, 1.0, u))
	else:
		distance = .5 * ramp * (entry + cruise) + (t - ramp) * cruise
		speed = cruise
	return Vector2(clampf(distance / mean_speed, 0.0, 1.0), speed)

# Presentation follows the authored clock, even after a large delta or
# during a fixed-step native capture. Offboarding has its own live tween.
static func gate_fraction(shot_index: int, seconds: float) -> float:
	var t := clampf(seconds / GATE_TRAVEL_SECONDS,0.0,1.0)
	var eased := .5 - .5 * cos(PI * t)
	if shot_index == 2:
		return eased
	if shot_index == 3:
		return 1.0 - eased
	return 0.0

func sample() -> Dictionary:
	if index >= SHOTS.size():
		return {}
	var shot: Dictionary = SHOTS[index]
	var start: Vector3 = shot["from"]
	var end: Vector3 = shot["to"]
	var duration := float(shot["duration"])
	var progress := clampf(elapsed/duration,0.0,1.0)
	var camera_start: Vector3=shot["camera"]
	var camera_end: Vector3=shot.get("camera_end",camera_start)
	var look_start: Vector3=shot["look"]
	var look_end: Vector3=shot.get("look_end",look_start)
	# Keep the tracking lens synchronized with the actor on the aisle.
	# The establishing and desk dollies retain independent easing.
	var gait := walk_sample(index, progress)
	var lens_progress := smoothstep(0.0, 1.0, progress) if index in [0, SHOTS.size()-1] else progress
	if index == 4:
		lens_progress = gait.x
	var handoff := smoothstep(duration-HANDOFF_FADE_SECONDS, duration, elapsed) if index==SHOTS.size()-1 else 0.0
	return {"position":start.lerp(end,gait.x),
		"motion":(end-start).normalized()*gait.y,"camera":camera_start.lerp(camera_end,lens_progress),
		"look":look_start.lerp(look_end,lens_progress),"caption":shot["caption"],"handoff":handoff,
		"gate_open":index==2,"gate_fraction":gate_fraction(index,elapsed),"desk":index==SHOTS.size()-1,
		"surveillance":bool(shot.get("surveillance",false)), "fov":float(shot.get("fov",60.0))}
