extends "res://scripts/tideway_pier.gd"
## Connect the existing NorthQuay_PierDeck_02 over the unbroken seawall.
const FITTINGS=preload("res://assets/models/nightgrid/north_slip/tidal.glb")
const STONE="res://assets/models/nightgrid/central_exchange_curb/textures/"
const SHINGLE="res://assets/models/cascadia/"
const FLOOR_BED="BasinFloor"
const Bay=preload("res://scripts/slip_basin.gd")
const UP=Vector3.UP
const LAMP_COLOR=Color("ffe2ba")
const LADDER_COLLIDER="LadderCollision"
var lanterns:=PackedVector3Array()
var service_float:MeshInstance3D
const LADDERS=[-281.,-299.,-316.,-337.]

func _ready() -> void:
	var bed:=StandardMaterial3D.new()
	bed.albedo_texture=load(SHINGLE+"rocky_trail_diff_1k.jpg")
	bed.normal_enabled=true
	bed.normal_texture=load(SHINGLE+"rocky_trail_nor_gl_1k.jpg")
	bed.roughness_texture=load(SHINGLE+"rocky_trail_arm_1k.jpg")
	bed.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	bed.albedo_color=Color("67817a")
	var finishes:={
		LADDER_COLLIDER:null,
		FLOOR_BED:bed,
		WALK:Materials.surface("PHOTO_SIDEWALK",Color("bac5bc")),
		CONCRETE:Materials.surface("CONCRETE",Color("697575")),
		STEEL:Materials.surface("METAL",Color("364750")),
		SIGNAL:Materials.surface("METAL",Color("e65829")),
		GOLD:Materials.surface("METAL",Color("ffbe37"))}
	for key in finishes:
		var batch:=SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batches[key]=batch
	for i in [2,3]:
		# Existing imported quay boxes are visible but originally lacked physics.
		var deck:=get_parent().get_node("NorthQuay_PierDeck_%02d"%i) as MeshInstance3D
		deck.create_trimesh_collision()
		var cap:=StandardMaterial3D.new()
		cap.albedo_texture=load(STONE+"concrete_base_1k.jpg")
		cap.albedo_color=Color("a3a7a2")
		cap.normal_enabled=true
		cap.normal_texture=load(STONE+"concrete_normal_1k.jpg")
		cap.roughness_texture=load(STONE+"concrete_arm_1k.png")
		cap.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		cap.uv1_triplanar=true
		cap.uv1_world_triplanar=true
		cap.uv1_scale=Vector3.ONE*.32
		deck.material_override=cap
		for j in 4:
			var pile:=get_parent().get_node("NorthQuay_Pile_%d_%d"%[i,j]) as MeshInstance3D
			pile.create_trimesh_collision()
	# Physical deep slab, submerged launch apron, quay and seaward boom.
	var l:=Bay.EDGE
	var r:=148.25
	_quad(FLOOR_BED,Vector3(l,Bay.BED,-246),Vector3(r,Bay.BED,-246),Vector3(r,Bay.BED,-380),Vector3(l,Bay.BED,-380),UP)
	_girder(CONCRETE,Vector3(39,-2.36,-246),Vector3(149,-2.36,-246),.22,2.31)
	_girder(CONCRETE,Vector3(41,-2.3,-246),Vector3(41,-2.3,-380),.31,2.31)
	# Timber skirting closes the accessible face down to the basin floor.
	_girder(STEEL,Vector3(l-.11,-2.45,-254),Vector3(l-.11,-2.45,-380),.102,2.04)
	_girder(STEEL,Vector3(l-.11,-2.45,-254),Vector3(41.,-2.45,-254),.102,2.04)
	for z in [-380.,-246.65]:
		_girder(SIGNAL,Vector3(41,-.61,z),Vector3(149,-.61,z),.23,.51)
		for x in range(44,149,6):
			_girder(GOLD,Vector3(x,-.62,z),Vector3(x+.65,-.62,z),.255,.538)
	_girder(SIGNAL,Vector3(148,-.56,-246),Vector3(148,-.56,-255),.19,.56)
	# Keep both protective posts and the lower handrail outside the
	# westbound bus sweep. The crest, seawall and water access stay fixed.
	var approach := Vector3(41,-.079,-237.5)
	var stations: Array[Vector3]=[approach,Vector3(41,2.63,-244.7),Vector3(41,2.63,-246.65),Vector3(41,.16,-254)]
	for i in 3:
		var a:=stations[i]
		var b:=stations[i+1]
		_slab(a,b,Vector3.RIGHT*1.95)
		for s: float in [-1.,1.]:
			var off:=Vector3.RIGHT*1.85*s
			for y in [.51,1.03]:
				_girder(STEEL,a+off+UP*y,b+off+UP*y,.05,.056)
			for j in 5:
				var post:=a.lerp(b,j*.25)+off
				_girder(STEEL,post,post+UP*1.04,.04,.04)
	for s: float in [-1.,1.]:
		var x:=41.+s*1.39
		_girder(CONCRETE,Vector3(x,Bay.BED,-249),Vector3(x,1.71,-249),.22,.31)
		var bollard:=approach+Vector3.RIGHT*s*.81
		_girder(GOLD,bollard,bollard+UP*.96,.099,.099)
	_slab(Vector3(l,.16,Bay.RAMP_Z),Vector3(Bay.RAMP_END,Bay.BED,Bay.RAMP_Z),Vector3.BACK*3.)
	for s: float in [-1.,1.]:
		_girder(GOLD,Vector3(l,.16,Bay.RAMP_Z+s*2.89),Vector3(Bay.RAMP_END,Bay.BED,Bay.RAMP_Z+s*2.89),.07,.03)
	for z in LADDERS:
		for side in [-.45,.45]:
			var top:=Vector3(l+.22,.82,z+side)
			_girder(LADDER_COLLIDER,top,top-UP*3,.045,.045)
			_girder(LADDER_COLLIDER,top,top-Vector3.RIGHT*.6,.045,.045)
			_girder(LADDER_COLLIDER,top-Vector3.RIGHT*.6,top-Vector3.RIGHT*.6-UP*.69,.045,.045)
		for i in 7:
			var v:=Vector3(l+.225,.11-i*.31,z)
			_girder(LADDER_COLLIDER,v-Vector3.BACK*.47,v+Vector3.BACK*.47,.06,.04)
	# Keep pedestrians out of crane work zones.
	for x in [35.42,148.5]:
		_girder(STEEL,Vector3(x,.71,-254),Vector3(x,.71,-380),.095,.57)
	for x in [41.,154.]:
		_girder(STEEL,Vector3(x-5.74,.72,-345),Vector3(x+5.74,.72,-345),.11,.57)
	_panel("NORTH SLIP     /     LAUNCH",Vector3(41,5.41,-244.9),0.)
	_panel("SWIM RAMP    →",Vector3(36,.95,-262),PI*.5)
	for id in Bay.FLEET:
		_panel(Bay.FLEET[id].title,Vector3(37.41,1.27,Bay.FLEET[id].z),PI*.5)
	for z: float in [-258.,-275.,-292.,-309.,-326.]:
		var mast:=Vector3(36.2,.16,z)
		var top:=mast+UP*5.4
		var hood:=top+Vector3.RIGHT*3.6
		_girder(STEEL,mast,top,.074,.074)
		_girder(STEEL,top,hood,.077,.075)
		_girder(STEEL,top-UP*.87,top+Vector3.RIGHT*1.3,.038,.046)
		_girder(SIGNAL,hood,hood+Vector3.RIGHT*1.08,.19,.104)
		var bulb:=OmniLight3D.new()
		bulb.position=hood+Vector3(.54,-.29,0)
		bulb.light_color=LAMP_COLOR
		lanterns.append(bulb.position)
		bulb.light_energy=2.45
		bulb.omni_range=12.5
		bulb.distance_fade_enabled=true
		bulb.distance_fade_begin=48.
		bulb.distance_fade_length=18.
		add_child(bulb)
	for key in finishes:
		var tool: SurfaceTool=_batches[key]
		tool.generate_tangents()
		tool.index()
		var view:=MeshInstance3D.new()
		view.mesh=tool.commit()
		view.material_override=finishes[key]
		view.visible=key!=LADDER_COLLIDER
		add_child(view)
		var body:=StaticBody3D.new()
		body.name=key
		var hit:=CollisionShape3D.new()
		var shape:=view.mesh.create_trimesh_shape() as ConcavePolygonShape3D
		shape.backface_collision=true
		hit.shape=shape
		body.add_child(hit)
		add_child(body)
	_batches.clear()
	_dress_berths()

func _dress_berths() -> void:
	var kit:=FITTINGS.instantiate()
	var finish:=ShaderMaterial.new()
	finish.shader=preload("res://shaders/slip_lining.gdshader")
	finish.set_shader_parameter("aggregate",load(STONE+"concrete_base_1k.jpg"))
	finish.set_shader_parameter("packed_arm",load(STONE+"concrete_arm_1k.png"))
	finish.set_shader_parameter("pores",load(STONE+"concrete_normal_1k.jpg"))
	# Preserve the actual collision skirt and clear all four ladder landings.
	var fascia:=PackedVector3Array()
	for i in 21:
		fascia.append(Vector3(Bay.EDGE,0.,-257.-6.*i))
	var fittings:=PackedVector3Array()
	for z:float in [-267.7,-277.,-286.,-294.,-303.,-311.,-320.,-332.,-342.]:
		fittings.append(Vector3(Bay.EDGE,0.,z))
	var panels:=_instances(kit,"Lining",fascia,0.,148.)
	panels.material_override=finish
	_instances(kit,"Bitts",fittings,0.,42.)
	_instances(kit,"BittsFar",fittings,42.,110.)
	var steps:=PackedVector3Array()
	for z:float in LADDERS:
		steps.append(Vector3(Bay.EDGE,0.,z))
	_instances(kit,"Ladder",steps,0.,105.)
	var housings:=_instances(kit,"Lantern",lanterns,0.,126.)
	var mesh:=housings.multimesh.mesh.duplicate() as Mesh
	for i in mesh.get_surface_count():
		var mat:=mesh.surface_get_material(i)
		if mat.resource_name=="Opal glass":
			var opal:=mat.duplicate() as StandardMaterial3D
			opal.emission_enabled=true
			opal.emission=LAMP_COLOR
			opal.emission_energy_multiplier=3.
			mesh.surface_set_material(i,opal)
	housings.multimesh.mesh=mesh
	# West of the physical pier and outside the rental basin.
	service_float=kit.get_node("Pontoon")
	service_float.owner=null
	service_float.reparent(self,false)
	service_float.position=Vector3(33.62,Bay.SEA,-320.)
	service_float.visibility_range_end=114.
	_instances(kit,"Piles",PackedVector3Array([service_float.position]),0.,114.)
	_armor()
	kit.free()

func _armor() -> void:
	# Two short rock arms beyond the fixed outer boom leave the mouth open.
	# Existing CC0 regional scan. Keep the source mesh and materials immutable.
	var scene:=preload("res://assets/models/cascadia/coast_land_rocks_04_0.glb").instantiate()
	var rock:=scene.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var stone:=StandardMaterial3D.new()
	stone.albedo_texture=preload("res://assets/models/cascadia/coast_land_rocks_04_diff_1k.jpg")
	stone.albedo_color=Color("999e95")
	stone.normal_enabled=true
	stone.normal_texture=preload("res://assets/models/cascadia/coast_land_rocks_04_nor_gl_1k.jpg")
	stone.roughness_texture=preload("res://assets/models/cascadia/coast_land_rocks_04_arm_1k.jpg")
	stone.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	var bounds:=rock.mesh.get_aabb()
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=rock.mesh
	batch.instance_count=16
	for i in 16:
		var span:=5.34+.88*sin(4.36*i)
		var axis:=Basis(UP,i*2.4).scaled(Vector3.ONE*span/maxf(bounds.size.x,bounds.size.z))
		var center:=Vector3(48.+3.21*(i%8) if i<8 else 122.+3.21*(i%8),Bay.SEA+.14+.21*cos(2.2*i),-385.+.63*sin(i))
		batch.set_instance_transform(i,Transform3D(axis,center-axis*bounds.get_center()))
	var view:=MultiMeshInstance3D.new()
	view.name="OuterArmour"
	view.multimesh=batch
	view.material_override=stone
	view.visibility_range_end=250.
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	scene.free()

func _instances(kit:Node,key:String,anchors:PackedVector3Array,start:float,end:float) -> MultiMeshInstance3D:
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=kit.get_node(key).mesh
	batch.instance_count=anchors.size()
	for i in anchors.size():
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,anchors[i]))
	var view:=MultiMeshInstance3D.new()
	view.name=key
	view.multimesh=batch
	view.visibility_range_begin=start
	view.visibility_range_end=end
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	return view

func _slab(a: Vector3,b: Vector3,half: Vector3) -> void:
	_quad(WALK,a-half,b-half,b+half,a+half,UP)
	for sign_x in [-1,1]:
		var side:=half*float(sign_x)
		_quad(STEEL,a+side,b+side,b+side-UP*.17,a+side-UP*.17,side)
	_quad(STEEL,a-half-UP*.17,b-half-UP*.17,b+half-UP*.17,a+half-UP*.17,-UP)

func _panel(title: String,p: Vector3,yaw: float) -> void:
	var along:=Vector3.RIGHT.rotated(UP,yaw)
	var face:=Vector3.BACK.rotated(UP,yaw)
	_girder(STEEL,p-along*1.94,p+along*1.94,.066,.269)
	for s: float in [-1.,1.]:
		var foot:=p+along*1.8*s
		_girder(STEEL,foot,Vector3(foot.x,.16 if yaw!=0. else 2.57,foot.z),.046,.045)
	_sign(title,p+face*.08,yaw)
	var text:=get_child(-1) as Label3D
	text.pixel_size=.0048
