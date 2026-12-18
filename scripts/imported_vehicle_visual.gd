extends Node3D
## Articulates the semantic groups shipped by the motor pool GLBs.

const Cars = preload("res://scripts/road_car_catalog.gd")
const Models = {
	Cars.S6: preload("res://assets/models/nightgrid/kestrel_s6_utility/kestrel_s6_utility.glb"),
	Cars.V2: preload("res://assets/models/nightgrid/vesper_v2/vesper_v2_lod0.glb"),
	Cars.KITE: preload("res://assets/models/nightgrid/motor_pool/kite_rs.glb"),
	Cars.LX: preload("res://assets/models/nightgrid/motor_pool/regent_lx.glb"),
	Cars.TOR: preload("res://assets/models/nightgrid/motor_pool/tor_t4.glb"),
	Cars.RELAY: preload("res://assets/models/nightgrid/motor_pool/relay_c8.glb"),
}
const Rims = preload("res://assets/models/nightgrid/motor_pool/wheel_sets.glb")
const Wheel = preload("res://assets/models/nightgrid/road_cars/wheel.gltf")
const Motor = preload("res://scripts/road_car_audio.gd")
const Paint = preload("res://shaders/vehicle_paint.gdshader")
const Glass = preload("res://shaders/vehicle_glazing.gdshader")
const Beads = preload("res://assets/models/nightgrid/road_cars/rain_beads.png")

static var _finishes: Dictionary = {}
static var _wheel_mesh: Mesh
static var _styles := {}

var _id: String
var _color: Color
var _shell: Node3D
var _wheel_spins: Array[Node3D] = []
var _steering: Array[Node3D] = []
var _doors: Array[Dictionary] = []
var _headlights: Array[SpotLight3D] = []
var _rear_light: SpotLight3D
var _projectors: Array[MeshInstance3D] = []
var _guides: Array[MeshInstance3D] = []
var _tail: Array[MeshInstance3D] = []
var _reverse: Array[MeshInstance3D] = []
var _blinkers: Array[MeshInstance3D] = []
var _motor := Motor.new()
var _knuckles: Array[Node3D] = []
var _ride := PackedFloat32Array([0,0,0,0])
var _stroke := PackedFloat32Array([0,0,0,0])
var _spec: Dictionary
var _parked := false
static var _calipers: Array[Mesh] = []
var _phase := 0.0
var _night := true
var _lamp_state := -1
var _damage := Vector4.ZERO
var _indicator := 0
var _indicator_time := 0.0

func configure(id: String, color: Color) -> void:
	_id = id
	_color = color
	_spec = Cars.DATA[id]

func _ready() -> void:
	_load_finishes()
	_shell = Models[_id].instantiate() as Node3D
	_shell.name = "Coachwork"
	_shell.position.y = -0.825
	add_child(_shell)
	var parts := _shell.get_children()
	for part in parts:
		if part is MeshInstance3D:
			_finish(part)
	for station in [&"WheelFL", &"WheelFR", &"WheelRL", &"WheelRR"]:
		_mount_wheel(_shell.get_node(NodePath(station)), parts)
	for side in ["L", "R"]:
		_mount_door(side, parts)
		var beam := _spot("Headlamp" + side, 30.0, 36.0, -0.148)
		# The roadster's lamps are recessed into the bonnet. Start the
		# unshadowed road cone beyond the nose to avoid lighting the hood.
		if _id==Cars.V2:
			beam.position.z = -2.252
		beam.light_color = Color("e4eeff")
		beam.light_energy = 6.7 if _id in [Cars.S6,Cars.RELAY] else 7.6
		beam.spot_attenuation = 1.29
		beam.rotation.y = -signf(beam.position.x)*.043
		_headlights.append(beam)
		if _id == Cars.V2:
			_add_reverse_optic(_shell.get_node("Taillamp" + side))
	_rear_light = _spot("TaillampL", 5.7, 54.0, -0.30)
	_rear_light.position.x = 0.0
	_rear_light.rotation.y = PI
	_motor.motor_pitch = Cars.POOL[_id][3]
	_motor.mount(self)
	_lights(0.0, false, false)

func _load_finishes() -> void:
	if not _finishes.has("glass"):
		var glass := ShaderMaterial.new()
		glass.shader = Glass
		glass.set_shader_parameter("privacy_tint",.115)
		glass.set_shader_parameter("rain_beads", Beads)
		_finishes["glass"] = glass
		var subdued := StandardMaterial3D.new()
		subdued.albedo_color = Color("27353f")
		subdued.roughness = .32
		_finishes["off"] = subdued
		_finishes["white"] = _emissive(Color("e6f0ff"), 2.2)
		_finishes["drl"] = _emissive(Color("e3f4ff"), 2.4)
		_finishes["red"] = _emissive(Color("d7111e"), 1.45)
		_finishes["brake"] = _emissive(Color("ff201e"), 4.35)
		_finishes["amber"] = _emissive(Color("f6a13c"), 1.55)
		var amber := StandardMaterial3D.new()
		amber.albedo_color = Color("754321")
		amber.roughness = .33
		_finishes["amber_off"] = amber
	var key := _color.to_html(false)
	if not _finishes.has(key):
		var paint := ShaderMaterial.new()
		paint.shader = Paint
		paint.set_shader_parameter("enamel", _color)
		paint.set_shader_parameter("rain_beads", Beads)
		paint.set_shader_parameter("flake_content", .29 if _id == Cars.S6 else .40)
		_finishes[key] = paint

func _emissive(color: Color, power: float) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.emission_enabled = true
	result.emission = color
	result.emission_energy_multiplier = power
	return result

func _finish(part: MeshInstance3D) -> void:
	var name := str(part.name)
	for i in part.mesh.get_surface_count():
		var material := part.mesh.surface_get_material(i)
		if material == null:
			continue
		if material.resource_name in ["Paint", "VesperPetrolBlue"]:
			part.set_surface_override_material(i, _finishes[_color.to_html(false)])
			part.set_instance_shader_parameter("panel_origin_y", part.position.y)
		elif material.resource_name == "Glazing" and "Polycarbonate" not in name:
			part.set_surface_override_material(i, _finishes["glass"])
	if name.begins_with("HeadLamp"):
		if "Projector" in name or "_Guide" in name:
			_projectors.append(part)
		elif "_DRL" in name:
			_guides.append(part)
		elif "Indicator" in name:
			_blinkers.append(part)
	elif name.begins_with("TailLamp"):
		if "Guide" in name or "RedLens" in name:
			_tail.append(part)
		elif "Reverse" in name:
			_reverse.append(part)
		elif "Indicator" in name:
			_blinkers.append(part)

func _mount_wheel(anchor: Node3D, parts: Array[Node]) -> void:
	var spin := Node3D.new()
	spin.name = "WheelSpin"
	anchor.add_child(spin)
	_wheel_spins.append(spin)
	if str(anchor.name).begins_with("WheelF"):
		_steering.append(anchor)
	anchor.reparent(self,true)
	_knuckles.append(anchor)
	_ride[_knuckles.size()-1] = anchor.position.y
	if _id != Cars.V2:
		if _wheel_mesh == null:
			var source := Wheel.instantiate()
			_wheel_mesh = (source.get_node("Wheel") as MeshInstance3D).mesh
			for key in ["BrakeCaliperL","BrakeCaliperR"]:
				_calipers.append((source.get_node(key) as MeshInstance3D).mesh)
			source.free()
			var choices := Rims.instantiate()
			for style in ["Commercial","Rally"]:
				_styles[style] = (choices.get_node(style) as MeshInstance3D).mesh
			choices.free()
		var mounted := MeshInstance3D.new()
		mounted.mesh = _wheel_mesh if _id==Cars.LX else _styles["Commercial" if _id in [Cars.RELAY,Cars.S6] else "Rally"]
		var ratio := float(_spec.tire) / .359
		mounted.scale = Vector3(.89,ratio,ratio)
		var caliper := MeshInstance3D.new()
		caliper.mesh = _calipers[0 if anchor.position.x<0 else 1]
		caliper.scale = mounted.scale * (1.0 if _id==Cars.LX else .83)
		anchor.add_child(caliper)
		spin.add_child(mounted)
	else:
		for part in parts:
			if str(part.name).begins_with(str(anchor.name) + "_"):
				part.reparent(anchor if "Caliper" in str(part.name) else spin, true)

func _mount_door(side: String, parts: Array[Node]) -> void:
	var hinge := _shell.get_node("DoorHinge" + side) as Node3D
	var panel_side := "Left" if side == "L" else "Right"
	for piece in parts:
		var name := str(piece.name)
		if name.begins_with("DoorSkin" + panel_side) or name.begins_with("DoorSkin" + side) \
				or name.begins_with("DoorInnerStructuralRib" + side) or name.begins_with("DoorInteriorCard" + side) \
				or name.begins_with("DoorInteriorGrip" + side) or name.begins_with("DoorHandle" + side) \
				or name.begins_with("DoorHandlePocket" + side) or name.begins_with("DoorMirrorStalk" + panel_side) \
				or name.begins_with("DoorMirrorCap" + panel_side):
			piece.reparent(hinge, true)
	_doors.append({"hinge": hinge, "side": -1.0 if side == "L" else 1.0, "motion": 0.0,
		"target": 0.0, "hold": -1.0, "reach": 1.01 if _id == Cars.V2 else 1.44})

func _spot(socket: String, reach: float, angle: float, pitch: float) -> SpotLight3D:
	var lamp := SpotLight3D.new()
	lamp.name = socket + "Beam"
	lamp.position = _shell.get_node(socket).position
	lamp.rotation.x = pitch
	lamp.spot_range = reach
	lamp.spot_angle = angle
	lamp.light_specular = .41
	lamp.visible = false
	_shell.add_child(lamp)
	return lamp

func _add_reverse_optic(anchor: Node3D) -> void:
	var face := SurfaceTool.new()
	face.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := PackedVector3Array([Vector3(-.072,-.007,.038), Vector3(-.063,-.014,.039),
		Vector3(.063,-.014,.039), Vector3(.072,-.007,.038), Vector3(.065,.006,.039), Vector3(-.065,.006,.039)])
	for i in range(1, ring.size() - 1):
		for p in [ring[0], ring[i + 1], ring[i]]:
			face.set_normal(Vector3.BACK)
			face.add_vertex(p + Vector3.DOWN * .052)
	var optic := MeshInstance3D.new()
	optic.name = "ReverseLens"
	optic.mesh = face.commit()
	anchor.add_child(optic)
	_reverse.append(optic)

func set_lighting_hour(hour: float) -> void:
	_night = hour >= 18.75 or hour < 6.4

func update_motion(speed: float, steer: float, braking: bool, occupied: bool,
		throttle: float, wetness: float, delta: float, travel: float, loads: Vector2) -> void:
	if _parked and not occupied and absf(speed)<.01 and _doors.all(_closed) and not _motor._mixing:
		return
	if not occupied and not _parked:
		reset_suspension()
		reset_body_pose()
	_parked = not occupied and absf(speed)<.01
	_phase = fposmod(_phase + travel / float(_spec.tire), TAU)
	for wheel in _wheel_spins:
		wheel.rotation.x = -_phase
	var base := float(_spec.axles.y - _spec.axles.x)
	var angle := float(_spec.turn)*steer
	for anchor in _steering:
		anchor.rotation.y = -atan2(base*tan(angle),base-anchor.position.x*tan(angle))
	var gain := float(_spec.body.y)*.0012
	_shell.rotation.x = lerpf(_shell.rotation.x,clampf(loads.x*gain,-.035,.03),1-exp(-8*delta))
	_shell.rotation.z = lerpf(_shell.rotation.z,clampf(loads.y*gain,-.049,.049),1-exp(-7*delta))
	_motor.update(speed,steer,braking,occupied,throttle,wetness,delta)
	_lights(speed, braking, occupied)
	_indicator = (1 if steer>0 else -1) if occupied and absf(steer)>.54 and absf(speed)<12 else 0
	_indicator_time = fposmod(_indicator_time + delta, .84) if _indicator else 0.0
	for lamp in _blinkers:
		var side := -1 if "LampL" in str(lamp.name) else 1
		lamp.material_override = _finishes["amber" if side == _indicator and _indicator_time < .42 else "amber_off"]
	_move_doors(delta, absf(speed) > 2.0)

func _closed(door: Dictionary) -> bool:
	return door.target == 0.0 and door.motion == 0.0

# Reuse the four suspension hits for underbody occlusion. A stationary
# vehicle samples once after it settles or changes parking bays.
var _shade: MeshInstance3D
var _rest_at := Vector3.INF
var _rest_yaw := INF

func _ground_patch(hits: PackedVector3Array) -> void:
	if _shade != null:
		_shade.hide()
	if hits.size()!=4:
		return
	var across := (hits[1]-hits[0]+hits[3]-hits[2])*.5
	var along := (hits[2]-hits[0]+hits[3]-hits[1])*.5
	var up := along.cross(across).normalized()
	var centre := (hits[0]+hits[1]+hits[2]+hits[3])*.25
	if up.y<.97:
		return
	for point in hits:
		if absf((point-centre).dot(up))>.012:
			return
	if not _shade:
		var plane := PlaneMesh.new()
		plane.size = Vector2(_spec.body.x*1.02,_spec.body.z*.88)
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/vehicle_contact_shadow.gdshader")
		plane.material = material
		_shade = MeshInstance3D.new()
		_shade.name = "RoadContactOcclusion"
		_shade.mesh = plane
		_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_shade)
	var axis := across.normalized()
	_shade.global_transform = Transform3D(Basis(axis,up,axis.cross(up)),centre+up*.013)
	_shade.show()

func sample_suspension(rid: RID, active: bool, delta: float, _speed: float, _wet: float, grounded: bool) -> void:
	if not grounded:
		if _shade:
			_shade.hide()
		_rest_at = Vector3.INF
		reset_suspension()
		return
	if not active:
		if _rest_at.distance_squared_to(global_position)<.0001 and is_equal_approx(_rest_yaw,global_rotation.y):
			return
		_rest_at = global_position
		_rest_yaw = global_rotation.y
	else:
		_rest_at = Vector3.INF
	var hits := PackedVector3Array()
	var space := get_world_3d().direct_space_state
	for i in 4:
		var wheel := _knuckles[i]
		var foot := wheel.global_position - Vector3.UP*(float(_spec.tire)+_stroke[i])
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(foot+Vector3.UP*.19,foot-Vector3.UP*.19,1,[rid]))
		if not hit.is_empty() and hit.collider is StaticBody3D and hit.normal.y>.91:
			hits.append(hit.position)
		if active:
			var offset := clampf(float(hit.position.y)-foot.y,-.065,.018) if not hit.is_empty() else -.06
			_stroke[i] = lerpf(_stroke[i],offset,1-exp(-18*delta))
			wheel.position.y = _ride[i]+_stroke[i]
	_ground_patch(hits)

func reset_suspension() -> void:
	for i in 4:
		_stroke[i] = 0
		_knuckles[i].position.y = _ride[i]

func reset_body_pose() -> void:
	_shell.rotation = Vector3.ZERO

func _lights(speed: float, braking: bool, occupied: bool) -> void:
	var head_on := occupied and _night and _damage.x < .75
	var rear_ok := occupied and _damage.y < .75
	var reverse_on := rear_ok and speed < -.35
	var stop_on := rear_ok and braking
	var tail_on := rear_ok and _night
	var guide_ok := occupied and _damage.x < .75
	var state := int(head_on) | (int(tail_on) << 1) | (int(stop_on) << 2) | (int(reverse_on) << 3) | (int(guide_ok) << 4)
	if state == _lamp_state:
		return
	_lamp_state = state
	for lamp in _headlights:
		lamp.visible = head_on
	for part in _projectors:
		part.material_override = _finishes["white" if head_on else "off"]
	for part in _guides:
		part.material_override = _finishes["drl" if guide_ok else "off"]
	for part in _tail:
		part.material_override = _finishes["brake" if stop_on else ("red" if tail_on else "off")]
	for part in _reverse:
		part.material_override = _finishes["white" if reverse_on else "off"]
	_rear_light.visible = tail_on or stop_on or reverse_on
	_rear_light.light_color = Color("ffe3ca") if reverse_on else Color("ff3239")
	_rear_light.light_energy = 1.55 if reverse_on or stop_on else .39

func _door_nearest(point: Vector3) -> Dictionary:
	return _doors[0] if to_local(point).x < 0.0 else _doors[1]

func _door_angle(door: Dictionary, fraction: float) -> float:
	return float(door["side"]) * 1.02 * fraction

func _can_swing(door: Dictionary, ignore: RID) -> bool:
	var anchor: Node3D = door["hinge"]
	var car := get_parent() as CollisionObject3D
	var clearance := SphereShape3D.new()
	clearance.radius = .145
	var probe := PhysicsShapeQueryParameters3D.new()
	probe.shape = clearance
	probe.collision_mask = 1
	probe.exclude = [car.get_rid(), ignore] if ignore.is_valid() else [car.get_rid()]
	var space := get_world_3d().direct_space_state
	for position in [.36, .72, 1.0]:
		var basis := global_basis * Basis(Vector3.UP, _door_angle(door, position))
		probe.transform = Transform3D(Basis.IDENTITY,
			anchor.global_position + basis * Vector3(0, -.07, float(door["reach"]) * .87))
		if not space.intersect_shape(probe, 1).is_empty():
			return false
	return true

func toggle_near_door(point: Vector3, ignore: RID) -> bool:
	var door := _door_nearest(point)
	var anchor: Node3D = door["hinge"]
	if anchor.global_position.distance_to(point) > 2.50 or (float(door["target"]) < .5 and not _can_swing(door, ignore)):
		return false
	door["target"] = 1.0 - float(door["target"])
	door["hold"] = -1.0
	return true

func access_clear(point: Vector3, ignore: RID) -> bool:
	return _can_swing(_door_nearest(point),ignore)

func cycle_access_door(point: Vector3, leaving: bool, ignore: RID) -> void:
	var door := _door_nearest(point)
	if _can_swing(door, ignore):
		door["target"] = 1.0
		door["hold"] = 1.05 if leaving else 1.27

func _move_doors(delta: float, moving: bool) -> void:
	for door in _doors:
		if moving:
			door["target"] = 0.0
			door["hold"] = -1.0
		elif float(door["hold"]) >= 0.0:
			door["hold"] = float(door["hold"]) - delta
			if float(door["hold"]) <= 0.0:
				door["target"] = 0.0
		var motion := float(door["motion"])
		var next := move_toward(motion, float(door["target"]), delta * 2.0)
		if next == motion:
			continue
		var hinge: Node3D = door["hinge"]
		hinge.rotation.y = _door_angle(door, smoothstep(0.0, 1.0, next))
		door["motion"] = next
		if motion == 0.0 or next == 0.0:
			_motor.door_moved(_shell.position + hinge.position + Vector3.BACK * float(door["reach"]) * .80, next > motion)

func close_doors_immediate() -> void:
	for door in _doors:
		door["target"] = 0.0
		door["motion"] = 0.0
		door["hold"] = -1.0
		(door["hinge"] as Node3D).rotation.y = 0.0

func apply_damage(zones: Vector4) -> void:
	_damage = zones
	for part in _shell.get_children():
		if part is MeshInstance3D:
			part.set_instance_shader_parameter("impact", maxf(zones.x, zones.y) * .52)

func get_motion_state() -> Dictionary:
	return {"wheel_rotation": _phase, "steering": _steering[0].rotation.y,
		"live_beams": 2 if _headlights[0].visible else 0, "braking": bool(_lamp_state & 4)}
