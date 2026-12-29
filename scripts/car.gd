extends CharacterBody3D
## Arcade driving with separate policy-inspired police road controller.
const PoliceDrive = preload("res://scripts/police_drive.gd")
const Foley = preload("res://scripts/city_foley.gd")
const Mix = preload("res://scripts/audio_mix.gd")
const RoadCars = preload("res://scripts/road_car_catalog.gd")
const CrashFX = preload("res://scripts/vehicle_crash_fx.gd")

## One notification per damage event, independent of effects volume.
signal hard_impact

const MAX_SPEED = 36.0
const MAX_REVERSE = 14.0
const ACCEL = 23.0
const BRAKE = 35.0
const COAST = 9.0
const TURN_RATE = 1.7
const GRAVITY = 24.0

# Enabled explicitly by the regular campaign roster. Unregistered cars,
# police, ambient traffic and the Assembly exchange keep their own rules.
var ev_miles := 0
var charge := 1.0

var occupied := false
const DriverProgress = preload("res://scripts/progression_ledger.gd")
var driver_profile: DriverProgress
const BarState = preload("res://scripts/bar_state.gd")
var bar_state: BarState
var is_police := false
var police_target: Node3D # legacy fixture compatibility; dispatch uses observed positions
var police_destination := Vector3.INF
var routine_route: Array[Vector3] = []
var routine_index := 0
var response_level := 1
var police_priority := false
var civic_service_hold := false
var police_night := false
var police_signals: Node
var drive_policy = PoliceDrive.new()
var _siren: AudioStreamPlayer3D
var speed := 0.0
var condition := 100.0
var model_id := ""
var driver_station: Node3D
var specification: Dictionary = {}
var damage_zones := Vector4.ZERO
var road_wetness := 0.0
var _impact_cooldown := 0.0
var _impact_audio: AudioStreamPlayer3D
var _hard_impact_sound: AudioStreamWAV
var _carton_impact_sound: AudioStreamWAV
@onready var hero_visual: Node3D = get_node_or_null("RoadCarVisual") if not model_id.is_empty() else get_node_or_null("KestrelS6HeroVisual")

func configure_road_car(id: String) -> void:
	model_id = id
	specification = RoadCars.DATA[id]

func display_name() -> String:
	return str(specification.get("name", "Kestrel S6"))

func driving_seat() -> Vector3:
	# The seat offset is the animated rider's root, not the hip bone.
	# The compact sports seats must also clear the courier's weighted
	# pelvis at the bottom of the seat, including the cockpit R9 variant.
	if model_id == RoadCars.V2:
		return Vector3(-.4,-.906,.15)
	if driver_station != null and model_id == RoadCars.R9:
		return Vector3(-.41,-1.066,-.10)
	return specification.get("seat", RoadCars.DATA[RoadCars.S6].seat)

func toggle_near_door(point: Vector3, ignore: RID = RID()) -> bool:
	return not model_id.is_empty() and not occupied and absf(speed) < 0.35 \
		and hero_visual.call("toggle_near_door", point, ignore)

func play_access_door(point: Vector3, leaving: bool, ignore: RID) -> void:
	if not model_id.is_empty():
		hero_visual.call("cycle_access_door", point, leaving, ignore)

func _ready() -> void:
	floor_snap_length = 0.5
	if is_police:
		_siren = AudioStreamPlayer3D.new()
		_siren.name = "ResponseWarning"
		_siren.bus = Mix.EFFECTS
		_siren.stream = Foley.sound("RESPONSE_WARNING")
		_siren.volume_db = -14.0
		_siren.unit_size = 8.0
		_siren.max_distance = 60.0
		add_child(_siren)
	else:
		_hard_impact_sound = Foley.sound("VEHICLE_IMPACT")
		_carton_impact_sound = Foley.sound("CARTON_IMPACT")
		_impact_audio = AudioStreamPlayer3D.new()
		_impact_audio.name = "VehicleImpact"
		_impact_audio.bus = Mix.EFFECTS
		_impact_audio.max_distance = 38.0
		add_child(_impact_audio)

func _physics_process(delta: float) -> void:
	_impact_cooldown = maxf(0.0, _impact_cooldown - delta)
	var speed_before := speed
	var yaw_before := rotation.y
	var visual_steer := 0.0
	var throttle := 0.0
	var braking := false
	if is_police and (condition <= 18.0 or civic_service_hold):
		speed = move_toward(speed, 0.0, BRAKE * delta)
		braking = true
	elif is_police:
		var responding := police_destination.is_finite()
		var goal := police_destination
		if not responding and not routine_route.is_empty():
			goal = routine_route[routine_index]
			if drive_policy.arrived(Vector2(global_position.x, global_position.z), Vector2(goal.x, goal.z)) or global_position.distance_to(goal) < 1.5:
				routine_index = (routine_index + 1) % routine_route.size()
				goal = routine_route[routine_index]
		if not goal.is_finite():
			goal = global_position
		var at := Vector2(global_position.x, global_position.z)
		var point: Vector2 = drive_policy.next_point(at, Vector2(goal.x, goal.z))
		var toward := Vector3(point.x - at.x, 0, point.y - at.y)
		var turn_error := 0.0
		if toward.length_squared() > 0.5:
			var target_yaw := atan2(-toward.x, -toward.z)
			turn_error = wrapf(target_yaw - rotation.y, -PI, PI)
			visual_steer = clampf(turn_error, -1.0, 1.0)
			rotation.y = lerp_angle(rotation.y, target_yaw, minf(delta * 2.3, 1.0))
		var signal_cap := PoliceDrive.RESPONSE_SPEED
		if is_instance_valid(police_signals):
			var heading := -global_basis.z
			signal_cap = float(police_signals.call("approach_speed_cap", global_position, heading, signal_cap))
		var clear: float = drive_policy.clearance(self, delta)
		var target_speed: float = PoliceDrive.safe_speed(responding and police_priority, toward.length(), turn_error, clear, signal_cap, police_night)
		braking = speed > target_speed + 0.1
		speed = move_toward(speed, target_speed, (BRAKE if braking else 8.0) * delta)
	elif occupied and ev_miles>0 and charge<=0.:
		braking=Input.is_action_pressed("drive_brake")
		speed=move_toward(speed,0.,(BRAKE*2. if braking else COAST)*delta)
	elif occupied and condition <= 18.0:
		# A wreck stays physical, can coast to a stop and be exited/repaired,
		# but no power or reverse drive is available.
		speed = move_toward(speed, 0.0, BRAKE * delta)
		braking = true
	elif occupied:
		throttle = Input.get_action_strength("drive_accelerate") - Input.get_action_strength("drive_reverse")
		var steering := Input.get_axis("move_left", "move_right")
		if bar_state != null and bar_state.points > 0:
			steering = bar_state.steering(steering)
		visual_steer = steering
		braking = Input.is_action_pressed("drive_brake") or (throttle < 0.0 and speed > 0.25)
		if driver_station != null:
			braking = Input.is_action_pressed("drive_brake") or throttle * speed < -.06
			visual_steer = _drive_loaner(throttle,steering,delta)
		elif specification.is_empty():
			_drive_legacy(throttle, steering, delta)
		else:
			_drive_road_car(throttle, steering, delta)
	else:
		speed = move_toward(speed, 0.0, COAST * delta)
	var forward := -global_transform.basis.z
	velocity.x = forward.x * speed
	velocity.z = forward.z * speed
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = -0.1
	var incoming := Vector3(velocity.x, 0.0, velocity.z)
	var before_slide := global_position
	move_and_slide()
	# Use this tick's real longitudinal movement for road-car wheel roll.
	# Wall clipping, glancing contact, and momentum loss must not fake travel.
	var rolling_distance := (global_position - before_slide).dot(forward)
	if occupied and ev_miles>0 and is_on_floor() and absf(speed)>.001:
		# Measure this slide only. Entry, restore, garage recovery and test
		# placement happen outside the slide and cannot consume energy.
		var metres:=minf(absf(rolling_distance),absf(speed)*delta)
		charge=maxf(0.,charge-metres/(float(ev_miles)*RoadCars.METRES_PER_MILE))
	braking = _resolve_contacts(incoming) or braking
	var warning := is_police and condition > 18.0 and police_destination.is_finite() and police_priority
	if is_instance_valid(_siren):
		if warning and not _siren.playing:
			_siren.play()
		elif not warning and _siren.playing:
			_siren.stop()
	if hero_visual != null:
		if specification.is_empty():
			hero_visual.call("update_motion", speed, visual_steer, braking, occupied, warning, delta)
		else:
			# Cosmetic loads only: use measured travel and heading change; never
			# tilt the CharacterBody3D or alter its collider/steering policy.
			var loads := Vector2.ZERO
			if occupied and is_on_floor() and delta > 0.0:
				var measured_speed := rolling_distance / delta
				loads.x = (measured_speed - speed_before) / delta
				loads.y = -angle_difference(yaw_before, rotation.y) / delta * measured_speed
			hero_visual.call("update_motion", speed, visual_steer, braking, occupied, throttle, road_wetness, delta, rolling_distance, loads)
			if driver_station != null:
				driver_station.call("tick",speed,braking,occupied,hero_visual.get("_night"),road_wetness,delta)
			hero_visual.call("sample_suspension", get_rid(), occupied and is_on_floor(), delta,
				rolling_distance / delta if delta > 0.0 else 0.0, road_wetness, is_on_floor())

# The city fleet and Assembly use a single-track steering model. Inputs are rack
# requests, not heading deltas. Lateral force and braking share a grip limit.
var _rack := 0.0
var _yaw_rate := 0.0

func _drive_loaner(throttle: float, steering: float, delta: float) -> float:
	var v := absf(speed)
	var integrity := smoothstep(18, 100, condition)
	var limit := float(specification.top) * lerpf(.5, 1, integrity)
	var wet := clampf(road_wetness,0,1)
	var grip := float(specification.grip) * (1.0 - wet * (.17 if model_id == RoadCars.S6 else .27))
	var brake := float(specification.brake) * (1.0 - wet * .24)
	var slowing := throttle*speed < -.06
	var handbrake := Input.is_action_pressed("drive_brake")
	var acceleration := float(specification.accel)
	var top_fraction := v / limit
	var drive := minf(acceleration,grip)*integrity
	if handbrake or slowing:
		speed = move_toward(speed,0.0,brake*(1.0 if handbrake else absf(throttle))*delta)
	elif absf(throttle) > .01:
		# Lower gears are traction limited. Above base speed power and drag
		# progressively dominate, even while the pedal stays down.
		var taper := maxf(.12,1.0-pow(top_fraction,2.4))
		var power := drive*minf(1.0,limit*.42/maxf(v,1.0))*taper
		if throttle<0:
			power = minf(3.25,drive)
		var goal := limit if throttle>0 else -7.5
		speed = move_toward(speed,goal,power*absf(throttle)*delta)
	else:
		speed = move_toward(speed,0.0,(.67+v*v*.00083)*delta)
	var axles: Vector2 = specification.axles
	var wheelbase := axles.y-axles.x
	var lock := .37 if model_id == RoadCars.R9 else float(specification.turn)
	var rate := 4.6*2.6/wheelbase
	var pull := clampf(damage_zones.z-damage_zones.w,-.65,.65)*.13
	_rack = move_toward(_rack,clampf(steering+pull,-1,1),delta*rate*(1.45 if absf(steering)<absf(_rack) else 1.0))
	var available := grip*(.59 if handbrake else (.75 if slowing else 1.0))
	var angle := _rack*minf(lock,atan(available*wheelbase/maxf(speed*speed,1.0)))
	var target := speed*tan(angle)/wheelbase
	_yaw_rate = lerpf(_yaw_rate,target,1-exp(-delta*15.0*1450.0/float(specification.mass)))
	if absf(speed)<.04:
		_yaw_rate = 0
	rotation.y -= _yaw_rate*delta
	return angle/lock

func _drive_legacy(throttle: float, steering: float, delta: float) -> void:
	if throttle > 0.0:
		speed = move_toward(speed, MAX_SPEED * lerpf(0.55, 1.0, condition / 100.0), ACCEL * delta)
	elif throttle < 0.0:
		speed = move_toward(speed, -MAX_REVERSE, BRAKE * delta)
	else:
		speed = move_toward(speed, 0.0, COAST * delta)
	if Input.is_action_pressed("drive_brake"):
		speed = move_toward(speed, 0.0, BRAKE * 2.0 * delta)
	if absf(speed) > 0.5:
		var pull := clampf(damage_zones.z - damage_zones.w, -0.65, 0.65) * 0.13
		rotation.y -= (steering + pull) * TURN_RATE * clampf(absf(speed) / 14.0, 0.15, 1.0) * signf(speed) * delta

func _drive_road_car(throttle: float, steer: float, delta: float) -> void:
	var top := float(specification["top"])
	var tyre_grip := 1.0 - road_wetness * 0.23
	var engine := smoothstep(18.0, 100.0, condition)
	var moving := absf(speed)
	var braking := float(specification["brake"]) * tyre_grip
	if Input.is_action_pressed("drive_brake"):
		speed = move_toward(speed, 0.0, braking * 1.22 * delta)
	elif throttle < -0.01:
		var target := 0.0 if speed > 0.18 else -8.0 * engine
		speed = move_toward(speed, target, braking * -throttle * delta)
	elif throttle > 0.01 and engine > 0.0:
		var launch_grip := lerpf(tyre_grip, 1.0, smoothstep(0.0, 23.0, moving))
		var power_band := lerpf(1.0, 0.38, pow(clampf(moving / top, 0.0, 1.0), 1.58))
		var acceleration := float(specification["accel"]) * power_band * launch_grip * engine
		speed = move_toward(speed, top * lerpf(0.42, 1.0, engine), acceleration * throttle * delta)
	else:
		speed = move_toward(speed, 0.0, (1.65 + moving * 0.035) * delta)
	if moving > 0.45:
		var low_speed := smoothstep(0.28, 12.0, moving)
		var fast_speed := lerpf(1.0, 0.27, smoothstep(17.0, top, moving))
		var pull := clampf(damage_zones.z - damage_zones.w, -0.65, 0.65) * 0.13
		var response := float(specification["turn"]) * float(specification["grip"]) / 11.5
		rotation.y -= (steer + pull) * response * low_speed * fast_speed * tyre_grip * signf(speed) * delta

func _resolve_contacts(incoming: Vector3) -> bool:
	var entry_speed := incoming.length()
	if entry_speed < 0.1:
		return false
	var retained := 1.0
	var hard_closing := 0.0
	var light_closing := 0.0
	var impact_at := Vector3.ZERO
	var impacted_vehicle: CharacterBody3D
	for i in get_slide_collision_count():
		var contact := get_slide_collision(i)
		var normal := contact.get_normal()
		if absf(normal.y) >= 0.50:
			continue
		normal = Vector3(normal.x, 0.0, normal.z).normalized()
		var closing := -(incoming - contact.get_collider_velocity()).dot(normal)
		if closing <= 0.2:
			continue
		var obstacle := contact.get_collider()
		if obstacle != null and obstacle.has_method("knock_loose"):
			if obstacle.call("knock_loose", closing, -normal, contact.get_position()):
				light_closing = maxf(light_closing, closing)
				retained = minf(retained, 0.90)
				continue
		if obstacle != null and obstacle.has_method("receive_fixture_impact"):
			obstacle.call("receive_fixture_impact",closing,-normal,contact.get_position())
		# A glancing scrape sheds only its into-wall component. A direct
		# strike loses forward momentum even during the damage cooldown.
		var incidence := clampf(-incoming.dot(normal) / entry_speed, 0.0, 1.0)
		retained = minf(retained, sqrt(1.0 - incidence * incidence))
		if closing > hard_closing:
			hard_closing = closing
			impact_at = to_local(contact.get_position())
			impacted_vehicle = obstacle as CharacterBody3D
	speed *= retained
	if not is_police:
		if hard_closing >= 5.0 and _impact_cooldown <= 0.0:
			var crush := 1.0 if specification.is_empty() else sqrt(1740.0 / float(specification["mass"]))
			var damage_limit := 20.0 if specification.is_empty() else 25.0
			_take_collision_wear(clampf((hard_closing - 4.0) * 0.62 * crush, 1.0, damage_limit))
			_record_body_impact(impact_at, hard_closing)
			CrashFX.burst(self, to_global(impact_at), incoming, hard_closing)
			_impact_cooldown = 0.65
			if occupied:
				hard_impact.emit()
			_play_impact(_hard_impact_sound, hard_closing, 30.0)
			if impacted_vehicle != null and impacted_vehicle.has_method("receive_vehicle_impact"):
				impacted_vehicle.call("receive_vehicle_impact", to_global(impact_at), incoming.normalized(),
					hard_closing, float(specification.get("mass", 1740.0)))
		elif light_closing > 0.0 and not _impact_audio.playing:
			_play_impact(_carton_impact_sound, light_closing, 18.0)
	return retained < 0.75

func _play_impact(stream: AudioStreamWAV, closing_speed: float, full_scale: float) -> void:
	_impact_audio.stream = stream
	_impact_audio.volume_db = lerpf(-22.0, -5.0, clampf(closing_speed / full_scale, 0.0, 1.0))
	_impact_audio.play()

# Only occupied collision wear benefits from driving experience.
# Leave impulse, contact deformation and other damage sources unchanged.
func _take_collision_wear(amount: float) -> void:
	if occupied and not is_police and driver_profile != null:
		amount *= 1.0 - .05 * driver_profile.driving_rank()
	take_arcade_damage(amount)

func take_arcade_damage(amount: float) -> void:
	if not is_finite(amount):
		return
	condition = maxf(18.0, condition - maxf(amount, 0.0))
	CrashFX.sync_smoke(self, condition, damage_zones)

func _record_body_impact(point: Vector3, closing: float) -> void:
	var bounds: Vector3 = specification.get("body", Vector3(2.35, 1.65, 4.7))
	var fore_aft := absf(point.z) / (bounds.z * 0.5)
	var crosswise := absf(point.x) / (bounds.x * 0.5)
	var zone := 0 if point.z < 0.0 else 1
	if crosswise > fore_aft + 0.17:
		zone = 2 if point.x < 0.0 else 3
	var previous := damage_zones
	damage_zones[zone] = minf(1.0, damage_zones[zone] + clampf((closing - 4.0) / 33.0, 0.04, 0.95))
	if is_instance_valid(hero_visual):
		# Detachment is a live impact event; loading damage never spawns debris.
		if hero_visual.has_method("detaching_parts"):
			for part in hero_visual.call("detaching_parts", previous, damage_zones):
				CrashFX.detach_panel(self, part, closing)
		hero_visual.call("apply_damage", damage_zones)
	CrashFX.sync_smoke(self, condition, damage_zones)

func receive_vehicle_impact(world_contact: Vector3, direction: Vector3, closing: float, striking_mass: float) -> void:
	if closing < 6.0 or _impact_cooldown > 0.0 or not is_finite(closing) or not is_finite(striking_mass) or striking_mass <= 0.0 or not direction.is_finite() or not world_contact.is_finite():
		return
	var mass_share := striking_mass / (float(specification.get("mass", 1740.0)) + striking_mass)
	var push := clampf(direction.dot(-global_basis.z) * closing * mass_share * 0.52, -6.0, 9.0)
	speed += push
	var severity := closing * lerpf(0.44, 1.0, mass_share)
	_take_collision_wear(clampf((severity - 4.0) * 0.62, 1.0, 20.0))
	_record_body_impact(to_local(world_contact), severity)
	CrashFX.burst(self, world_contact, -direction, severity)
	_impact_cooldown = 0.65

func restore_damage(saved: Variant) -> void:
	CrashFX.clear_debris(self)
	_impact_cooldown = 0.0
	damage_zones = Vector4.ZERO
	if saved is Array and saved.size() == 4:
		for index in 4:
			var channel: Variant = saved[index]
			if (channel is float or channel is int) and is_finite(float(channel)):
				damage_zones[index] = clampf(float(channel), 0.0, 1.0)
	if is_instance_valid(hero_visual):
		hero_visual.call("apply_damage", damage_zones)
	if not model_id.is_empty():
		hero_visual.call("close_doors_immediate")
		hero_visual.call("reset_body_pose")
		hero_visual.call("reset_suspension")
		if hero_visual.has_method("reset_instrument_cluster"):
			hero_visual.call("reset_instrument_cluster")
		_rack = 0.0
		_yaw_rate = 0.0
	CrashFX.sync_smoke(self, condition, damage_zones)

func repair() -> void:
	condition = 100.0
	restore_damage([])

func speed_kph() -> int:
	return roundi(absf(speed) * 3.6)
