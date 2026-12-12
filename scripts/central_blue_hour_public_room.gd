extends Node3D
## Opt-in Blue Hour box-office/backline public room, inside the original parcel.
## Street envelope, occupied footing, traffic and saved coordinates do not move.
const CounterEdge = preload("res://scripts/central_blue_hour_counter_edge.gd")
const SoundDesk = preload("res://scripts/central_blue_hour_sound_desk.gd")
const InstrumentArt = preload("res://scripts/instrument_art.gd")
const DAYLIGHT_FLAG = "--blue-hour-interior-daylight"
const REVIEW_FLAG = "--blue-hour-public-room"
const FRONT_HALF: float = 1.42
const FOYER_END: float = 3.35
const ROOM_HALF: float = 2.72
const ROOM_END: float = 6.75
const CLEAR_HEIGHT: float = 3.17
const LENS_Y: float = 3.05
const LENS_Z: float = 4.76
const COUNTER_AT = Vector3(1.365, 0.495, 5.80)
const COUNTER_SIZE = Vector3(2.03, 0.99, 0.56)
const BENCH_AT = Vector3(-2.20, 0.39, 5.10)
const BENCH_SIZE = Vector3(0.68, 0.78, 1.85)
const SERVICE_NOTE = "BLUE HOUR / SOUND DESK: 20:30 line check · 21:00 house set. Backline sign-out at the red counter."
const BACKLINE_NOTE = "BLUE HOUR / BACKLINE: house synth, amplifier and road case. Return cables before the house set."
static var _opened_sources: Dictionary = {}
var _surfaces: Dictionary = {}

static func enabled() -> bool:
	return OS.get_cmdline_user_args().has(REVIEW_FLAG)

static func accommodates(width: float, height: float, depth: float) -> bool:
	return width > ROOM_HALF * 2.0 + 0.8 and depth > ROOM_END + 1.0 and height > CLEAR_HEIGHT + 0.3

static func occupancy_boxes(width: float, height: float, depth: float) -> Array:
	# Local to the façade datum. Complement of two contiguous open volumes.
	var out: Array = []
	for section in [Vector3(0.0, FOYER_END, FRONT_HALF), Vector3(FOYER_END, ROOM_END, ROOM_HALF)]:
		var near: float = section.x
		var far: float = section.y
		var half: float = section.z
		for side: float in [-1.0, 1.0]:
			out.append([Vector3(side * (width * 0.5 + half) * 0.5, CLEAR_HEIGHT * 0.5, (near + far) * 0.5),
				Vector3(width * 0.5 - half, CLEAR_HEIGHT, far - near)])
	out.append([Vector3(0.0, CLEAR_HEIGHT * 0.5, (depth + ROOM_END) * 0.5), Vector3(width, CLEAR_HEIGHT, depth - ROOM_END)])
	out.append([Vector3(0.0, (height + CLEAR_HEIGHT) * 0.5, depth * 0.5), Vector3(width, height - CLEAR_HEIGHT, depth)])
	out.append([COUNTER_AT, COUNTER_SIZE])
	out.append([BENCH_AT, BENCH_SIZE])
	return out

func build_from(existing: Node3D) -> bool:
	var meshes := existing.find_children("*", "MeshInstance3D", true, false)
	if meshes.size() != 1:
		return false
	var frontage_mesh := meshes[0] as MeshInstance3D
	var original := frontage_mesh.mesh as ArrayMesh
	if original == null or original.get_surface_count() != 6:
		return false
	if not _opened_sources.has(original):
		var opened := _open_old_rear_bulkhead(original)
		if opened == null:
			return false
		_opened_sources[original] = opened
	frontage_mesh.mesh = _opened_sources[original]
	name = _room_node_name()
	_compose(original.surface_get_material(2), original.surface_get_material(1))
	return true

func _room_node_name() -> String:
	return "BlueHourPublicRoom"

static func _open_old_rear_bulkhead(original: ArrayMesh) -> ArrayMesh:
	# Both audited source models have this exact rear infill cuboid. Its
	# material differs: Blue Hour uses steel, Dock 9 uses masonry. Do not
	# discard whole material groups (Dock 9 shares brick with the facade).
	var candidate := ArrayMesh.new()
	var bulkhead_triangles := 0
	for layer in range(original.get_surface_count()):
		var arrays := original.surface_get_arrays(layer)
		if layer <= 2:
			var vertices := arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var indices := arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
			var retained := PackedInt32Array()
			for i in range(0, indices.size(), 3):
				var a := vertices[indices[i]]
				var b := vertices[indices[i + 1]]
				var c := vertices[indices[i + 2]]
				if _old_bulkhead_vertex(a) and _old_bulkhead_vertex(b) and _old_bulkhead_vertex(c):
					bulkhead_triangles += 1
					continue
				if _old_rear_dressing(a) and _old_rear_dressing(b) and _old_rear_dressing(c):
					continue
				retained.append_array(PackedInt32Array([indices[i], indices[i + 1], indices[i + 2]]))
			if retained.is_empty():
				continue
			arrays[Mesh.ARRAY_INDEX] = retained
		candidate.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		candidate.surface_set_material(candidate.get_surface_count() - 1, original.surface_get_material(layer))
	# One authored closed box (12 triangles). A changed asset is not silently
	# accepted by an overly broad clipping test.
	return candidate if bulkhead_triangles == 12 else null

static func _old_bulkhead_vertex(vertex: Vector3) -> bool:
	return absf(vertex.x) <= 1.411 and vertex.y >= -0.121 and vertex.y <= 3.231 and vertex.z >= 3.249 and vertex.z <= 3.351

static func _old_rear_dressing(vertex: Vector3) -> bool:
	# Source-mounted shelves, backing slices and details only. Exclude floor,
	# ceiling, original steel jambs and glass.
	return vertex.z >= 2.84 and absf(vertex.x) <= FRONT_HALF and vertex.y > 0.12 and vertex.y < 3.06

func read_near(at: Vector3) -> String:
	var p := to_local(at)
	if absf(p.x) >= ROOM_HALF or p.y < 0.15 or p.y > 2.25 or p.z <= FOYER_END or p.z >= ROOM_END:
		return ""
	if p.x > 0.32 and p.z > 4.47 and p.z < 5.52:
		return SERVICE_NOTE
	if p.x < -0.91 and p.z > 4.18 and p.z < 5.91:
		return BACKLINE_NOTE
	return "BLUE HOUR: approach the sound desk or browse the backline bench."

func _compose(photo_floor: Material, photo_steel: Material) -> void:
	var acoustic := _finish(Color("232d39"), 0.91)
	if OS.get_cmdline_user_args().has(DAYLIGHT_FLAG):
		_add_ceiling_light_stop()
	var carpet := _finish(Color("38414b"), 0.95)
	var walnut := _finish(Color("714636"), 0.58)
	var painted_felt: Material = acoustic
	if SoundDesk.enabled():
		carpet = SoundDesk.runner()
		walnut = SoundDesk.wal()
		painted_felt = SoundDesk.felt()
	var warm_metal := _finish(Color("a2785f"), 0.51)
	var lens := _finish(Color("e2bd99"), 0.37)
	lens.emission_enabled = true
	lens.emission = Color("edb582")
	lens.emission_energy_multiplier = 0.55
	# Recessed dark ceiling, actual floor-to-wall seams and a display service
	# axis. Keep the pedestrian artery down the centre clear to the turn.
	var length := ROOM_END - FOYER_END
	var middle := (ROOM_END + FOYER_END) * 0.5
	_box(Vector3(0, -0.135, middle), Vector3(ROOM_HALF * 2.0, 0.10, length), photo_floor)
	_box(Vector3(0, CLEAR_HEIGHT + 0.04, middle), Vector3(ROOM_HALF * 2.0, 0.10, length), acoustic)
	_box(Vector3(0, 1.585, ROOM_END + 0.035), Vector3(ROOM_HALF * 2.0, CLEAR_HEIGHT, 0.07), painted_felt)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * (ROOM_HALF + 0.035), 1.585, middle), Vector3(0.07, CLEAR_HEIGHT, length), acoustic)
		_box(Vector3(side * (FRONT_HALF + ROOM_HALF) * 0.5, 1.58, FOYER_END + 0.005),
			Vector3(ROOM_HALF - FRONT_HALF, CLEAR_HEIGHT, 0.04), photo_steel)
		_box(Vector3(side * (ROOM_HALF - 0.015), 0.11, middle), Vector3(0.04, 0.18, length), warm_metal)
	# Front-of-house acoustic rear treatment and offset counter.
	_box(Vector3(0, 0.009, 4.80), Vector3(1.70, 0.025, 2.56), carpet)
	for index in range(12):
		_box(Vector3(-2.43 + index * 0.172, 1.62, ROOM_END - 0.042), Vector3(0.099, 2.03, 0.085), walnut)
	_box(COUNTER_AT, COUNTER_SIZE - Vector3(0.06, 0.06, 0.05), photo_steel)
	var counter_top := COUNTER_AT + Vector3(0, 0.486, 0)
	var counter_top_dims := Vector3(COUNTER_SIZE.x, 0.030, COUNTER_SIZE.z)
	if SoundDesk.enabled() and CounterEdge.enabled():
		add_child(CounterEdge.stage(counter_top, counter_top_dims, walnut))
	else:
		_box(counter_top, counter_top_dims, walnut)
	_box(COUNTER_AT + Vector3(0, 0.16, -0.280), Vector3(1.82, 0.24, 0.022), warm_metal)
	_box(BENCH_AT, BENCH_SIZE - Vector3(0.04, 0.04, 0.04), photo_steel)
	_box(BENCH_AT + Vector3(0, 0.386, 0), Vector3(BENCH_SIZE.x, 0.032, BENCH_SIZE.z), walnut)
	_box(Vector3(1.24, 2.28, ROOM_END - 0.039), Vector3(2.06, 1.25, 0.065), photo_steel)
	_box(Vector3(0, LENS_Y + 0.038, LENS_Z), Vector3(1.20, 0.07, 0.28), photo_steel)
	_box(Vector3(0, LENS_Y, LENS_Z), Vector3(1.07, 0.015, 0.19), lens)
	if SoundDesk.enabled():
		SoundDesk.stage(self, COUNTER_AT, ROOM_END, LENS_Y, LENS_Z, walnut, painted_felt)
	_flush()
	if SoundDesk.enabled():
		_label("PATCH 1–4", Vector3(0.88, 0.619, 5.484), 12, Color("ddd0a9"), 0.0016)
		_label("SIGN OUT   /   SOUND DESK", Vector3(1.27, 0.773, 5.501), 15, Color("ddd0a9"), 0.0022)
	_label("BLUE HOUR", Vector3(1.24, 2.64, ROOM_END - 0.082), 46, Color("f5cc9d"))
	_label("SOUND DESK   /   SET TIMES", Vector3(1.24, 2.37, ROOM_END - 0.082), 29, Color("d3e3e9"))
	_label("20:30 LINE CHECK\n21:00 HOUSE SET", Vector3(1.24, 2.05, ROOM_END - 0.082), 25, Color("d3e3e9"))
	_label("BACKLINE  /  RETURNS", Vector3(-1.64, 1.72, ROOM_END - 0.096), 30, Color("edb582"))
	for row in [
		["portable_synth", Vector3(-2.25, 0.797, 5.28), Vector3(0, 90, 0)],
		["combo_amp", Vector3(-2.20, 0.797, 4.58), Vector3(0, 90, 0)],
		["road_case", Vector3(1.91, 1.008, 5.81), Vector3(0, -12, 0)]]:
		var prop := InstrumentArt.place(self, row[0], row[1], row[2], 22.0)
		prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		prop.gi_mode = GeometryInstance3D.GI_MODE_DISABLED

func _add_ceiling_light_stop() -> void:
	# The visible room kit is intentionally non-shadow-casting; the opaque
	# ceiling therefore needs a matching local stop for high-angle daylight.
	# Confine this one shadow-only slab to the existing ceiling: no geometry
	# change, no extra lamp, no blocking light arriving through the real door.
	var stop := MeshInstance3D.new()
	stop.name = "BlueHourCeilingLightStop"
	var slab := BoxMesh.new()
	slab.size = Vector3(ROOM_HALF * 2.0, 0.10, ROOM_END - FOYER_END)
	stop.mesh = slab
	stop.position = Vector3(0, CLEAR_HEIGHT + 0.04, (ROOM_END + FOYER_END) * 0.5)
	stop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	stop.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(stop)

func _label(copy: String, at: Vector3, size: int, tint: Color, pitch: float = 0.0045) -> void:
	var board := Label3D.new()
	board.text = copy
	board.font_size = size
	board.pixel_size = pitch
	board.modulate = tint
	board.outline_size = 0
	board.position = at
	board.rotation.y = PI
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	board.visibility_range_end = 25.0
	add_child(board)

static func _finish(color: Color, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	return material

func _box(at: Vector3, dims: Vector3, material: Material) -> void:
	var out: SurfaceTool = _surfaces.get(material)
	if out == null:
		out = SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		out.set_material(material)
		_surfaces[material] = out
	var box := BoxMesh.new()
	box.size = dims
	out.append_from(box, 0, Transform3D(Basis.IDENTITY, at))

func _room_cable(points: Array, radius: float, material: Material) -> void:
	var out: SurfaceTool = _surfaces.get(material)
	if out == null:
		out = SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		out.set_material(material)
		_surfaces[material] = out
	for i in range(1, points.size()):
		var from: Vector3 = points[i - 1]
		var to: Vector3 = points[i]
		var segment := CylinderMesh.new()
		segment.top_radius = radius
		segment.bottom_radius = radius
		segment.radial_segments = 8
		segment.rings = 0
		segment.height = from.distance_to(to)
		var up := from.direction_to(to)
		var right := up.cross(Vector3.FORWARD).normalized()
		var basis := Basis(right, up, right.cross(up)).orthonormalized()
		out.append_from(segment, 0, Transform3D(basis, (from + to) * 0.5))

func _flush() -> void:
	var mesh := ArrayMesh.new()
	for surface: SurfaceTool in _surfaces.values():
		surface.commit(mesh)
	var visual := MeshInstance3D.new()
	visual.name = "BatchedPublicRoomSurfaces"
	visual.mesh = mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(visual)
	_surfaces.clear()
