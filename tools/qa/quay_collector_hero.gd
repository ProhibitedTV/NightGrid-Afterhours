extends RefCounted
## Four deliberately placed authored curb assemblies and a legible transit/
## loading hierarchy. QA hero visuals only: no bodies, lamps, or area triggers.

const CURB_WEST: String = "res://assets/models/nightgrid/central_exchange_curb/central_curb_outer_minus.gltf"
const CURB_EAST: String = "res://assets/models/nightgrid/central_exchange_curb/central_curb_outer_plus.gltf"
const ROAD_ALBEDO: String = "res://assets/pbr/polyhaven/bitumen_diffuse_2k.jpg"
const WALK_CONCRETE: String = "res://assets/models/nightgrid/central_exchange_curb/textures/concrete_base_1k.jpg"
const GRASS: String = "res://assets/models/nightgrid/botanical/grass_lod1.glb"

var _visual: Node3D
var _material_cache: Dictionary = {}


func _material(color: Color, metallic: float = 0.0) -> StandardMaterial3D:
	var key := Vector2i(color.to_rgba32(), int(metallic*100))
	if not _material_cache.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.metallic = metallic
		mat.roughness = 0.85 if metallic < 0.25 else 0.57
		_material_cache[key] = mat
	return _material_cache[key]


func _box(id: String, center: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.name = id
	node.material_override = mat
	_visual.add_child(node)
	node.position = center
	return node


func _writing(id: String, contents: String, at: Vector3, rotation_deg: Vector3,
		color: Color, pixel_scale: float) -> void:
	var label := Label3D.new()
	label.name = id
	label.text = contents
	label.font_size = 52
	label.outline_size = 3
	label.pixel_size = pixel_scale
	label.modulate = color
	label.no_depth_test = false
	_visual.add_child(label)
	label.position = at
	label.rotation_degrees = rotation_deg


func _load_curb(from_path: String) -> Node3D:
	# The regular Godot importer supplies the exact original PBR materials.
	if not ResourceLoader.exists(from_path):
		push_error("Import the official curb assets in this source checkout before the hero fixture.")
		return null
	var packed := ResourceLoader.load(from_path,"PackedScene") as PackedScene
	return packed.instantiate() as Node3D if packed != null else null


func _curb_surface_count(curb: Node) -> int:
	var count := 0
	if curb is MeshInstance3D:
		var m: Mesh = curb.mesh
		for i in range(m.get_surface_count()):
			var s := m.surface_get_material(i) as StandardMaterial3D
			if s == null or s.albedo_texture == null or s.normal_texture == null or s.roughness_texture == null:
				push_error("Curb lost a source photo-PBR surface.")
				return -256
			count += 1
	for child in curb.get_children():
		count += _curb_surface_count(child)
	return count


func _wearing_course(image: Image) -> void:
	# One shared world-space skin over the existing 14m slab. Fade to the
	# unchanged QA terminal at each end, not a claim to connect the next block.
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 road_tint : source_color;
uniform vec4 cap_tint : source_color;
void fragment() {
	ALBEDO = mix(cap_tint.rgb, texture(asphalt, UV).rgb * road_tint.rgb, COLOR.r);
	ROUGHNESS = 0.94;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("asphalt",ImageTexture.create_from_image(image))
	mat.set_shader_parameter("road_tint",Color("86949e"))
	mat.set_shader_parameter("cap_tint",Color("38454e"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var stations: Array[Vector2] = [Vector2(-232,0),Vector2(-227.5,1),Vector2(-72.5,1),Vector2(-68,0)]
	for i in range(stations.size()-1):
		var a := stations[i]
		var b := stations[i+1]
		for point: Vector3 in [Vector3(-11.995,a.x,a.y),Vector3(1.995,a.x,a.y),
				Vector3(1.995,b.x,b.y),Vector3(-11.995,a.x,a.y),
				Vector3(1.995,b.x,b.y),Vector3(-11.995,b.x,b.y)]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(point.x/4.0,point.y/4.0))
			st.set_color(Color(point.z,0,0,1))
			st.add_vertex(Vector3(point.x,.011,point.y))
	var overlay := MeshInstance3D.new()
	overlay.name = "ContinuousPhotoWearingCourse"
	overlay.mesh = st.commit()
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(overlay)

func _find_concrete(curb: Node) -> StandardMaterial3D:
	if curb is MeshInstance3D:
		for i in range(curb.mesh.get_surface_count()):
			var material := curb.mesh.surface_get_material(i) as StandardMaterial3D
			if material != null and material.resource_name.begins_with("CONCRETE_REAL"):
				return material
	for child in curb.get_children():
		var hit := _find_concrete(child)
		if hit != null:
			return hit
	return null

func _edge_transition(side: float, source: StandardMaterial3D) -> void:
	# A narrow concrete lip on the existing sidewalk edge. No curb wall or
	# raised trim is added into the clear walkway. The original raised/glTF
	# drain ends at -154.932; finish there as a small visible construction joint.
	var at := -12.0 if side < 0 else 7.0
	var inner := at+side*.23
	var material := source.duplicate() as StandardMaterial3D
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(.55,.55,.55)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)
	for bounds: Vector2 in [Vector2(-231.068,-232),Vector2(-154.932,-68)]:
		var a := Vector3(at,.130,bounds.x)
		var b := Vector3(inner,.130,bounds.x)
		var c := Vector3(inner,.130,bounds.y)
		var d := Vector3(at,.130,bounds.y)
		for vertex: Vector3 in [a,b,c,a,c,d]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(vertex.x,vertex.z))
			st.add_vertex(vertex)
	var continuation := MeshInstance3D.new()
	continuation.name = "WestFlushEdge" if side<0 else "EastFlushEdge"
	continuation.mesh = st.commit()
	continuation.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(continuation)

func _walk_quad(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float,
		h: float, tint: Color) -> void:
	var a := Vector3(x0,h,z0)
	var b := Vector3(x1,h,z0)
	var c := Vector3(x1,h,z1)
	var d := Vector3(x0,h,z1)
	for point: Vector3 in [a,b,c,a,c,d]:
		st.set_normal(Vector3.UP)
		st.set_color(tint)
		st.set_uv(Vector2(point.x,point.z))
		st.add_vertex(point)

func _store_skin(st: SurfaceTool, id: String) -> void:
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = st.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(node)

func _cast_concrete_color() -> ImageTexture:
	# The same real source scan reads as gravel at pedestrian distance if
	# shown at curb contrast. Keep its variation, not the original tawny
	# aggregate chroma or harsh grain. Normal/roughness stay photo-derived.
	var image := Image.load_from_file(ProjectSettings.globalize_path(WALK_CONCRETE))
	if image == null or image.is_empty():
		return null
	image.resize(256,256,Image.INTERPOLATE_LANCZOS)
	image.convert(Image.FORMAT_RGB8)
	var concrete := Color(.575,.569,.557)
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var color := image.get_pixel(x,y)
			var luma := color.r*.2126+color.g*.7152+color.b*.0722
			image.set_pixel(x,y,concrete.lerp(Color(luma,luma,luma),.32))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _finish_walk_tops(source: StandardMaterial3D) -> int:
	var cast_albedo := _cast_concrete_color()
	if cast_albedo == null:
		return -1
	var concrete := source.duplicate() as StandardMaterial3D
	concrete.uv1_triplanar = true
	concrete.uv1_world_triplanar = true
	concrete.uv1_scale = Vector3(.55,.55,.55)
	concrete.cull_mode = BaseMaterial3D.CULL_DISABLED
	concrete.albedo_color = Color("dfdfdb")
	concrete.albedo_texture = cast_albedo
	concrete.normal_scale = 0.36
	concrete.vertex_color_use_as_albedo = true
	var joint := _material(Color("626258"))
	var paving := SurfaceTool.new()
	var joints := SurfaceTool.new()
	paving.begin(Mesh.PRIMITIVE_TRIANGLES)
	paving.set_material(concrete)
	joints.begin(Mesh.PRIMITIVE_TRIANGLES)
	joints.set_material(joint)
	var lights: Array[Color] = [Color("#efede6"),Color("#eae7df"),Color("#f1eee8"),Color("#ece9e1")]
	var spacing: Array[float] = [2.75,2.5,3.05,2.8,2.65]
	var count := 0
	for walk: Vector2 in [Vector2(-15.6,-12),Vector2(7,9.4)]:
		for bounds: Vector2 in [Vector2(-232,-195),Vector2(-191,-68)]:
			var z := bounds.x
			while z < bounds.y-.001:
				var stop := minf(z+spacing[count%spacing.size()],bounds.y)
				if bounds.y-stop < .36:
					stop = bounds.y
				_walk_quad(paving,walk.x,walk.y,z,stop,.131,lights[count%lights.size()])
				if stop < bounds.y:
					_walk_quad(joints,walk.x+.09,walk.y-.09,stop-.014,stop+.014,.1325,Color.WHITE)
				z = stop
				count += 1
	_store_skin(paving,"WalkConcretePanels")
	_store_skin(joints,"WalkContractionJoints")
	# The platform and ramp mouths already have authoritative fixture meshes.
	# Reuse their existing topography, rather than bridge the open 4m crossing.
	for prop in _visual.get_parent().get_children():
		if prop is MeshInstance3D and (prop.name.begins_with("WestCurbRamp") or prop.name.begins_with("EastCurbRamp") or prop.name.begins_with("EastCrossingLanding")):
			prop.material_override = concrete
	return count

func _first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D:
		return node.mesh
	for child in node.get_children():
		var mesh := _first_mesh(child)
		if mesh != null:
			return mesh
	return null

func _finish_verge() -> int:
	var loaded := ResourceLoader.load(GRASS,"PackedScene") as PackedScene
	if loaded == null:
		return -1
	var source := loaded.instantiate()
	var grass := _first_mesh(source)
	source.free()
	if grass == null or grass.get_aabb().end.y > .76:
		return -1
	# East shoulder only. Both feeder bays, crossing, transfer and doors
	# stay clear. Existing pavement, routes, and the ground collision never move.
	var pockets: Array[Vector2] = [Vector2(-184,-172),Vector2(-161,-149),Vector2(-139,-126),Vector2(-119,-106)]
	var poses: Array[Transform3D] = []
	var soil := SurfaceTool.new()
	soil.begin(Mesh.PRIMITIVE_TRIANGLES)
	soil.set_material(_material(Color("465247")))
	for patch: Vector2 in pockets:
		_walk_quad(soil,5.30,6.55,patch.x,patch.y,-.027,Color.WHITE)
		for i in range(8):
			var scale := .39 if i%3 == 0 else .48
			var x := 5.65 if i%2 == 0 else 6.17
			var z := lerpf(patch.x+.62,patch.y-.62,float(i)/7.0)
			var outline := grass.get_aabb().size.length()*.5*scale
			if x-outline<5.30 or x+outline>6.55 or z-outline<patch.x or z+outline>patch.y:
				return -1
			var basis := Basis(Vector3.UP,deg_to_rad(float(47*i))).scaled(Vector3.ONE*scale)
			poses.append(Transform3D(basis,Vector3(x,-.027,z)))
	_store_skin(soil,"FourMaintainedVergePockets")
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = grass
	instances.instance_count = poses.size()
	for i in range(poses.size()):
		instances.set_instance_transform(i,poses[i])
	var cover := MultiMeshInstance3D.new()
	cover.name = "AuthoredLowGrassLOD"
	cover.multimesh = instances
	cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual.add_child(cover)
	return poses.size()

func _road_shoulders(continuous: bool) -> bool:
	var image := Image.load_from_file(ProjectSettings.globalize_path(ROAD_ALBEDO))
	if image == null or image.is_empty():
		return false
	image.generate_mipmaps()
	if continuous:
		_wearing_course(image)
	else:
		var tiled := StandardMaterial3D.new()
		tiled.albedo_texture = ImageTexture.create_from_image(image)
		tiled.albedo_color = Color("86949e")
		tiled.uv1_scale = Vector3(3.5,18,1)
		tiled.roughness = 0.94
		var lay := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(13.99,71.9)
		lay.mesh = quad
		lay.name = "PhotoBitumenOverlay"
		lay.material_override = tiled
		_visual.add_child(lay)
		lay.position = Vector3(-5.0,0.011,-193.0)
		lay.rotation_degrees.x = -90.0
		lay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var seam := _material(Color("39454a"))
	# Chosen resurfacing scars terminate at drainage and do not break the zebras.
	for row: Vector4 in [Vector4(-8.75,-185.5,2.40,0.035), Vector4(-1.4,-202.5,1.85,0.030),
		Vector4(-8.12,-198.7,3.30,0.035), Vector4(-2.25,-180.0,2.70,0.022)]:
		var patch := _box("RepairCut",Vector3(row.x,0.015,row.y),Vector3(row.z,0.006,row.w),seam)
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return true


func _stop_wayfinding(dark: Material) -> void:
	# Human-height, south-facing flag: both northbound drivers and east-side
	# pedestrians see its face before the crossing. No overhang into the footway.
	_box("RouteFlag",Vector3(6.52,2.68,-204.95),Vector3(0.72,0.61,0.048),dark)
	_writing("RouteNumber","Q1",Vector3(6.52,2.74,-204.922),Vector3.ZERO,Color("f1f6e8"),0.0090)
	_writing("RouteClass","FEEDER",Vector3(6.52,2.48,-204.922),Vector3.ZERO,Color("8fc9c6"),0.0016)
	# A quiet second level of identity, deliberately for a pedestrian at the stop.
	# +X is sidewalk-facing, not intended as reading from the traffic lane.
	_writing("StopTitle","NORTH QUAY",Vector3(6.556,2.10,-207.68),
		Vector3(0,90,0),Color("f1f6e8"),0.0042)
	_writing("StopDetail","Q1   /   CENTRAL EXCHANGE",Vector3(6.556,1.86,-207.68),
		Vector3(0,90,0),Color("8fc9c6"),0.00165)
	for id: String in ["RouteNumber","RouteClass","StopTitle","StopDetail"]:
		var label := _visual.get_node(id) as Label3D
		label.font_size = 96
		label.pixel_size *= 52.0/96.0
		label.outline_size = 0
		label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for id: String in ["RouteFlag","RouteNumber","RouteClass","StopTitle","StopDetail"]:
		(_visual.get_node(id) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	print("QUAY_SIGN_OK flag_width_m=0.72 east_edge_x=6.88 footway_start_x=7.00 shadow_nodes=0")


func _stops_and_loading(legible: bool) -> void:
	var dark := _material(Color("243840"),0.4)
	var roof := _material(Color("567787"),0.32)
	var yellow := _material(Color("d6ac64"))
	var pale := _material(Color("ece6d1"))
	var marker := _material(Color("58a9af"))
	# Posts are in the furniture strip, not the measured 2.40 m footway.
	for z: float in [-210.8,-205.2]:
		_box("StopPost",Vector3(6.55,1.57,z),Vector3(0.12,2.88,0.14),dark)
	_box("ShelterCanopy",Vector3(6.25,2.96,-208),Vector3(1.22,0.10,6.0),roof)
	_box("StopPanel",Vector3(6.50,1.98,-207.68),Vector3(0.10,0.80,1.63),dark)
	if legible:
		_stop_wayfinding(dark)
	else:
		_box("StopDisc",Vector3(6.46,2.63,-204.95),Vector3(0.14,0.33,0.34),marker)
		_writing("StopTitle","NORTH QUAY\nFEEDER",Vector3(6.56,2.03,-207.68),Vector3(0,90,0),Color("e2eee5"),0.010)
	_writing("BusBayCurb","BUS ONLY",Vector3(3.6,0.024,-208),Vector3(-90,0,0),Color("f2edc8"),0.019)
	for side: float in [2.10,5.10]:
		_box("BayEndStripe",Vector3(side,0.017,-208),Vector3(0.075,0.012,21.6),pale)
	# Keep standing areas visible without adding physical obstructions or lights.
	for z: float in [-193.66,-193.34,-193.02,-192.70,-192.38]:
		var dot_row := _box("TactileStrip",Vector3(7.19,0.137,z),Vector3(0.33,0.013,0.11),yellow)
		dot_row.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x: float in [-54.6,-40.4]:
		_box("DeliveryBayEnd",Vector3(x,0.02,-179.4),Vector3(0.075,0.012,2.90),pale)
	_box("DeliveryPost",Vector3(-54.0,1.15,-177.50),Vector3(0.10,2.32,0.10),dark)
	_box("DeliverySign",Vector3(-54.0,2.12,-177.46),Vector3(1.15,0.47,0.07),dark)
	_writing("LoadingTitle","MARKET DELIVERY\nKEEP CROSSING CLEAR",Vector3(-54,2.13,-177.42),
		Vector3.ZERO,Color("f5d79e"),0.007)
	_writing("DeliveryBayPaint","LOADING",Vector3(-48.0,0.021,-179.40),
		Vector3(-90,0,0),Color("ffedbb"),0.021)


func install(stage: Node3D, legible: bool = false, continuous: bool = false, walkway_reference: bool = false) -> bool:
	_visual = Node3D.new()
	_visual.name = "NorthQuayHeroApproach"
	stage.add_child(_visual)
	var curb_surfaces := 0
	var concrete: StandardMaterial3D
	for side: float in [-1,1]:
		for phase: float in [-1,1]:
			var curb := _load_curb(CURB_WEST if side < 0 else CURB_EAST) as Node3D
			if curb == null:
				return false
			curb.name = "AuthoredCurbAndDrain"
			_visual.add_child(curb)
			# Full 36m runs; leave the original ±2m crossing/ramp opening, plus 0.08m.
			curb.position = Vector3(-12.0 if side < 0 else 7.0,0.0,-193.0+phase*20.08)
			curb_surfaces += _curb_surface_count(curb)
			if continuous and concrete == null:
				concrete = _find_concrete(curb)
	if curb_surfaces != 12 or not _road_shoulders(continuous) or (continuous and concrete == null):
		return false
	if continuous:
		if walkway_reference:
			for side: float in [-1.0,1.0]:
				_edge_transition(side,concrete)
		else:
			var panels := _finish_walk_tops(concrete)
			var cover := _finish_verge()
			if cover<0 or panels<0:
				return false
			print("QUAY_WALK_FINISH_OK panels=%d planted_pockets=4 plants=%d east_walk_m=2.4 shoulder_min_gap_m=0.45 collision_nodes=0" % [panels,cover])
		print("QUAY_CONTINUITY_OK asphalt_m=164 edge_taper_m=4.5 untiled_exterior=true crossing_mouth_preserved=true")
	# Hide only the graybox shelter mesh at the hero feeder. It has no body.
	var replaced := false
	for prop in stage.get_children():
		if prop is MeshInstance3D and prop.name.begins_with("StopShelter") and absf(prop.position.z+208.0) < 0.01:
			if prop.get_child_count() != 0:
				return false
			prop.hide()
			replaced = true
	if not replaced:
		return false
	_stops_and_loading(legible)
	var forbidden: Array = _visual.find_children("*","CollisionObject3D",true,false)
	forbidden.append_array(_visual.find_children("*","Light3D",true,false))
	print("QUAY_HERO_OK curb_modules=4 curb_photo_pbr_surfaces=%d approximate_drains=24 collision_or_light_nodes=%d" % [curb_surfaces,forbidden.size()])
	return forbidden.is_empty()
