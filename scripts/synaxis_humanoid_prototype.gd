extends RefCounted
## Original curved composite demonstrators. Rigid details are merged by
## material within each moving pivot; animation never changes mesh topology.
static var _meshes: Dictionary={}
static var _materials: Dictionary={}
const PROFILE=[Vector3(-.50,.18,.22),Vector3(-.44,.65,.70),Vector3(-.27,.90,.93),Vector3(.06,1,1),Vector3(.30,.94,.88),Vector3(.44,.63,.61),Vector3(.50,.18,.22)]

static func _material(key:String) -> StandardMaterial3D:
	if not _materials.has(key):
		var m:=StandardMaterial3D.new()
		m.albedo_color=Color({"white":"d5dad7","industrial":"a5b4b6","graphite":"252c31","alloy":"88979e","rubber":"14191d","optical":"142c38","cyan":"65bac0","amber":"d5a75c"}[key])
		m.roughness=.35 if key in ["white","industrial","alloy"] else .68
		if key in ["white","industrial","optical"]:
			m.clearcoat_enabled=true
			m.clearcoat=.24
		if key=="alloy":
			m.metallic=.78
		if key=="optical":
			m.roughness=.13
		if key in ["cyan","amber"]:
			m.emission_enabled=true
			m.emission=m.albedo_color
			m.emission_energy_multiplier=.65
		_materials[key]=m
	return _materials[key]

static func _point(r:Vector3,a:float) -> Vector3:
	return Vector3(cos(a)*r.y*.5,r.x,sin(a)*r.z*.5)

static func _lathe() -> ArrayMesh:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in range(PROFILE.size()-1):
		for i in 32:
			for pair: Vector2i in [Vector2i(ring,i),Vector2i(ring,i+1),Vector2i(ring+1,i+1),Vector2i(ring,i),Vector2i(ring+1,i+1),Vector2i(ring+1,i)]:
				var a: float=TAU*float(pair.y)/32.0
				var p:Vector3=PROFILE[pair.x]
				var v:=_point(PROFILE[mini(pair.x+1,PROFILE.size()-1)],a)-_point(PROFILE[maxi(0,pair.x-1)],a)
				var tangent:=Vector3(-sin(a)*p.y*.5,0,cos(a)*p.z*.5)
				tool.set_normal(v.cross(tangent).normalized())
				tool.set_uv(Vector2(pair.y/32.0,p.x+.5))
				tool.add_vertex(_point(p,a))
	for cap: int in [0,PROFILE.size()-1]:
		for i in 32:
			var p:Vector3=PROFILE[cap]
			var vertices:Array[Vector3]=[Vector3(0,p.x,0),_point(p,TAU*i/32.0),_point(p,TAU*(i+1)/32.0)]
			if cap==0:
				vertices.reverse()
			for at in vertices:
				tool.set_normal(Vector3.DOWN if cap==0 else Vector3.UP)
				tool.set_uv(Vector2(at.x+.5,at.z+.5))
				tool.add_vertex(at)
	tool.index()
	return tool.commit()

static func _mesh(shape:String) -> Mesh:
	if not _meshes.has(shape):
		if shape=="shell":
			_meshes[shape]=_lathe()
		elif shape=="joint":
			var sphere:=SphereMesh.new()
			sphere.radius=.5
			sphere.height=1.0
			sphere.radial_segments=24
			sphere.rings=12
			_meshes[shape]=sphere
		else:
			var cyl:=CylinderMesh.new()
			cyl.top_radius=.5
			cyl.bottom_radius=.5
			cyl.height=1.0
			cyl.radial_segments=24
			_meshes[shape]=cyl
	return _meshes[shape]

static func _piece(g:Dictionary,key:String,shape:String,at:Vector3,size:Vector3,euler:=Vector3.ZERO) -> void:
	if not g.has(key):
		g[key]=[]
	g[key].append([_mesh(shape),Transform3D(Basis.from_euler(euler).scaled_local(size),at)])

static func _finish(parent:Node3D,g:Dictionary) -> void:
	for key:String in g:
		var tool:=SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row:Array in g[key]:
			tool.append_from(row[0],0,row[1])
		tool.set_material(_material(key))
		var view:=MeshInstance3D.new()
		view.name="Rigid_"+key
		view.mesh=tool.commit()
		view.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC
		view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(view)

static func _pivot(parent:Node3D,id:String,at:Vector3) -> Node3D:
	var n:=Node3D.new()
	n.name=id
	n.position=at
	parent.add_child(n)
	return n

static func _actuator(g:Dictionary,size:float,side:float) -> void:
	_piece(g,"graphite","joint",Vector3.ZERO,Vector3.ONE*size)
	_piece(g,"alloy","rotary",Vector3(side*size*.40,0,0),Vector3(size*.74,size*.22,size*.74),Vector3(0,0,PI*.5))
	_piece(g,"rubber","rotary",Vector3(side*size*.53,0,0),Vector3(size*.39,size*.09,size*.39),Vector3(0,0,PI*.5))

static func build(parent:Node3D,id:String,at:Vector3,heavy:bool) -> Dictionary:
	var root:=_pivot(parent,id,at)
	var shell: String="industrial" if heavy else "white"
	var signal_key: String="amber" if heavy else "cyan"
	var width:float=.47 if heavy else .40
	var torso:=_pivot(root,"Torso",Vector3(0,1.20,0))
	var g:Dictionary={}
	_piece(g,"graphite","shell",Vector3(0,.065,0),Vector3(width,.48,.26))
	_piece(g,shell,"shell",Vector3(0,.105,-.055),Vector3(width*.98,.42,.23))
	_piece(g,shell,"shell",Vector3(0,.08,.09),Vector3(width*.81,.38,.15))
	_piece(g,"graphite","shell",Vector3(0,-.19,0),Vector3(.21,.15,.19))
	_piece(g,"alloy","rotary",Vector3(0,-.21,0),Vector3(.18,.048,.18))
	_piece(g,"alloy","rotary",Vector3(0,.30,0),Vector3(.12,.10,.12))
	_piece(g,"graphite","shell",Vector3(0,.13,-.174),Vector3(.17,.10,.035))
	_piece(g,signal_key,"shell",Vector3(0,.145,-.195),Vector3(.105,.022,.012))
	_finish(torso,g)
	g={}
	_piece(g,"graphite","shell",Vector3(0,.92,0),Vector3(.31,.21,.22))
	_piece(g,shell,"shell",Vector3(0,.93,-.076),Vector3(.29,.17,.13))
	_finish(root,g)
	var arms:Array[Node3D]=[]
	var elbows:Array[Node3D]=[]
	for side in [-1.0,1.0]:
		var suffix:String="L" if side<0 else "R"
		var hip:=_pivot(root,"Hip"+suffix,Vector3(side*(.133 if heavy else .114),.875,0))
		g={}
		_actuator(g,.17,side)
		_piece(g,"graphite","shell",Vector3(0,-.20,0),Vector3(.13,.33,.14))
		_piece(g,shell,"shell",Vector3(0,-.19,-.027),Vector3(.17,.34,.18))
		_piece(g,"alloy","rotary",Vector3(side*.055,-.20,.065),Vector3(.055,.21,.055))
		_finish(hip,g)
		var knee:=_pivot(hip,"Knee",Vector3(0,-.405,0))
		g={}
		_actuator(g,.15,side)
		_piece(g,"graphite","shell",Vector3(0,-.16,0),Vector3(.105,.31,.13))
		_piece(g,shell,"shell",Vector3(0,-.19,-.03),Vector3(.14,.29,.16))
		_piece(g,"alloy","rotary",Vector3(0,-.17,.068),Vector3(.045,.21,.045))
		_finish(knee,g)
		var ankle:=_pivot(knee,"Ankle",Vector3(0,-.355,0))
		g={}
		_actuator(g,.10,side)
		_piece(g,"rubber","shell",Vector3(0,-.080,-.048),Vector3(.145,.068,.28))
		_piece(g,shell,"shell",Vector3(0,-.045,-.052),Vector3(.14,.082,.27))
		_finish(ankle,g)
		var shoulder:=_pivot(torso,"Shoulder"+suffix,Vector3(side*(width*.5+.042),.235,0))
		shoulder.rotation.z=side*.10
		arms.append(shoulder)
		g={}
		_actuator(g,.175,side)
		_piece(g,shell,"shell",Vector3(0,-.115,-.012),Vector3(.145,.205,.158))
		_piece(g,"graphite","shell",Vector3(0,-.20,.01),Vector3(.10,.13,.11))
		_finish(shoulder,g)
		var elbow:=_pivot(shoulder,"Elbow",Vector3(0,-.285,0))
		elbows.append(elbow)
		g={}
		_actuator(g,.115,side)
		_piece(g,"graphite","shell",Vector3(0,-.126,0),Vector3(.105,.21,.115))
		_piece(g,shell,"shell",Vector3(0,-.116,-.025),Vector3(.14,.19,.14))
		_finish(elbow,g)
		var wrist:=_pivot(elbow,"Wrist",Vector3(0,-.247,0))
		g={}
		_actuator(g,.073,side)
		_piece(g,"graphite","shell",Vector3(0,-.058,0),Vector3(.087,.097,.063))
		_piece(g,shell,"shell",Vector3(0,-.052,-.024),Vector3(.081,.077,.038))
		for digit in 4:
			var x:float=-.032+digit*.021
			_piece(g,"rubber","joint",Vector3(x,-.104,0),Vector3(.017,.019,.019))
			_piece(g,"alloy","shell",Vector3(x,-.127,0),Vector3(.017,.041,.019))
			_piece(g,"graphite","shell",Vector3(x,-.154,-.006),Vector3(.016,.026,.017))
		_piece(g,"alloy","shell",Vector3(-side*.050,-.073,.007),Vector3(.023,.070,.028),Vector3(0,0,-side*.45))
		_finish(wrist,g)
	var head:=_pivot(torso,"HeadGimbal",Vector3(0,.43,0))
	g={}
	_piece(g,shell,"shell",Vector3.ZERO,Vector3(.215,.225,.205))
	_piece(g,"graphite","shell",Vector3(0,.012,-.094),Vector3(.178,.094,.055))
	for side in [-1.0,1.0]:
		_piece(g,"optical","joint",Vector3(side*.043,.018,-.122),Vector3(.041,.036,.021))
		_piece(g,"alloy","rotary",Vector3(side*.106,0,0),Vector3(.065,.025,.065),Vector3(0,0,PI*.5))
	_piece(g,"optical","joint",Vector3(0,-.049,-.104),Vector3(.034,.025,.018))
	_finish(head,g)
	var beacon:=MeshInstance3D.new()
	beacon.name="DiagnosticBeacon"
	beacon.mesh=_mesh("joint")
	beacon.scale=Vector3(.024,.024,.012)
	beacon.position=Vector3(0,.055,-.127)
	beacon.material_override=_material(signal_key)
	beacon.gi_mode=GeometryInstance3D.GI_MODE_DYNAMIC
	beacon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(beacon)
	return {"root":root,"head":head,"arms":arms,"elbows":elbows,"beacon":beacon}
