extends Node3D
## One permanent, opt-in waterfront parcel. SurfaceTool batches are discarded
## after assembly. The deck and parapets cook collision from their actual faces.
const A = preload("res://scripts/tideway_alignment.gd")
const Materials = preload("res://scripts/material_library.gd")
const Fitted = preload("res://scripts/anubis_fitted_dressing.gd")
const Kit = preload("res://scripts/anubis_street_furniture.gd")
const Counter = preload("res://scripts/market_counter.gd")
const Carton = preload("res://scripts/market_carton.gd")
const CONCRETE = "QuayConcrete"
const ROAD = "WearingCourse"
const WALK = "Footway"
const STEEL = "MarineSteel"
const SIGNAL = "PaintedTruss"
const INK = "ReflectiveWhite"
const GOLD = "SafetyOchre"
const GLAZE = "RoofSeams"
const LIGHT = "PierLamps"
const HEIGHT = 1.16
const WALL = .26
const FLOOR = A.TOP
var _batches: Dictionary = {}
const Canopy = preload("res://scripts/tideway_canopy.gd")
var _canopy := "--quay-canopy" in OS.get_cmdline_user_args()

func _ready() -> void:
	var pavement := get_node("../../PhotoRoadNetwork/DryPhotographicAsphalt") as MeshInstance3D
	var lamp := StandardMaterial3D.new()
	lamp.emission_enabled = true
	lamp.emission = Color("ffe0af")
	lamp.emission_energy_multiplier = 2.3
	var finishes := {
		LIGHT:lamp,
		ROAD:pavement.material_override,
		WALK:Materials.surface("PHOTO_SIDEWALK",Color("859798")),
		CONCRETE:Materials.surface("CONCRETE",Color("778589")),
		STEEL:Materials.surface("METAL",Color("40545c")),
		SIGNAL:Materials.surface("METAL",Color("ce5736")),
		GLAZE:Materials.surface("METAL",Color("71928f")),
		INK:Materials.surface("CONCRETE",Color("e3e6d7")),
		GOLD:Materials.surface("CONCRETE",Color("ebb74d")),
	}
	if _canopy:
		finishes.merge(Canopy.finishes())
	for key: String in finishes:
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batches[key] = batch
	_build_loop()
	_build_landing()
	_build_lighting()
	_build_market_link()
	for key: String in finishes:
		var batch: SurfaceTool = _batches[key]
		batch.generate_tangents()
		batch.index()
		var view := MeshInstance3D.new()
		view.name = key
		view.mesh = batch.commit()
		view.material_override = finishes[key]
		add_child(view)
		if key in [ROAD,WALK,CONCRETE,SIGNAL,Canopy.ENAMEL]:
			var solid := StaticBody3D.new()
			solid.name = key+"Collision"
			var shape := CollisionShape3D.new()
			var shell := view.mesh.create_trimesh_shape() as ConcavePolygonShape3D
			shell.backface_collision = true
			shape.shape = shell
			solid.add_child(shape)
			add_child(solid)
	_batches.clear()

func _quad(key: String,a: Vector3,b: Vector3,c: Vector3,d: Vector3, facing: Vector3, crowned := false) -> void:
	var batch: SurfaceTool = _batches[key]
	var normal := (c-a).cross(b-a).normalized()
	var reverse := normal.dot(facing) < 0.0
	if reverse:
		normal = -normal
	var along := (b-a).normalized()
	var across := normal.cross(along)
	for vertex: Vector3 in ([a,d,c,a,c,b] if reverse else [a,b,c,a,c,d]):
		batch.set_normal(normal)
		if key == ROAD:
			batch.set_uv(Vector2(vertex.x,vertex.z)/preload("res://scripts/photo_road_network.gd").TILE_METRES)
			# The two edges of a curved deck follow its actual stations.
			# An open terminal apron has no continuous traffic shoulders.
			var edge := -1.0 if vertex == a or vertex == b else 1.0
			batch.set_uv2(Vector2(edge,1.0) if crowned else Vector2.ZERO)
		else:
			batch.set_uv(Vector2(vertex.dot(along),vertex.dot(across))*.25)
		batch.add_vertex(vertex)

func _band(key: String,s: float,t: float,left: float,right: float,lift := 0.0) -> void:
	var up := Vector3.UP*lift
	_quad(key,A.point(s,left)+up,A.point(t,left)+up,A.point(t,right)+up,A.point(s,right)+up,Vector3.UP,key == ROAD)

func _parapet(p: Vector3,q: Vector3,outward: Vector3, end_out := Vector3.ZERO) -> void:
	var top := Vector3.UP*HEIGHT
	var inner := -outward*WALL
	var far := inner if end_out == Vector3.ZERO else -end_out*WALL
	var heel := Vector3.DOWN*.68
	_quad(CONCRETE,p+heel,q+heel,q+top,p+top,outward)
	_quad(CONCRETE,p+inner,q+far,q+far+top,p+inner+top,-outward)
	_quad(CONCRETE,p+top,q+top,q+top+far,p+top+inner,Vector3.UP)
	var trim := inner*1.018
	_quad(GOLD,p+trim+top*.77,q+far*1.018+top*.77,q+far*1.018+top*.84,p+trim+top*.84,-outward)

func _girder(key: String,p: Vector3,q: Vector3,radius: float,depth: float) -> void:
	var axis := (q-p).normalized()
	var side := axis.cross(Vector3.UP if absf(axis.y)<.98 else Vector3.RIGHT).normalized()
	var normal := axis.cross(side)
	var profile := [side*radius+normal*depth,-side*radius+normal*depth,
		-side*radius-normal*depth,side*radius-normal*depth]
	for i in 4:
		var a: Vector3 = profile[i]
		var b: Vector3 = profile[(i+1)%4]
		_quad(key,p+a,p+b,q+b,q+a,a+b)
	_quad(key,p+profile[0],p+profile[1],p+profile[2],p+profile[3],-axis)
	_quad(key,q+profile[0],q+profile[1],q+profile[2],q+profile[3],axis)

func _build_loop() -> void:
	var steps := A.stations()
	for i in range(steps.size()-1):
		var a := float(steps[i])
		var b := float(steps[i+1])
		var mid := (a+b)*.5
		_band(ROAD,a,b,-A.HALF_ROAD,A.HALF_ROAD)
		for sign_value: float in [-1.0,1.0]:
			_band(WALK,a,b,sign_value*A.HALF_ROAD,sign_value*A.EDGE)
			_band(GOLD,a,b,sign_value*3.83,sign_value*3.94,.009)
			if sign_value > 0 and mid > A.CROWN and mid < A.CROWN+A.WHARF:
				continue
			var p := A.point(a,sign_value*A.EDGE)
			var q := A.point(b,sign_value*A.EDGE)
			_parapet(p,q,A.point(a,sign_value)-A.point(a),A.point(b,sign_value)-A.point(b))
		if posmod(i,6) < 3 and absf(mid-A.LENGTH*.5)>2.3:
			_band(INK,a,b,-.068,.068,.010)
		# Flat crossing on the crown connects the two walks to the dock shed.
		if absf(mid-A.LENGTH*.5) < 2.0:
			for j in 9:
				_band(INK,a,b,-3.55+j*.83,-3.10+j*.83,.012)
		var drop := Vector3.DOWN*.66
		_quad(CONCRETE,A.point(a,-A.EDGE)+drop,A.point(a,A.EDGE)+drop,
			A.point(b,A.EDGE)+drop,A.point(b,-A.EDGE)+drop,Vector3.DOWN)
	# Pairs of landing piles support transverse caps every 10 metres.
	for i in range(1,21):
		var s := A.LENGTH*i/21.0
		_girder(STEEL,A.point(s,-6.6)-Vector3.UP*.72,A.point(s,6.6)-Vector3.UP*.72,.38,.24)
		for offset: float in [-4.65,4.65]:
			var post := A.point(s,offset)
			_girder(STEEL,Vector3(post.x,-3.5,post.z),post-Vector3.UP*.70,.37,.37)
	# The legacy X=0 and X=-58 roadheads stay flat at the foundation datum.
	for x: float in A.GATES:
		# Keep the intersection's original stop bar and zebra.
		# Raise collision inside the existing asphalt, leaving its art untouched.
		var near := Vector3(x-A.EDGE,-.08,A.MOUTH_Z+4.0)
		var far := Vector3(x-A.EDGE,A.BASE,A.MOUTH_Z)
		var span := Vector3.RIGHT*A.EDGE*2.0
		var ramp := ConcavePolygonShape3D.new()
		ramp.set_faces(PackedVector3Array([near,far,far+span,near,far+span,near+span]))
		ramp.backface_collision = true
		var body := StaticBody3D.new()
		body.name = "ShoreRamp_%d" % x
		var collision := CollisionShape3D.new()
		collision.shape = ramp
		body.add_child(collision)
		add_child(body)
		var sign_center := Vector3(x+10.4,2.47,-245.4)
		_girder(SIGNAL,sign_center-Vector3.RIGHT*3.4,sign_center+Vector3.RIGHT*3.4,.12,.55)
		_sign("TIDEWAY   /   PIER  04",sign_center+Vector3.BACK*.13,0.0)
		for side: float in [-2.6,2.6]:
			var post := sign_center+Vector3.RIGHT*side
			_girder(STEEL,post-Vector3.UP,post,.08,.08)

func _build_landing() -> void:
	var x0 := A.WEST_X+A.RADIUS
	var x1 := -A.RADIUS
	var front := A.HIGH_Z-A.EDGE
	var back := front-A.APRON
	var p := Vector3(x0,FLOOR,front)
	var q := Vector3(x1,FLOOR,front)
	var r := Vector3(x1,FLOOR,back)
	var t := Vector3(x0,FLOOR,back)
	_quad(WALK,p,q,r,t,Vector3.UP)
	var drop := Vector3.DOWN*.66
	_quad(CONCRETE,p+drop,q+drop,r+drop,t+drop,Vector3.DOWN)
	_parapet(q,r,Vector3.RIGHT)
	_parapet(r,t,Vector3.FORWARD)
	_parapet(t,p,Vector3.LEFT)
	# Close the two inside returns between straight apron and curved guard.
	# Match the 260 mm wall sections instead of leaving their ends open.
	for corner: Vector3 in [p,q]:
		var edge := Vector3.RIGHT if corner == p else Vector3.LEFT
		var a := corner+edge*WALL
		var b := corner+Vector3.BACK*WALL
		_quad(CONCRETE,a,b,b+Vector3.UP*HEIGHT,a+Vector3.UP*HEIGHT,edge+Vector3.BACK)
		var cap: SurfaceTool = _batches[CONCRETE]
		for v: Vector3 in ([corner,a,b] if corner == p else [corner,b,a]):
			cap.set_normal(Vector3.UP)
			cap.set_uv(Vector2(v.x,v.z)*.25)
			cap.add_vertex(v+Vector3.UP*HEIGHT)
	for x: float in [-38,-29,-20]:
		_girder(STEEL,Vector3(x,FLOOR-.74,front+2),Vector3(x,FLOOR-.74,back),.35,.26)
		for z: float in [front-1,back+1]:
			_girder(STEEL,Vector3(x,-3.5,z),Vector3(x,FLOOR-.71,z),.34,.34)
	# Repeated portal frames, roof purlins and a high, open sight line to the cranes.
	var z0 := front-1.8
	var z1 := back+1.8
	var ridge := (z0+z1)*.5
	for x: float in [-37,-32,-26,-21]:
		var crown := Vector3(x,FLOOR+5.8,ridge)
		for z: float in [z0,z1]:
			var foot := Vector3(x,FLOOR,z)
			var eave := foot+Vector3.UP*3.7
			_girder(SIGNAL,foot,eave,.118,.118)
			_girder(SIGNAL,eave,crown,.105,.139)
			_girder(SIGNAL,eave-Vector3.UP*.94,eave.lerp(crown,.30),.077,.072)
		_girder(SIGNAL,Vector3(x,FLOOR+3.66,z0),Vector3(x,FLOOR+3.66,z1),.08,.08)
	for z: float in [z0,z1]:
		var gable := Vector3(-37.6,FLOOR+5.93,ridge)
		var eave := Vector3(-37.6,FLOOR+3.83,z)
		var span := Vector3.RIGHT*17.2
		_quad(SIGNAL,eave,eave+span,gable+span,gable,Vector3.UP)
		_quad(STEEL,eave,eave+span,gable+span,gable,Vector3.DOWN)
		_girder(GLAZE,eave,eave+span,.090,.116)
		for j in range(21):
			var shift := Vector3.RIGHT*(j*.85)
			_girder(GLAZE,eave+shift,gable+shift,.024,.027)
	_girder(GLAZE,Vector3(-37.6,FLOOR+5.94,ridge),Vector3(-20.4,FLOOR+5.94,ridge),.09,.09)
	# The central six metre opening and the seaward promenade stay clear.
	for x: float in [-34.5,-23.5]:
		# Open sides admit hand trucks. Slatted wind screens occupy the rear
		# two bays only, leaving a clear view through the central portal.
		for j in 11:
			var louvre := Vector3(x-2.48,FLOOR+.22+j*.23,z1)
			_girder(SIGNAL,louvre,louvre+Vector3.RIGHT*4.96,.046,.083)
		var fascia := Vector3(x,FLOOR+2.95,z0)
		_girder(SIGNAL,fascia-Vector3.RIGHT*2.42,fascia+Vector3.RIGHT*2.42,.092,.29)
		if not _canopy:
			_sign("01   DISPATCH" if x < -29 else "02   RECEIVING",fascia+Vector3.BACK*.10,0.0)
		var table := Counter.new()
		table.name = "DispatchCounter" if x < -29 else "LandingCounter"
		table.stock_variant = 1 if x < -29 else 0
		table.position = Vector3(x,FLOOR,ridge)
		add_child(table)
		for z: float in [z0+1.4,z1-1.4]:
			var carton := Carton.new()
			carton.position = Vector3(x-1.45,FLOOR,z)
			carton.delivery_variant = 1 if z > ridge else 0
			add_child(carton)
	for x: float in [-38.8,-19.2]:
		Fitted.place(self,"LandingPlanter",Kit.PLANTER[0],"planter-2",Vector3(1.3,1.1,1.3),Vector3(x,FLOOR,ridge),true)
	for x: float in [-32,-26]:
		Fitted.place(self,"QuayBollard",Kit.BOLLARD[0],"bollard-1",Vector3(.42,1.08,.42),Vector3(x,FLOOR,front-.32),true)
	_girder(SIGNAL,Vector3(-32,FLOOR+3.26,z0),Vector3(-26,FLOOR+3.26,z0),.12,.40)
	if _canopy:
		Canopy.install(self,FLOOR,z0,ridge)
	else:
		_sign("TIDEWAY   /   LANDING  04",Vector3(-29,FLOOR+3.26,z0+.128),0.0)
	_sign("NORTH QUAY   •   EXCHANGE",Vector3(-29,FLOOR+3.26,z0-.128),PI)

func _build_lighting() -> void:
	# The parapet carries the lamp feet. A short arm and brace keep the
	# luminaires outside the truck envelope. No per-pole dynamic lights.
	for station: float in [8,34,60,84,A.LENGTH-84,A.LENGTH-60,A.LENGTH-34,A.LENGTH-8]:
		var foot := A.point(station,6.87)+Vector3.UP*HEIGHT
		var inward := A.point(station)-A.point(station,1)
		var apex := foot+Vector3.UP*3.8
		var tip := apex+inward*1.68
		_girder(STEEL,foot-Vector3.UP*.08,foot+Vector3.UP*.33,.11,.11)
		_girder(STEEL,foot,apex,.064,.064)
		_girder(STEEL,apex,tip,.064,.064)
		_girder(STEEL,apex-Vector3.UP*.79,apex+inward*.8,.035,.035)
		_girder(STEEL,tip-inward*.65,tip+inward*.24,.19,.095)
		_girder(LIGHT,tip-inward*.58-Vector3.UP*.10,tip+inward*.17-Vector3.UP*.10,.145,.019)
	# Two local work lights below the trusses. Limit range and omit shadows.
	for x: float in [-34.5,-23.5]:
		var lamp := Vector3(x,FLOOR+3.5,-339.5)
		_girder(STEEL,lamp-Vector3.RIGHT*2.5,lamp+Vector3.RIGHT*2.5,.11,.08)
		_girder(LIGHT,lamp-Vector3.RIGHT*1.4-Vector3.UP*.08,lamp+Vector3.RIGHT*1.4-Vector3.UP*.08,.089,.02)
		var work := OmniLight3D.new()
		work.position = lamp-Vector3.UP*.20
		work.omni_range = 4.6
		work.light_color = Color("ffdcac")
		work.light_energy = 1.25
		work.distance_fade_enabled = true
		work.distance_fade_begin = 32.0
		work.distance_fade_length = 14.0
		add_child(work)

func _build_market_link() -> void:
	# A painted shoulder sweeps from the market to the existing west zebra.
	# Stop short of the existing stop bars and leave the entire lane clear.
	for i in 18:
		var p := Vector3(-4.84-smoothstep(10,18,i)*4.46,.045,-201-i)
		var q := Vector3(-4.84-smoothstep(10,18,i+1)*4.46,.045,-202-i)
		var width := Vector3.RIGHT*.12
		_quad(GOLD,p,p+width,q+width,q,Vector3.UP)
	# Surface markers on the inherited slab, two interrupted lines around
	# the aisle. The signal masts and the market door remain untouched.
	for side: float in [-1.0,1.0]:
		for i in 4:
			var p := Vector3(-14.2+1.45*i,.153,-203+side*1.45)
			_quad(GOLD,p,p+Vector3.RIGHT,p+Vector3(1,0,.10),p+Vector3.BACK*.10,Vector3.UP)

func _sign(caption: String, at: Vector3, yaw: float) -> void:
	var sign := Label3D.new()
	sign.text = caption
	sign.position = at
	sign.rotation.y = yaw
	sign.pixel_size = .008
	sign.font_size = 48
	sign.outline_size = 4
	sign.modulate = Color("fff1ca")
	sign.visibility_range_end = 105.0
	add_child(sign)
