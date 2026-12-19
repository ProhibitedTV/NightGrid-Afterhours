extends Node3D
const AudioMix = preload("res://scripts/audio_mix.gd")
const Crumple = preload("res://scripts/vehicle_crumple.gd")
## KESTREL S6 — an original player-drivable, four-seat EV hero body.
## Authored rear coachwork shares one imported mesh set across the fleet.
## The parent CharacterBody3D owns all real movement, collision and saves.
const Materials = preload("res://scripts/material_library.gd")
const VehicleAudio = preload("res://scripts/kestrel_vehicle_audio.gd")
const RearAssembly = preload("res://assets/models/nightgrid/kestrel_s6_rear/rear_lod0.gltf")
const CoachworkNormal = preload("res://assets/models/nightgrid/kestrel_s6_front/crimson_micro_normal.png")
const BODY_LENGTH = 4.65
const WHEEL_RADIUS = 0.41
const BODY_COLOR = Color("afc6c5")
const STEEL = Color("b2b6b0")
const WINDOW_TINT = Color(0.27, 0.43, 0.49, 0.72)
const GLASS_DARK = Color(0.16, 0.28, 0.35, 0.68)
const AMBER = Color("efb778")
const CYAN = Color("65dacd")

var _paint := Color("6e9ea9")
var _police := false
var _built := false
var _parking_display:=false
var _rest_parts := []
# The live fleet and parcel displays share three rigid layouts. Keep the
# standalone rig and Tideway reference path available for geometry checks.
var batch_trim := false
var start_parked := false
static var _rigid_meshes := {}
var _rigid_groups := {}
var _materials: Dictionary = {}
var _wheel_rotors: Array[Node3D] = []
var _steering_pivots: Array[Node3D] = []
var _brake_lenses: Array[MeshInstance3D] = []
var _reverse_lenses: Array[MeshInstance3D] = []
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
var _crash_front: Dictionary = {}
var _crash_rear: Dictionary = {}
var _crash_mounts: Dictionary = {}
var _crash_lenses: Dictionary = {}
# Identical opaque parts can be instanced together by Forward+. Keep every
# transform, material override, damage owner and articulated node separate.
const CACHE_LIMIT = 128
static var _boxes: Dictionary = {}
static var _cylinders: Dictionary = {}
static var _trim: Dictionary = {}
var _reuse := "--tideway-pilot" in OS.get_cmdline_user_args() and not "--tideway-reference" in OS.get_cmdline_user_args()
static var _front_shell: ArrayMesh
static var _brake_material: StandardMaterial3D
static var _reverse_material: StandardMaterial3D
var _visual_stats := {
	"wheels": 0, "cabins": 0, "transparent_glass": 0,
	"seats": 0, "headlamps": 0, "brake_lamps": 0,
	"door_reveals": 0, "body_panels": 0, "hero_components": 0
}

func configure(paint: Color, police: bool = false) -> void:
	assert(not _built)
	_paint = paint
	_police = police

func configure_parking_display(paint:Color) -> void:
	configure(paint,false)
	_parking_display=true
	_reuse=true

func _ready() -> void:
	if _built:
		return
	_built = true
	_build_body()
	_build_cabin()
	_build_road_gear()
	_build_lights()
	_build_interior()
	if batch_trim:
		_flush_trim()
	if _parking_display:
		for beam in _beams:
			beam.hide()
		set_process(false)
		set_physics_process(false)
		return
	_build_sound()
	if _police:
		_build_police_equipment()
	_cache_crash_parts()
	if start_parked and batch_trim and not _police:
		# Only the factory pose can reuse the existing fixed exhibit.
		# Once articulated or damaged this car stays on the live path.
		preload("res://scripts/rigid_depth.gd").park(self,&"CapitalAllocationS6",_rest_parts)

func _wake_shadow_parts() -> void:
	if _rest_parts.is_empty():
		return
	var caster := get_node("DisplayDepth") as MeshInstance3D
	caster.hide()
	caster.queue_free()
	for entry in _rest_parts:
		var part: MeshInstance3D = entry[0]
		part.cast_shadow = entry[1]
		part.show()
	_rest_parts.clear()

func _cache_crash_parts() -> void:
	var shell := get_node("KestrelMonocoque") as MeshInstance3D
	_crash_front[shell] = shell.mesh
	var rear := get_node("RearAssembly")
	for label in ["RearHatchSolid", "HatchFrame", "RearLowerTrim", "LampHousingL", "LampHousingR", "BrakeLensL", "BrakeLensR", "ReverseLensL", "ReverseLensR"]:
		var part := rear.get_node(label) as MeshInstance3D
		_crash_rear[part] = part.mesh
	# Direct front hardware uses local mount coordinates, not new collision.
	for child in get_children():
		if child is MeshInstance3D and child.position.z < -1.80:
			_crash_mounts[child] = child.position
			var mat := child.material_override as StandardMaterial3D
			if mat != null and mat.emission_enabled:
				_crash_lenses[child] = mat
	for beam in _beams:
		_crash_mounts[beam] = beam.position

func _deform_end(parts: Dictionary, end_sign: float, amount: float) -> void:
	for part in parts:
		var source: ArrayMesh = parts[part]
		var overrides: Array[Material] = []
		for index in source.get_surface_count():
			overrides.append(part.get_surface_override_material(index))
		part.mesh = Crumple.build(source, end_sign, amount)
		for index in overrides.size():
			part.set_surface_override_material(index, overrides[index])

func detaching_parts(previous: Vector4, zones: Vector4) -> Array[MeshInstance3D]:
	_wake_shadow_parts()
	var parts: Array[MeshInstance3D] = []
	if previous.x < .90 and zones.x >= .90:
		parts.append(get_node("FrontSplitter") as MeshInstance3D)
	return parts

func apply_damage(zones: Vector4) -> void:
	if zones != Vector4.ZERO:
		_wake_shadow_parts()
	if not is_equal_approx(zones.x, _damage.x):
		_deform_end(_crash_front, -1.0, zones.x)
		for part in _crash_mounts:
			var at: Vector3 = _crash_mounts[part]
			part.position = at + Crumple.vertex_delta(at, -1.0, zones.x)
		for lens in _crash_lenses:
			lens.material_override = _mat("RUBBER", Color("26272a")) if zones.x > 0.71 else _crash_lenses[lens]
	if not is_equal_approx(zones.y, _damage.y):
		_deform_end(_crash_rear, 1.0, zones.y)
	_damage = zones
	get_node("FrontSplitter").visible = zones.x < .90
	for label in ["SteeringLeft", "RearLeft", "SteeringRight", "RearRight"]:
		var hub := get_node(label) as Node3D
		var left: bool = label.ends_with("Left")
		var wear := zones.z if left else zones.w
		hub.rotation.z = (-1.0 if left else 1.0) * smoothstep(.45, 1.0, wear) * .035
	if zones.x > 0.71:
		for beam in _beams:
			beam.hide()
	# Refresh lamp state immediately after repair or restore.
	for lens in _brake_lenses:
		lens.material_override = _mat("RUBBER", Color("26272a")) if zones.y > 0.75 else (_brake_material if _brake_active else null)
	for lens in _reverse_lenses:
		lens.material_override = _mat("RUBBER", Color("26272a")) if zones.y > 0.75 else (_reverse_material if _reversing else null)

func update_motion(speed: float, steer: float, braking: bool,
		occupied: bool, police: bool, delta: float) -> void:
	if not _rest_parts.is_empty() and (occupied or speed != 0.0 or steer != 0.0 or braking or police):
		_wake_shadow_parts()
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
	if braking != _brake_active:
		_brake_active = braking
		for lens in _brake_lenses:
			lens.material_override = _mat("RUBBER", Color("26272a")) if _damage.y > 0.75 else (_brake_material if braking else null)
	var reversing := speed < -0.4
	if reversing != _reversing:
		_reversing = reversing
		for lens in _reverse_lenses:
			lens.material_override = _mat("RUBBER", Color("26272a")) if _damage.y > 0.75 else (_reverse_material if reversing else null)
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
	return _visual_stats.duplicate()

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
	var key := kind + "/" + tint.to_html(true)
	if _materials.has(key):
		return _materials[key]
	# Only the fixed trim palette. Exclude car paint, glass and active lamps.
	var share := _reuse and kind in ["SEAT","RUBBER"]
	if share and _trim.has(key) and _trim[key].albedo_color == tint:
		_materials[key] = _trim[key]
		return _materials[key]
	var material: StandardMaterial3D
	if kind == "METAL" or kind == "ASPHALT" or kind == "CONCRETE":
		material = Materials.surface(kind, tint)
	else:
		material = StandardMaterial3D.new()
		material.albedo_color = tint
		match kind:
			"PAINT":
				material.metallic = 0.28
				material.roughness = 0.32
				material.clearcoat_enabled = true
				material.clearcoat = 0.38
				material.clearcoat_roughness = 0.23
			"REAR_PAINT":
				material.metallic = 0.43
				material.roughness = 0.235
				material.normal_enabled = true
				material.normal_texture = CoachworkNormal
				material.normal_scale = 0.10
				material.clearcoat_enabled = true
				material.clearcoat = 0.84
				material.clearcoat_roughness = 0.12
			"RUBBER":
				material.roughness = 0.94
			"GLAZING":
				material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				material.cull_mode = BaseMaterial3D.CULL_DISABLED
				material.metallic = 0.035
				material.roughness = 0.12
			"LED":
				material.albedo_color = tint.darkened(0.66)
				material.emission_enabled = true
				material.emission = tint
				material.emission_energy_multiplier = 1.8
				material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			"SEAT":
				material.roughness = 0.81
			_:
				material.metallic = 0.10
				material.roughness = 0.68
	if share and _trim.size() < CACHE_LIMIT:
		_trim[key] = material
	_materials[key] = material
	return material

func _box(parent: Node3D, label_name: String, at: Vector3,
		dimensions: Vector3, kind: String, tint: Color) -> MeshInstance3D:
	# Front fittings belong to the crash solver. Police gear is mounted
	# separately after flush. Transparent parts keep their own sort bounds.
	if batch_trim and at.z >= -1.80 and kind != "GLAZING" and not _trim_complete:
		var slot := label_name if kind == "PAINT" else kind + tint.to_html()
		_queue_trim(parent, slot, at, dimensions, _mat(kind,tint))
		_visual_stats["hero_components"] += 1
		return null
	var node := MeshInstance3D.new()
	node.name = label_name
	var box_mesh: BoxMesh = _boxes.get(dimensions) if _reuse else null
	if box_mesh == null:
		box_mesh = BoxMesh.new()
		box_mesh.size = dimensions
		if _reuse and _boxes.size() < CACHE_LIMIT:
			_boxes[dimensions] = box_mesh
	node.mesh = box_mesh
	node.position = at
	node.material_override = _mat(kind, tint)
	parent.add_child(node)
	_visual_stats["hero_components"] += 1
	return node

var _trim_complete := false

func _queue_trim(parent: Node3D, slot: String, at: Vector3, size: Vector3, mat: Material) -> void:
	if not _rigid_groups.has(parent):
		_rigid_groups[parent] = {}
	var groups: Dictionary = _rigid_groups[parent]
	if not groups.has(slot):
		groups[slot] = [mat, []]
	groups[slot][1].append([at,size])

# Each bucket uses the same primitive vertices, UVs, normals and tangents as
# its source. One indexed depth surface casts the same opaque triangles for
# all materials. Keep one such pair per rigid parent, including spinning rims.
static func _bake_trim(groups: Dictionary) -> Array:
	var visual := ArrayMesh.new()
	var depth := SurfaceTool.new()
	depth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bucket in groups.values():
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for entry in bucket[1]:
			var mesh := BoxMesh.new()
			mesh.size = entry[1]
			surface.append_from(mesh,0,Transform3D(Basis.IDENTITY,entry[0]))
			for vertex in mesh.get_faces():
				depth.add_vertex(vertex + entry[0])
		surface.commit(visual)
	depth.index()
	return [visual,depth.commit()]

func _flush_trim() -> void:
	_trim_complete = true
	for parent: Node3D in _rigid_groups:
		var groups: Dictionary = _rigid_groups[parent]
		var layout := 0 if parent == self else (-1 if parent.get_parent().position.x < 0.0 else 1)
		if not _rigid_meshes.has(layout):
			_rigid_meshes[layout] = _bake_trim(groups)
		var pair: Array = _rigid_meshes[layout]
		var body := MeshInstance3D.new()
		body.name = "RigidTrim"
		body.mesh = pair[0]
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var slots := groups.values()
		assert(slots.size() == body.mesh.get_surface_count())
		for i in slots.size():
			body.set_surface_override_material(i,slots[i][0])
		parent.add_child(body)
		var shadow := MeshInstance3D.new()
		shadow.name = "RigidTrimDepth"
		shadow.mesh = pair[1]
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		parent.add_child(shadow)
	_rigid_groups.clear()

func _cylinder(parent: Node3D, label_name: String, at: Vector3,
		radius: float, height: float, axis: String,
		kind: String, tint: Color, segments: int = 16) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = label_name
	var key := Vector3(radius,height,segments)
	var part: CylinderMesh = _cylinders.get(key) if _reuse else null
	if part == null:
		part = CylinderMesh.new()
		part.top_radius = radius
		part.bottom_radius = radius
		part.height = height
		part.radial_segments = segments
		if _reuse and _cylinders.size() < CACHE_LIMIT:
			_cylinders[key] = part
	node.mesh = part
	node.position = at
	if axis == "X":
		node.rotation.z = PI * 0.5
	elif axis == "Z":
		node.rotation.x = PI * 0.5
	node.material_override = _mat(kind, tint)
	parent.add_child(node)
	_visual_stats["hero_components"] += 1
	return node

func _triangle(tool: SurfaceTool, first: Vector3, second: Vector3, third: Vector3) -> void:
	for vert in [first, second, third]:
		tool.set_uv(Vector2(vert.x * 0.25 + vert.z * 0.11, vert.y * 0.30))
		tool.add_vertex(vert)

func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_triangle(tool, a, b, c)
	_triangle(tool, a, c, d)

func _lofted_body_mesh() -> ArrayMesh:
	# The retained front and passenger floor end at the authored quarter joint.
	var ring := [
		Vector2(-1.02, -0.33), Vector2(-1.17, -0.08),
		Vector2(-1.15, 0.25), Vector2(-0.98, 0.48),
		Vector2(0.98, 0.48), Vector2(1.15, 0.25),
		Vector2(1.17, -0.08), Vector2(1.02, -0.33)
	]
	var sections := [
		{"z": -2.31, "scale": 0.80, "raise": -0.10},
		{"z": -2.16, "scale": 0.97, "raise": -0.03},
		{"z": -1.50, "scale": 1.0, "raise": 0.06},
		{"z": -0.70, "scale": 1.0, "raise": 0.0},
		{"z": 0.77, "scale": 1.0, "raise": 0.0},
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in range(sections.size() - 1):
		var left: Dictionary = sections[n]
		var right: Dictionary = sections[n + 1]
		for side in range(ring.size()):
			var next := (side + 1) % ring.size()
			var a := Vector3(ring[side].x * float(left["scale"]),
				ring[side].y + float(left["raise"]), float(left["z"]))
			var b := Vector3(ring[next].x * float(left["scale"]),
				ring[next].y + float(left["raise"]), float(left["z"]))
			var c := Vector3(ring[next].x * float(right["scale"]),
				ring[next].y + float(right["raise"]), float(right["z"]))
			var d := Vector3(ring[side].x * float(right["scale"]),
				ring[side].y + float(right["raise"]), float(right["z"]))
			# Section winding must face OUT, so SSR and PBR work as expected.
			# Godot 4.3 treats clockwise-wound triangles as front-facing;
			# the old order exposed the inward face from exterior cameras.
			_quad(st, a, b, c, d)
	for end in [0, sections.size() - 1]:
		var item: Dictionary = sections[end]
		var z: float = item["z"]
		for side in range(ring.size()):
			var next := (side + 1) % ring.size()
			var point := Vector3(ring[side].x * float(item["scale"]),
				ring[side].y + float(item["raise"]), z)
			var other := Vector3(ring[next].x * float(item["scale"]),
				ring[next].y + float(item["raise"]), z)
			var center := Vector3(0.0, 0.07, z)
			if end == 0:
				_triangle(st, center, other, point)
			else:
				_triangle(st, center, point, other)
	st.generate_normals()
	return st.commit()

func _build_rear_assembly() -> void:
	var rear := RearAssembly.instantiate() as Node3D
	rear.name = "RearAssembly"
	add_child(rear)
	var paint := _mat("REAR_PAINT", _paint)
	var shell := rear.get_node("RearHatchSolid") as MeshInstance3D
	shell.material_override = paint
	var frame := rear.get_node("HatchFrame") as MeshInstance3D
	for index in frame.mesh.get_surface_count():
		if frame.mesh.surface_get_material(index).resource_name.contains("Crimson"):
			frame.set_surface_override_material(index, paint)
	for side in ["L", "R"]:
		_brake_lenses.append(rear.get_node("BrakeLens" + side))
		_reverse_lenses.append(rear.get_node("ReverseLens" + side))
	if _brake_material == null:
		_brake_material = _powered_lens(_brake_lenses[0], Color("ff294c"), 2.55)
		_reverse_material = _powered_lens(_reverse_lenses[0], Color("def0f6"), 2.05)
	_visual_stats["body_panels"] += 1
	_visual_stats["transparent_glass"] += 1
	_visual_stats["brake_lamps"] += _brake_lenses.size()
	_visual_stats["seats"] += 2
	_visual_stats["hero_components"] += 12

func _powered_lens(mesh: MeshInstance3D, tint: Color, intensity: float) -> StandardMaterial3D:
	var material := mesh.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = intensity
	return material


func _build_body() -> void:
	var shell := MeshInstance3D.new()
	shell.name = "KestrelMonocoque"
	if _front_shell == null:
		_front_shell = _lofted_body_mesh()
	shell.mesh = _front_shell
	shell.material_override = _mat("PAINT", _paint)
	add_child(shell)
	_visual_stats["body_panels"] += 1
	_build_rear_assembly()
	# A continuous rib, actual undertray, recessed splitter and roof luggage/spine
	# define a functional vehicle silhouette instead of a floating colored cube.
	_box(self, "CarbonUndertray", Vector3(0.0, -0.35, 0.02),
		Vector3(1.88, 0.12, 4.43), "RUBBER", Color("1b2730"))
	_box(self, "FrontSplitter", Vector3(0.0, -0.26, -2.34),
		Vector3(1.97, 0.08, 0.25), "METAL", Color("303f48"))
	for side in [-1.0, 1.0]:
		_box(self, "RockerBeam", Vector3(side * 1.09, -0.25, -.325),
			Vector3(0.14, 0.13, 2.17), "METAL", Color("30414d"))
		_box(self, "CopperPinstripe", Vector3(side * 1.155, 0.22, -.635),
			Vector3(0.027, 0.045, 2.81), "METAL", Color("cba279"))
		_box(self, "WheelArchSill", Vector3(side * 1.15, 0.04, -1.48),
			Vector3(0.13, 0.10, 1.12), "RUBBER", Color("2d3640"))
		for handle_z in [-0.55, 0.75]:
			_box(self, "FlushDoorHandle", Vector3(side * 1.176, 0.31, float(handle_z)),
				Vector3(0.026, 0.045, 0.25), "METAL", STEEL)
			_visual_stats["door_reveals"] += 1
		_box(self, "LowerDoorSplit", Vector3(side * 1.174, -0.03, 0.12),
			Vector3(0.021, 0.47, 0.022), "RUBBER", Color("243642"))
		_box(self, "SideSkirtMarker", Vector3(side * 1.161, -0.20, -.30),
			Vector3(0.035, 0.035, 2.04), "LED", CYAN)
	# Dashboard and split hood panel telltales are grounded in actual hardware.
	for rib in [-0.88, 0.88]:
		_box(self, "HoodCrease", Vector3(float(rib), 0.51, -1.75),
			Vector3(0.035, 0.022, 0.83), "METAL", _paint.lightened(0.13))
	_box(self, "ServicePanel", Vector3(0.0, 0.49, -1.81),
		Vector3(0.69, 0.025, 0.55), "METAL", _paint.darkened(0.22))

func _mesh_quad(parent: Node3D, name: String, vertices: Array[Vector3],
		kind: String, tint: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st, vertices[0], vertices[1], vertices[2], vertices[3])
	st.generate_normals()
	var pane := MeshInstance3D.new()
	pane.name = name
	pane.mesh = st.commit()
	pane.material_override = _mat(kind, tint)
	parent.add_child(pane)
	_visual_stats["hero_components"] += 1

func _build_cabin() -> void:
	_visual_stats["cabins"] += 1
	# Sloped structural windshield and rear hatch. Roof meets the side windows
	# at a narrower shoulder, like a real four-seat fastback.
	_box(self, "CanopyRoof", Vector3(0.0, 1.19, -0.14),
		Vector3(1.61, 0.11, 1.42), "PAINT", _paint.darkened(0.25))
	_mesh_quad(self, "PanoramicWindshield", [
		Vector3(-0.90, 0.49, -1.30), Vector3(0.90, 0.49, -1.30),
		Vector3(0.76, 1.13, -0.82), Vector3(-0.76, 1.13, -0.82)],
		"GLAZING", GLASS_DARK)
	_visual_stats["transparent_glass"] += 1
	for side in [-1.0, 1.0]:
		_mesh_quad(self, "CabinSideGlass", [
			Vector3(side * 0.94, 0.51, -1.16),
			Vector3(side * 0.78, 1.13, -0.77),
			Vector3(side * 0.78, 1.13, 0.52),
			Vector3(side * 0.94, 0.51, 1.35)],
			"GLAZING", WINDOW_TINT)
		_visual_stats["transparent_glass"] += 1
		# A/B/C pillars, door split and moulded gasket.
		for pillar_z in [-1.11, 0.02]:
			var pillar_height := 0.59 if absf(float(pillar_z)) > 0.8 else 0.68
			_box(self, "WindowMullion", Vector3(side * 0.90, 0.81, float(pillar_z)),
				Vector3(0.075, pillar_height, 0.095), "METAL", Color("293b46"))
		_box(self, "GlazingLowerReveal", Vector3(side * 0.95, 0.50, 0.08),
			Vector3(0.045, 0.055, 2.56), "METAL", STEEL)
		_box(self, "RoofDripRail", Vector3(side * 0.79, 1.16, -0.12),
			Vector3(0.09, 0.07, 1.55), "METAL", Color("344953"))
		# Practical camera/mirror hardware and amber repeater.
		_box(self, "MirrorArm", Vector3(side * 1.02, 0.69, -1.01),
			Vector3(0.30, 0.07, 0.08), "METAL", Color("485c68"))
		_box(self, "CameraMirrorPod", Vector3(side * 1.25, 0.73, -1.01),
			Vector3(0.22, 0.16, 0.24), "PAINT", _paint.darkened(0.3))
		_box(self, "TurningRepeater", Vector3(side * 1.37, 0.72, -1.10),
			Vector3(0.025, 0.05, 0.12), "LED", AMBER)
	# Solar/aero roof module and antenna integrated into a believable roofline.
	_box(self, "RoofGlassPanel", Vector3(0.0, 1.258, -0.11),
		Vector3(1.29, 0.024, 0.84), "GLAZING", GLASS_DARK)
	_visual_stats["transparent_glass"] += 1
	_box(self, "CommsAntenna", Vector3(0.0, 1.33, 0.43),
		Vector3(0.12, 0.11, 0.30), "RUBBER", Color("273740"))

func _build_road_gear() -> void:
	for front in [true, false]:
		var z := -1.48 if front else 1.49
		for side in [-1.0, 1.0]:
			var hub := Node3D.new()
			hub.name = ("Steering" if front else "Rear") + ("Left" if side < 0.0 else "Right")
			hub.position = Vector3(side * 1.10, -0.43, z)
			add_child(hub)
			if front:
				_steering_pivots.append(hub)
			var rotor := Node3D.new()
			rotor.name = "WheelSpin"
			hub.add_child(rotor)
			_wheel_rotors.append(rotor)
			_cylinder(rotor, "RoadTire", Vector3.ZERO, WHEEL_RADIUS, 0.27,
				"X", "RUBBER", Color("151d23"), 20)
			_cylinder(rotor, "AlloyWheel", Vector3(side * 0.008, 0.0, 0.0),
				WHEEL_RADIUS * 0.59, 0.289, "X", "METAL", Color("98a8ac"), 18)
			for spoke in range(6):
				var angle := TAU * float(spoke) / 6.0
				_box(rotor, "SixSpokeAlloy", Vector3(side * 0.156,
					cos(angle) * 0.195, sin(angle) * 0.195),
					Vector3(0.025, 0.075, 0.26),
					"METAL", Color("c1bab0"))
			_cylinder(rotor, "CenterNut", Vector3(side * .158, 0.0, 0.0),
				.060, .035, "X", "METAL", Color("566778"), 12)
			_visual_stats["wheels"] += 1
			_box(self, "SuspensionLowerArm", Vector3(side * 0.86, -0.31, z),
				Vector3(0.53, 0.11, 0.12), "METAL", Color("495b61"))
	# Flat EV battery belly and structural shield.
	_box(self, "BatteryShield", Vector3(0.0, -0.45, 0.03),
		Vector3(1.52, 0.13, 2.51), "METAL", Color("354952"))
	for rib in [-0.9, 0.0, 0.9]:
		_box(self, "UnderbodyRib", Vector3(0.0, -0.527, float(rib)),
			Vector3(1.58, 0.045, 0.10), "METAL", Color("748184"))

func _build_lights() -> void:
	for side in [-1.0, 1.0]:
		var x: float = float(side) * 0.82
		_box(self, "HeadlampHousing", Vector3(x, 0.19, -2.315),
			Vector3(0.50, 0.19, 0.07), "RUBBER", Color("1b323f"))
		_box(self, "SegmentedDRL", Vector3(x, 0.29, -2.362),
			Vector3(0.48, 0.050, 0.032), "LED", Color("c5f4e8"))
		_box(self, "ProjectorLens", Vector3(x, 0.18, -2.365),
			Vector3(0.18, 0.085, 0.046), "LED", Color("d6eee5"))
		_visual_stats["headlamps"] += 1
		# Active white headlight projected only while driving or in pursuit.
		var beam := SpotLight3D.new()
		beam.name = "LiveHeadlamp"
		beam.position = Vector3(x, 0.13, -2.39)
		beam.spot_range = 23.0
		beam.spot_angle = 34.0
		beam.light_energy = 0.63
		beam.light_color = Color("d8eeeb")
		# SpotLight3D defaults to local -Z, the car's forward direction.
		beam.shadow_enabled = false
		beam.visible = false
		add_child(beam)
		_beams.append(beam)
	_box(self, "ForwardServiceSensor", Vector3(0.0, 0.06, -2.385),
		Vector3(0.45, 0.07, 0.045), "GLAZING", GLASS_DARK)

func _build_interior() -> void:
	# Through-window seats, center console, structural dashboard and accent.
	_box(self, "CabinFloor", Vector3(0.0, 0.24, -0.03),
		Vector3(1.83, 0.08, 2.40), "SEAT", Color("263641"))
	_box(self, "Dashboard", Vector3(0.0, 0.53, -0.96),
		Vector3(1.75, 0.21, 0.38), "SEAT", Color("26343d"))
	_box(self, "InstrumentBlade", Vector3(-0.32, 0.62, -0.95),
		Vector3(0.45, 0.14, 0.04), "LED", Color("64c9c4"))
	_box(self, "CenterConsole", Vector3(0.0, 0.44, -0.13),
		Vector3(0.23, 0.14, 1.60), "METAL", Color("617175"))
	for side in [-0.49, 0.49]:
		var pos := Vector3(float(side), 0.32, -.43)
		_box(self, "SeatCushion", pos, Vector3(0.66, 0.17, 0.62),
			"SEAT", Color("5f6263"))
		_box(self, "SeatBack", pos + Vector3(0.0, 0.37, 0.24),
			Vector3(0.62, 0.77, 0.16), "SEAT", Color("415661"))
		_box(self, "SeatHeadrest", pos + Vector3(0.0, 0.79, 0.25),
			Vector3(0.43, 0.19, 0.19), "SEAT", Color("8e988e"))
		_visual_stats["seats"] += 1
	# Driver wheel is fitted to a believable column in the forward cabin.
	_cylinder(self, "SteeringWheelRim", Vector3(-0.49, 0.62, -0.83),
		0.17, 0.055, "Z", "METAL", Color("9ea7a2"), 16)
	_cylinder(self, "SteeringColumn", Vector3(-0.49, 0.61, -0.71),
		0.049, 0.28, "Z", "RUBBER", Color("29343b"), 10)
	for side in [-0.8, 0.8]:
		_box(self, "PassengerMoodStrip", Vector3(float(side), 0.78, -0.1),
			Vector3(0.023, 0.024, 1.54), "LED", Color("4da5a1"))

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
	_box(self, "PursuitRoofBase", Vector3(0.0, 1.30, -0.20),
		Vector3(0.88, 0.11, 0.35), "METAL", Color("243544"))
	for side in [-1.0, 1.0]:
		var source := Color("4d9cff") if side < 0.0 else Color("ff4968")
		_police_lenses.append(_box(self, "PursuitLightEmitter",
			Vector3(side * 0.27, 1.38, -0.20),
			Vector3(0.35, 0.12, 0.28), "LED", source))
	for side in [-1.0, 1.0]:
		_box(self, "PushbarPost", Vector3(side * 0.69, -0.03, -2.43),
			Vector3(0.11, 0.38, 0.18), "METAL", Color("555e66"))
	_box(self, "ReinforcedPushbar", Vector3(0.0, 0.09, -2.48),
		Vector3(1.61, 0.11, 0.15), "METAL", Color("747d84"))
