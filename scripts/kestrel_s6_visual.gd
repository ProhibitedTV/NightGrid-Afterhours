extends Node3D
## The original save slots keep their handling, audio and pursuit equipment.
## All body, cockpit and rolling geometry comes from the fleet S6.
const AudioMix = preload("res://scripts/audio_mix.gd")
const Crumple = preload("res://scripts/vehicle_crumple.gd")
const VehicleAudio = preload("res://scripts/kestrel_vehicle_audio.gd")
const Cars = preload("res://scripts/road_car_catalog.gd")
const Stock = preload("res://assets/models/nightgrid/motor_pool/street_s6.res")
const Passenger = preload("res://assets/models/nightgrid/motor_pool/s6_passenger.res")
const WHEEL_RADIUS = .365
const DOOR_ANGLE := 1.02
var _passenger_panel:MeshInstance3D
var _passenger_time:=0.0
var _closed_body:ArrayMesh
static var _boxes := {}
static var _materials := {}
static var _paints := {}
var _paint := Color("afc6c5")
var _police := false
var _parking_display := false
var start_parked := false
var _rest_parts := []
var _shell: MeshInstance3D
var _source: ArrayMesh
var _splitter: MeshInstance3D
var _wheel_rotors: Array[Node3D] = []
var _steering_pivots: Array[Node3D] = []
var _police_lenses: Array[MeshInstance3D] = []
var _beams: Array[SpotLight3D] = []
var _motor: AudioStreamPlayer3D
var _motor_active := false
var _motor_load := 0.0
var _signal_clock := 0.0
var _wheel_angle := 0.0
var _brake_active := false
var _reversing := false
var _speed := 0.0
var _damage := Vector4.ZERO

func configure(paint: Color, police: bool = false) -> void:
	_paint = paint
	_police = police

func configure_parking_display(paint: Color) -> void:
	configure(paint)
	_parking_display = true

func _ready() -> void:
	var data: Dictionary = Stock.get_meta(Cars.S6)
	_source = data.body
	_shell = MeshInstance3D.new()
	_shell.name = "KestrelMonocoque"
	_shell.mesh = _source
	var slot := _source.surface_find_by_name("paint")
	if not _paints.has(_paint):
		var coat := _source.surface_get_material(slot).duplicate() as ShaderMaterial
		coat.set_shader_parameter("enamel", _paint)
		coat.set_shader_parameter("has_signwriting", false)
		_paints[_paint] = coat
	_shell.set_surface_override_material(slot, _paints[_paint])
	_shell.set_instance_shader_parameter("panel_origin_y", .825)
	add_child(_shell)
	for pose: Transform3D in data.poses:
		var pivot := Node3D.new()
		var front := pose.origin.z < 0
		pivot.name = ("Steering" if front else "Rear") + ("Left" if pose.origin.x < 0 else "Right")
		pivot.position = pose.origin
		add_child(pivot)
		if front:
			_steering_pivots.append(pivot)
		var rotor := Node3D.new()
		rotor.name = "WheelSpin"
		pivot.add_child(rotor)
		_wheel_rotors.append(rotor)
		var assembly := MeshInstance3D.new()
		assembly.name = "Wheel"
		assembly.mesh = data.wheel
		assembly.basis = pose.basis
		rotor.add_child(assembly)
	# Keep the detachable physical lip separate from the deformation mesh.
	_splitter = _box(self, "FrontSplitter", Vector3(0, -.582, -2.37),
		Vector3(1.97, .075, .19), "METAL", Color("303f48"))
	if _parking_display:
		set_process(false)
		return
	for side: float in [-1,1]:
		var beam := SpotLight3D.new()
		beam.name = "LiveHeadlamp"
		beam.position = Vector3(.578 * side, -.164, -2.46)
		beam.spot_range = 23.0
		beam.spot_angle = 34.0
		beam.light_energy = .63
		beam.light_color = Color("d8eeeb")
		beam.shadow_enabled = false
		beam.visible = false
		add_child(beam)
		_beams.append(beam)
	_build_sound()
	if _police:
		_build_police_equipment()
	elif start_parked:
		preload("res://scripts/rigid_depth.gd").park(self,&"CapitalAllocationS6",_rest_parts)

func _wake_shadow_parts() -> void:
	if _rest_parts.is_empty():
		return
	var caster := get_node("DisplayDepth") as MeshInstance3D
	caster.hide()
	caster.queue_free()
	for entry in _rest_parts:
		entry[0].cast_shadow = entry[1]
	_rest_parts.clear()

func detaching_parts(previous: Vector4, zones: Vector4) -> Array[MeshInstance3D]:
	_wake_shadow_parts()
	var parts: Array[MeshInstance3D] = []
	if previous.x < .90 and zones.x >= .90:
		parts.append(_splitter)
	return parts

# The normal traffic and parking batches keep a single closed shell.
# Only the player's active fare needs a moving door.
func passenger_clear(ignore:RID)->bool:
	var pivot:Vector3=Passenger.get_meta(Cars.S6).pivot
	var car:=get_parent() as CollisionObject3D
	var sphere:=SphereShape3D.new()
	sphere.radius=.18
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=sphere
	query.collision_mask=1
	query.exclude=[car.get_rid(),ignore]
	var space:=get_world_3d().direct_space_state
	for fraction in [.25,.5,.75,1.0]:
		var direction:=Vector3.BACK.rotated(Vector3.UP,DOOR_ANGLE*fraction)
		for reach in [.62,1.3]:
			query.transform=Transform3D(Basis.IDENTITY,to_global(pivot+direction*reach))
			if not space.intersect_shape(query,1).is_empty():
				return false
	return true

func cycle_passenger_door()->void:
	_wake_shadow_parts()
	var data:Dictionary=Passenger.get_meta(Cars.S6)
	if not is_instance_valid(_passenger_panel):
		_passenger_panel=MeshInstance3D.new()
		_passenger_panel.name="PassengerDoor"
		_passenger_panel.mesh=data.door
		_passenger_panel.position=data.pivot
		_passenger_panel.set_instance_shader_parameter("panel_origin_y",.825+data.pivot.y)
		_passenger_panel.set_surface_override_material(data.door.surface_find_by_name("paint"),_paints[_paint])
		add_child(_passenger_panel)
	if _closed_body==null:
		_closed_body=_shell.mesh
		_shell.mesh=Crumple.build(Crumple.build(data.body,-1,_damage.x,.12),1,_damage.y,.12)
		_shell.set_surface_override_material(data.body.surface_find_by_name("paint"),_paints[_paint])
	_passenger_panel.show()
	_passenger_time=1.84

func _close_passenger_door()->void:
	_passenger_time=0.0
	_passenger_panel.hide()
	_shell.mesh=_closed_body
	_shell.set_surface_override_material(_source.surface_find_by_name("paint"),_paints[_paint])
	_closed_body=null

func _advance_passenger_door(delta:float)->void:
	_passenger_time=maxf(0.0,_passenger_time-delta)
	if _passenger_time<=0.0:
		_close_passenger_door()
		return
	var fraction:=minf(1.84-_passenger_time,_passenger_time)
	_passenger_panel.rotation.y=DOOR_ANGLE*smoothstep(0.0,.46,fraction)

func apply_damage(zones: Vector4) -> void:
	if _closed_body!=null:
		_close_passenger_door()
	if zones != Vector4.ZERO:
		_wake_shadow_parts()
	if zones.x != _damage.x or zones.y != _damage.y:
		var front := Crumple.build(_source, -1, zones.x, .12)
		_shell.mesh = Crumple.build(front, 1, zones.y, .12)
		_shell.set_instance_shader_parameter("impact", maxf(zones.x,zones.y))
		_splitter.visible = zones.x < .90
		for beam in _beams:
			if zones.x > .71:
				beam.hide()
	_damage = zones
	_sync_lenses()
	for rotor in _wheel_rotors:
		var hub := rotor.get_parent_node_3d()
		var left := hub.position.x < 0
		hub.rotation.z = (-1.0 if left else 1.0) * smoothstep(.45, 1.0, zones.z if left else zones.w) * .035

func _sync_lenses() -> void:
	_shell.set_instance_shader_parameter("braking", float(_brake_active))
	_shell.set_instance_shader_parameter("lamp_state", Vector3(float(_reversing), float(_damage.x <= .71), float(_damage.y <= .75)))

func update_motion(speed: float, steer: float, braking: bool,
		occupied: bool, police: bool, delta: float) -> void:
	if not _rest_parts.is_empty() and (occupied or speed != 0.0 or steer != 0.0 or braking or police):
		_wake_shadow_parts()
	if _passenger_time>0.0:
		_advance_passenger_door(delta)
	# Animation is driven by actual vehicle motion, not synthetic movement.
	var acceleration := (absf(speed) - absf(_speed)) / maxf(delta, 0.001)
	_motor_active = occupied or police
	_motor_load = move_toward(_motor_load, clampf(acceleration / 12.0, 0.0, 1.0), delta * 4.0)
	_speed = speed
	_wheel_angle = fposmod(_wheel_angle + speed * delta / WHEEL_RADIUS, TAU)
	for rotor in _wheel_rotors:
		if rotor.rotation.x != -_wheel_angle:
			rotor.rotation.x = -_wheel_angle
	var angle := clampf(steer * 0.28, -0.28, 0.28)
	for pivot in _steering_pivots:
		if pivot.rotation.y != angle:
			pivot.rotation.y = angle
	var reversing := speed < -.4
	if braking != _brake_active or reversing != _reversing:
		_brake_active = braking
		_reversing = reversing
		_sync_lenses()
	for beam in _beams:
		# Keep unshadowed headlamps bounded to occupied and pursuing cars,
		# not the whole parked fleet.
		var lit := (occupied or police) and _damage.x <= 0.71
		if beam.visible != lit:
			beam.visible = lit
	if _police:
		_signal_clock = fposmod(_signal_clock + delta * 3.8, 2.0)
		var blue_on := _signal_clock < 1.0
		for idx in range(_police_lenses.size()):
			var is_blue := idx % 2 == 0
			_police_lenses[idx].material_override = _mat("LED",
				Color("438fff") if police and is_blue and blue_on else
				Color("ff4768") if police and (not is_blue) and (not blue_on) else Color("293c55"))

func _process(delta: float) -> void:
	if _motor == null:
		return
	var target := -80.0
	if _motor_active:
		if not _motor.playing:
			_motor.play()
		target = lerpf(-35.0, -17.0, clampf(absf(_speed) / 32.0, 0.0, 1.0))
		target += _motor_load * 5.0
	_motor.volume_db = move_toward(_motor.volume_db, target, delta * 120.0)
	_motor.pitch_scale = lerpf(_motor.pitch_scale,
		clampf(0.82 + absf(_speed) * 0.016 + _motor_load * 0.11, 0.82, 1.49),
		1.0 - exp(-8.0 * delta))
	if not _motor_active and _motor.volume_db < -75.0:
		_motor.stop()

func get_visual_stats() -> Dictionary:
	return {"wheels":_wheel_rotors.size(), "body_panels":_source.get_surface_count(),
		"hero_components":find_children("*","MeshInstance3D",true,false).size()}

func get_motion_state() -> Dictionary:
	return {
		"wheel_rotation": _wheel_angle,
		"steering": _steering_pivots[0].rotation.y if not _steering_pivots.is_empty() else 0.0,
		"braking": _brake_active, "speed": _speed,
		"live_beams": _active_light_count()
	}

func _active_light_count() -> int:
	var count := 0
	for beam in _beams:
		if beam.visible:
			count += 1
	return count

func _mat(kind: String, tint: Color) -> StandardMaterial3D:
	var key := kind + tint.to_html()
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		if kind == "LED":
			material.emission_enabled = true
			material.emission = tint
			material.emission_energy_multiplier = 1.8
		else:
			material.metallic = .65
			material.roughness = .39
		_materials[key] = material
	return _materials[key]

func _box(parent: Node3D, label: String, at: Vector3, size_m: Vector3, kind: String, tint: Color) -> MeshInstance3D:
	if not _boxes.has(size_m):
		var shape := BoxMesh.new()
		shape.size = size_m
		_boxes[size_m] = shape
	var mount := MeshInstance3D.new()
	mount.name = label
	mount.mesh = _boxes[size_m]
	mount.position = at
	mount.material_override = _mat(kind, tint)
	parent.add_child(mount)
	return mount

func _build_sound() -> void:
	_motor = AudioStreamPlayer3D.new()
	_motor.name = "OriginalElectricDrivetrain"
	AudioMix.ensure()
	_motor.bus = AudioMix.EFFECTS
	_motor.stream = VehicleAudio.sound()
	_motor.volume_db = -80.0
	_motor.max_distance = 32.0
	add_child(_motor)

func _build_police_equipment() -> void:
	_box(self, "PursuitRoofBase", Vector3(0.0, .822, -0.20),
		Vector3(0.88, 0.11, 0.35), "METAL", Color("243544"))
	for side in [-1.0, 1.0]:
		var source := Color("4d9cff") if side < 0.0 else Color("ff4968")
		_police_lenses.append(_box(self, "PursuitLightEmitter",
			Vector3(side * 0.27, .920, -0.20),
			Vector3(0.35, 0.12, 0.28), "LED", source))
	for side in [-1.0, 1.0]:
		_box(self, "PushbarPost", Vector3(side * 0.69, -.265, -2.48),
			Vector3(0.11, 0.38, 0.18), "METAL", Color("555e66"))
	_box(self, "ReinforcedPushbar", Vector3(0.0, -.145, -2.56),
		Vector3(1.61, 0.11, 0.15), "METAL", Color("747d84"))
