extends Node3D
## Fixed first service-alley vertical slice, at the existing two-building parcel.
const PILOT_BLOCK = preload("res://scripts/world_plan.gd").BRICKWATER
const Frontage = preload("res://scripts/brickwater_business_frontage.gd")
const Atmosphere = preload("res://scripts/brickwater_atmosphere.gd")
const SurfacePass = preload("res://scripts/brickwater_surface_pass.gd")
const Architecture = preload("res://scripts/brickwater_alley_architecture.gd")
const Repair = preload("res://scripts/brickwater_storefront.gd")
const ServiceProps = preload("res://scripts/brickwater_service_props.gd")
const Maps = preload("res://scripts/material_library.gd")
const CABINET = preload("res://assets/models/polyhaven/utility_box_01/utility_box_01.gltf")
const TRASH = preload("res://assets/models/polyhaven/metal_trash_can/metal_trash_can.gltf")
const HVAC = preload("res://assets/models/polyhaven/exterior_aircon_unit/exterior_aircon_unit.gltf")
const NOTICE = preload("res://assets/models/nightgrid/brickwater_alley/waste_notice.svg")
const PBR = "res://assets/pbr/polyhaven/"
const AnubisReview = preload("res://scripts/anubis_prop_review.gd")
const FLOOR_Y = 0.14
const FOUNDATION_Y = -0.08
const START_Z = -12.0
const END_Z = 8.0
var left_wall := -2.65
var right_wall := 2.65
static var _metal: StandardMaterial3D
static var _lid: StandardMaterial3D
static var _notice_material: StandardMaterial3D
static var _dumpster_mesh: ArrayMesh
static var _lid_mesh: ArrayMesh
var _floor: StaticBody3D
var _pavement: MeshInstance3D
var _shift: RefCounted

func set_night_factor(value: float) -> void:
	if _shift: _shift.set_night_factor(value)
	_pavement.set_instance_shader_parameter("neon_night", smoothstep(0.3, 0.85, value))
	var atmosphere := get_node_or_null("StreetAtmosphere")
	if atmosphere != null:
		atmosphere.set_night_factor(value)
	var props := get_node_or_null("AuthoredStreetProps")
	if props != null:
		props.set_night_factor(value)

func configure(left:float,right:float)->void:
	left_wall=left
	right_wall=right

func _ready()->void:
	assert(right_wall-left_wall>=4.0)
	_build_floor()
	var repair := Repair.new()
	repair.name = "NightShiftRepairs"
	repair.position = Vector3(left_wall, Repair.FLOOR_Y, Repair.DOOR_Z)
	add_child(repair)

func install_ground_dressing() -> void:
	_build_dumpster()
	_build_services()
	_install_reused_props()
	var props := ServiceProps.new()
	props.name = "AuthoredStreetProps"
	props.configure(left_wall, right_wall, FLOOR_Y)
	add_child(props)

func install_upper_dressing() -> void:
	var architecture := Architecture.new()
	architecture.name = "AuthoredUpperArchitecture"
	architecture.configure(left_wall, right_wall)
	add_child(architecture)

func install_repair_workshop() -> void:
	$NightShiftRepairs.install_art()

func install_lighting_and_signage() -> void:
	var surfaces := SurfacePass.new()
	surfaces.name = "AlleySurfacePass"
	surfaces.configure(left_wall, right_wall)
	add_child(surfaces)
	var atmosphere := Atmosphere.new()
	atmosphere.name = "StreetAtmosphere"
	atmosphere.configure(left_wall, right_wall, FLOOR_Y)
	add_child(atmosphere)
	var frontage := Frontage.new()
	frontage.name = "BusinessFrontage"
	frontage.configure(left_wall, right_wall)
	add_child(frontage)
	if is_equal_approx(left_wall,-2.65) and is_equal_approx(right_wall,3.05):
		_shift = preload("res://scripts/brickwater_shift.gd").new()
		_shift.install(self,_pavement)

func _view(parent:Node3D, label:String, mesh:Mesh, at:Vector3, material:Material)->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.name=label
	node.mesh=mesh
	node.position=at
	node.material_override=material
	parent.add_child(node)
	return node

func _photo_metal(tint:Color)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_texture=load(PBR+"blue_metal_plate_diffuse_2k.jpg")
	m.normal_texture=load(PBR+"blue_metal_plate_nor_gl_2k.png")
	m.roughness_texture=load(PBR+"blue_metal_plate_rough_2k.png")
	m.normal_enabled=true
	m.normal_scale=0.65
	m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.metallic=0.58
	m.roughness=1.0
	m.albedo_color=tint
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _plate(parent:Node3D,label:String,at:Vector3,size:Vector3,material:Material)->MeshInstance3D:
	var mesh:=BoxMesh.new()
	mesh.size=size
	return _view(parent,label,mesh,at,material)

func _floor_segment(z0:float,z1:float,y0:float,y1:float,lo:float,hi:float)->void:
	var points:=PackedVector3Array()
	for x in [lo,hi]:
		points.append(Vector3(x,y0,z0))
		points.append(Vector3(x,y1,z1))
		points.append(Vector3(x,-0.18,z0))
		points.append(Vector3(x,-0.18,z1))
	var shape:=ConvexPolygonShape3D.new()
	shape.points=points
	var collider:=CollisionShape3D.new()
	collider.shape=shape
	_floor.add_child(collider)

func _build_floor()->void:
	# Match the global sidewalk top instead of the old raised visual-only strip.
	# One-metre approach slopes meet the real foundation; no tall vertical ledge.
	var lo:=left_wall+0.04
	var hi:=right_wall-0.04
	_floor=StaticBody3D.new()
	_floor.name="AlleyWalkableFloor"
	add_child(_floor)
	_floor_segment(START_Z,END_Z,FLOOR_Y,FLOOR_Y,lo,hi)
	_floor_segment(START_Z-1.0,START_Z,FOUNDATION_Y,FLOOR_Y,lo,hi)
	_floor_segment(END_Z,END_Z+1.0,FLOOR_Y,FOUNDATION_Y,lo,hi)
	var mesh:=PlaneMesh.new()
	mesh.size=Vector2(hi-lo,END_Z-START_Z)
	var center:=Vector3((lo+hi)*0.5,FLOOR_Y+0.002,(START_Z+END_Z)*0.5)
	_pavement = _view(self,"PhotographicAlleyPavement",mesh,center,SurfacePass.pavement_material())
	_pavement.set_instance_shader_parameter("repair_plane",
		Vector3(left_wall + 0.61, Frontage.BLADE_HEIGHT, Frontage.REPAIR_Z) - center)
	_pavement.set_instance_shader_parameter("laundry_plane",
		Vector3(right_wall - 0.61, Frontage.BLADE_HEIGHT, Frontage.LAUNDRY_Z) - center)
	var approach := Maps.surface("PHOTO_SIDEWALK", Color("68645e"))
	_pave_approach("SouthApproach", lo, hi, START_Z - 1.0, START_Z, FOUNDATION_Y, FLOOR_Y, approach)
	_pave_approach("NorthApproach", lo, hi, END_Z, END_Z + 1.0, FLOOR_Y, FOUNDATION_Y, approach)

func _pave_approach(label: String, lo: float, hi: float, z0: float, z1: float,
		y0: float, y1: float, material: Material) -> void:
	var lift := 0.002
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(builder, Vector3(lo, y0 + lift, z0), Vector3(hi, y0 + lift, z0),
		Vector3(hi, y1 + lift, z1), Vector3(lo, y1 + lift, z1))
	builder.generate_normals()
	builder.generate_tangents()
	_view(self, label, builder.commit(), Vector3.ZERO, material)

static func _ring(x:float,z:float,y:float,bevel:float)->PackedVector3Array:
	return PackedVector3Array([Vector3(-x+bevel,y,-z),Vector3(x-bevel,y,-z),
		Vector3(x,y,-z+bevel),Vector3(x,y,z-bevel),Vector3(x-bevel,y,z),
		Vector3(-x+bevel,y,z),Vector3(-x,y,z-bevel),Vector3(-x,y,-z+bevel)])

static func _quad(t:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3)->void:
	for item in [[a,Vector2(0,0)],[b,Vector2(1,0)],[c,Vector2(1,1)],[a,Vector2(0,0)],[c,Vector2(1,1)],[d,Vector2(0,1)]]:
		t.set_uv(item[1])
		t.add_vertex(item[0])

static func _loft(rings:Array[PackedVector3Array])->ArrayMesh:
	var t:=SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri in range(rings.size()-1):
		for i in range(8):
			var j:=(i+1)%8
			_quad(t,rings[ri][i],rings[ri][j],rings[ri+1][j],rings[ri+1][i])
	# Clockwise outward cap at top, inverse at bottom.
	for i in range(1,7):
		for item in [[rings[-1][0],Vector2(0,0)],[rings[-1][i],Vector2(1,0)],[rings[-1][i+1],Vector2(1,1)],
			[rings[0][0],Vector2(0,0)],[rings[0][i+1],Vector2(1,1)],[rings[0][i],Vector2(1,0)]]:
			t.set_uv(item[1])
			t.add_vertex(item[0])
	t.generate_normals()
	t.generate_tangents()
	return t.commit()

func _build_dumpster()->void:
	if _metal==null:
		_metal=_photo_metal(Color("82938a"))
		_lid=_photo_metal(Color("414b50"))
		_notice_material=StandardMaterial3D.new()
		_notice_material.albedo_texture=NOTICE
		_notice_material.roughness=0.86
	var rings:Array[PackedVector3Array]=[_ring(0.56,0.97,0.07,0.08),_ring(0.67,1.10,0.28,0.10),_ring(0.70,1.14,1.18,0.10)]
	var cap:Array[PackedVector3Array]=[_ring(0.71,1.15,1.18,0.10),_ring(0.71,1.15,1.25,0.10),_ring(0.65,1.09,1.35,0.10)]
	if _dumpster_mesh==null:
		_dumpster_mesh=_loft(rings)
		_lid_mesh=_loft(cap)
	# Park against one wall rather than across the entire alley.
	var body:=StaticBody3D.new()
	body.name="ClosedSteelDumpster"
	body.position=Vector3(left_wall+0.79,FLOOR_Y,5.8)
	add_child(body)
	_view(body,"BeveledSteelBody",_dumpster_mesh,Vector3.ZERO,_metal)
	_view(body,"ClosedLid",_lid_mesh,Vector3.ZERO,_lid)
	for hull in [rings,cap]:
		var vertices:=PackedVector3Array()
		for ring in hull:
			vertices.append_array(ring)
		var shape:=ConvexPolygonShape3D.new()
		shape.points=vertices
		var collider:=CollisionShape3D.new()
		collider.shape=shape
		body.add_child(collider)
	for z in [-0.78,0.0,0.78]:
		_plate(body,"PressedSteelRib",Vector3(0.695,0.72,z),Vector3(0.055,0.77,0.075),_metal)
	for z in [-0.85,0.85]:
		for x in [-0.46,0.46]:
			var wheel:=CylinderMesh.new()
			wheel.top_radius=0.105
			wheel.bottom_radius=0.105
			wheel.height=0.105
			wheel.radial_segments=16
			wheel.rings=1
			var v:=_view(body,"Caster",wheel,Vector3(x,0.11,z),_lid)
			v.rotation.z=PI*0.5
	var sign_mesh:=QuadMesh.new()
	sign_mesh.size=Vector2(0.52,0.25)
	var sign:=_view(body,"MountedWasteNotice",sign_mesh,Vector3(0.708,0.80,-0.38),_notice_material)
	sign.rotation.y=PI*0.5

func _collect(node:Node,meshes:Array[MeshInstance3D])->void:
	if node is MeshInstance3D:
		meshes.append(node)
	for child in node.get_children():
		_collect(child,meshes)

func _build_services()->void:
	# High wall-mounted equipment leaves a 2.9m pedestrian head clearance.
	var source:=HVAC.instantiate() as Node3D
	source.name="ScannedWallHVAC"
	add_child(source)
	var meshes:Array[MeshInstance3D]=[]
	_collect(source,meshes)
	for i in range(meshes.size()):
		meshes[i].visible=i==1
		meshes[i].position=Vector3.ZERO
	source.scale=Vector3.ONE*0.85
	source.rotation.y=PI*0.5
	source.position=Vector3(left_wall+0.30,3.9,-6.0)
	# Shared photo steel for a grounded drain cover, nearly flush to pavement.
	var drain:=_plate(self,"FlushDrainCover",Vector3(right_wall-0.28,FLOOR_Y+0.008,-3.0),Vector3(0.32,0.015,0.72),_lid)
	drain.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if OS.has_environment(AnubisReview.ROOT_ENV):
		var view := MeshInstance3D.new()
		var up := Vector3(0.78, 0.0, 0.63).normalized()
		var orientation := Basis(up.cross(Vector3.UP), up, Vector3.UP).transposed()
		if AnubisReview.fitted(view, "grate.glb", "1486035560197b2c705f28f537f87d443d159821e8d9267b0fe734179bf7eccd",
				orientation, Vector3(0.32, 0.021, 0.72), Vector3(drain.position.x, FLOOR_Y - 0.004, drain.position.z)):
			view.name = "AnubisDrainReview"
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(view)
			drain.hide()
		else:
			view.free()
	for i in range(7):
		_plate(self,"DrainSlot",Vector3(right_wall-0.28,FLOOR_Y+0.017,-3.27+float(i)*0.09),Vector3(0.25,0.005,0.035),_lid)

func _install_reused_props()->void:
	# Reuse the exact imported resources from Central Exchange. No second
	# copy of their glTF, buffers or textures. Place at opposite-wall sites
	# clear of the dumpster and conduit risers.
	_place_scan("ReusedPowerCabinet",CABINET,Vector3(right_wall-0.24,FLOOR_Y,-9.8),-PI*0.5,false)
	_place_scan("ReusedRustedWasteCan",TRASH,Vector3(right_wall-0.46,FLOOR_Y,1.9),PI*0.5,true)

func _place_scan(label:String,source:PackedScene,at:Vector3,yaw:float,trash:bool)->void:
	var body:=StaticBody3D.new()
	body.name=label
	body.position=at
	body.rotation.y=yaw
	add_child(body)
	var imported:=source.instantiate() as Node3D
	body.add_child(imported)
	var meshes:Array[MeshInstance3D]=[]
	_collect(imported,meshes)
	assert(meshes.size()==(8 if trash else 1))
	for mesh in meshes:
		if trash:
			var rust:=str(mesh.name).to_lower().contains("rust")
			mesh.visible=rust
			mesh.position.x+=0.5 if rust else -0.5
	var collider:=CollisionShape3D.new()
	collider.name="MeasuredScanCollider"
	var shape:=BoxShape3D.new()
	# Measured upstream bounds, copied by resource rather than asset bytes;
	# trash body covers the reachable barrel, cabinet body covers the shell.
	shape.size=Vector3(0.61,0.90,0.55) if trash else Vector3(0.52,1.12,0.43)
	collider.shape=shape
	collider.position.y=shape.size.y*0.5
	if not trash:
		collider.position.z=0.006
	body.add_child(collider)
