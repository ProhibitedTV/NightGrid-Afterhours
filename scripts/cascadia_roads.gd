extends "res://scripts/tideway_pier.gd"
## Share the quay kit's oriented UV strips, barrier profile and girder stock.
const Graph = preload("res://scripts/cascadia_graph.gd")
const Habitat = preload("res://scripts/cascadia_habitat.gd")
const FILL = "GradedBallast"
const MAST = "NavigationLight"
const UP = Vector3.UP
const Warehouse = preload("res://scripts/crane_gear_warehouse.gd")
const W = Graph.HALF
var graph := Graph.new()
var _finishes := {}
var promenades := preload("res://scripts/arrival_walkers.gd").new()

func _ready() -> void:
	var paving := get_node("../../PhotoRoadNetwork/DryPhotographicAsphalt") as MeshInstance3D
	_finishes = {
		WALK:Materials.surface("PHOTO_SIDEWALK",Color("c3bdae")), ROAD:paving.material_override, CONCRETE:Materials.surface("CONCRETE",Color("78878c")),
		STEEL:Materials.surface("METAL",Color("344954")), SIGNAL:Materials.surface("METAL",Color("d85537")),
		INK:Materials.surface("CONCRETE",Color("ecead9")), GOLD:Materials.surface("CONCRETE",Color("ffc350")),
		LIGHT:_lens("ffdb95"),MAST:_lens("65f3db")}
	_terrain()
	var ballast:=StandardMaterial3D.new()
	ballast.albedo_texture=preload("res://assets/models/cascadia/rocky_trail_diff_1k.jpg")
	ballast.normal_enabled=true
	ballast.normal_texture=preload("res://assets/models/cascadia/rocky_trail_nor_gl_1k.jpg")
	ballast.roughness_texture=preload("res://assets/models/cascadia/rocky_trail_arm_1k.jpg")
	ballast.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	ballast.albedo_color=Color("978d7c")
	_finishes[FILL]=ballast
	for road in graph.roads:
		_corridor(road)
	for id: String in graph.sites:
		if id != Graph.HOME:
			_terminal(id)
	promenades.name="FrontageWalkers"
	add_child(promenades)

func _lens(tint: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.emission_enabled = true
	material.emission = Color(tint)
	material.emission_energy_multiplier = 2.6
	return material

var _populated := {}

func _quad(key: String,a: Vector3,b: Vector3,c: Vector3,d: Vector3,facing: Vector3,crowned := false) -> void:
	_populated[key] = true
	super._quad(key,a,b,c,d,facing,crowned)

func _begin(keys: Array) -> void:
	_populated.clear()
	for key in keys:
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		_batches[key] = batch

func _finish(label: String) -> void:
	var section := StaticBody3D.new()
	section.name = label
	add_child(section)
	for key: String in _batches:
		var batch: SurfaceTool = _batches[key]
		if not _populated.has(key):
			continue
		batch.generate_tangents()
		batch.index()
		var mesh := batch.commit()
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var visual := MeshInstance3D.new()
		visual.name = key
		visual.mesh = mesh
		visual.material_override = _finishes[key]
		section.add_child(visual)
		if key in [INK,GOLD,LIGHT,MAST]:
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		var shape := CollisionShape3D.new()
		var shell := mesh.create_trimesh_shape() as ConcavePolygonShape3D
		shell.backface_collision = true
		shape.shape = shell
		section.add_child(shape)
	_batches.clear()

func _terrain() -> void:
	habitat = Habitat.new()
	habitat.name = "Habitat"
	add_child(habitat)
	habitat.build(graph.revision,graph.sites)

func _stripe(p: Vector3,q: Vector3,r: Vector3,s: Vector3,x: float,key: String) -> void:
	var h := UP*.028
	_quad(key,p+r*(x-.072)+h,q+s*(x-.072)+h,q+s*(x+.072)+h,p+r*(x+.072)+h,UP)

# [start, end) deck intervals. Keep short shoals inside a continuous
# crossing, but never extend a cable fan onto either land approach.
var crossings: Array = []
var tower_stations: Array = []
var bank_returns := PackedInt32Array()
var habitat: Habitat

func _spans(line: PackedVector3Array) -> Array[Vector2i]:
	var spans: Array[Vector2i] = []
	var low := -1
	var last := -1
	for i in line.size():
		if habitat.surface_y(line[i])<Habitat.SEA:
			if low<0:
				low=i
			last=i
		elif low>=0 and (i-last)>2:
			if last-low>=5:
				spans.append(Vector2i(maxi(0,low-1),mini(line.size()-1,last+1)))
			low=-1
	if low>=0 and last-low>=5:
		spans.append(Vector2i(maxi(0,low-1),mini(line.size()-1,last+1)))
	return spans

func _navigation_pair(line: PackedVector3Array, span: Vector2i) -> PackedInt32Array:
	# A single navigation opening. Reserve the central 160 m without
	# intermediate bents. Check both tower legs and both banks of stays.
	var mid := (span.x+span.y)/2
	if span.y-span.x<84:
		return PackedInt32Array()
	for off in 24:
		for sign_x in [1,-1]:
			var center: int = mid+off*sign_x
			if center-34<span.x or center+34>=span.y:
				continue
			var clear := true
			for i in range(center-32,center+33):
				var r := Graph.right(line,i)
				for x in [-9,0,9]:
					if habitat.surface_y(line[i]+r*x)>=Habitat.SEA-.4:
						clear=false
						break
				if not clear:
					break
			if clear:
				return PackedInt32Array([center-16,center+16])
	return PackedInt32Array()

func _shoulder(p: Vector3,q: Vector3,r: Vector3,s: Vector3,i: int) -> void:
	# Roll the asphalt edge into graded fill. The toe follows the actual bank.
	var a := p+r*W
	var b := q+s*W
	var c := q+s*9.4
	var d := p+r*9.4
	c.y = minf(b.y-.22,habitat.surface_y(c)-.15)
	d.y = minf(a.y-.22,habitat.surface_y(d)-.15)
	_quad(FILL,a,b,c,d,r+UP)
	# Galvanized folded rail and delineators instead of a sealed concrete
	# channel through every forest. Posts are behind the traffic face.
	var profile := [Vector2(.04,.50),Vector2(-.07,.59),Vector2(.0,.69),Vector2(-.07,.78),Vector2(.05,.84)]
	for k in 4:
		var low: Vector2 = profile[k]
		var high: Vector2 = profile[k+1]
		_quad(STEEL,a+r*low.x+UP*low.y,b+s*low.x+UP*low.y,b+s*high.x+UP*high.y,a+r*high.x+UP*high.y,-r)
	_girder(STEEL,a+r*.099-UP*.27,a+r*.099+UP*.814,.083,.07)
	if i%4==0:
		_girder(INK,a+r*.096+UP*.79,a+r*.096+UP*1.12,.058,.062)
		_girder(GOLD,a+r*.096+UP*1.01,a+r*.096+UP*1.086,.063,.069)

func _abutment(p: Vector3,r: Vector3,f: Vector3) -> void:
	_girder(CONCRETE,p-r*W-UP*1.3,p+r*W-UP*1.3,.86,1.24)
	for sign_x in [-1,1]:
		var at: Vector3 = p+r*W*sign_x-UP*1.11
		_girder(CONCRETE,at,at+f*5+r*sign_x*2.3,.22,1.10)

func _corridor(road: Dictionary) -> void:
	var line: PackedVector3Array = road.line
	var spans := _spans(line)
	crossings.append(spans)
	var towers := PackedInt32Array()
	if road.kind in ["north-bridge","bay-crossing"]:
		for span in spans:
			towers = _navigation_pair(line,span)
			if not towers.is_empty():
				break
	tower_stations.append(towers)
	print("CROSSING ",road.a," / ",road.b," spans=",spans," pylons=",towers)
	var main: bool = road.kind == "bay-crossing"
	for first in range(0,line.size()-1,64):
		_begin([ROAD,CONCRETE,INK,GOLD,STEEL,SIGNAL,LIGHT,MAST,FILL])
		for i in range(first,mini(first+64,line.size()-1)):
			var p := line[i]
			var q := line[i+1]
			var r := graph.right(line,i)
			var s := graph.right(line,i+1)
			var f := UP.cross(r)
			var t := float(i)/(line.size()-1)
			var bridge := false
			var bent := false
			# A single wet sample at a city threshold is a capped earth
			# approach. Close its end against the existing quay wall.
			if i==0 and spans.is_empty() and habitat.surface_y(p)<Habitat.SEA and habitat.surface_y(q)>=Habitat.SEA:
				bank_returns.append(crossings.size()-1)
				_abutment(p,r,f)
			for span in spans:
				if i>=span.x and i<span.y:
					bridge=true
					var in_channel := not towers.is_empty() and i>=towers[0]-14 and i<=towers[1]+14
					bent = (i-span.x)%9==5 and not in_channel
					if i==span.x and i>0:
						_abutment(p,r,-f)
					if i==span.y-1 and i<line.size()-2:
						_abutment(q,s,f)
					break
			var a := p-r*W
			var b := q-s*W
			var c := q+s*W
			var d := p+r*W
			_quad(ROAD,a,b,c,d,UP,true)
			# A recessed bearing strip under each construction joint covers
			# millimetre float cracks at long range and the hub thresholds.
			_joint(p,r)
			if i == line.size()-2:
				_joint(q,s)
			for side: float in [-1,1]:
				var left := r*side
				var right := s*side
				if bridge:
					_parapet(p+left*W,q+right*W,left,right)
				else:
					_shoulder(p,q,left,right,i)
				_stripe(p,q,r,s,side*4.32,INK)
				_stripe(p,q,r,s,side*.15,GOLD)
				if bent:
					var pier := p+left*3.9
					_girder(CONCRETE,Vector3(pier.x,-5,pier.z),pier-UP*.55,.85,.85)
					_girder(CONCRETE,p-UP*.9,p+left*W-UP*.9,.75,.35)
				if i% (7 if main else 14) == 3 and (main or side > 0):
					var foot := p+left*(W-.13)+UP*(1.0 if bridge else -.09)
					var tip := foot+UP*5.55
					_girder(STEEL,foot,tip,.085,.085)
					_girder(STEEL,tip,tip-left*2.3,.085,.085)
					_girder(LIGHT,tip-left*1.25-UP*.12,tip-left*2.35-UP*.12,.17,.05)
					if main and (i%28 == 3 or t>.94):
						_light(tip-left*2-UP*.24)
			if bridge:
				_quad(CONCRETE,p-r*W-UP*.62,q-s*W-UP*.62,q+s*W-UP*.62,p+r*W-UP*.62,-UP)
				if i in towers:
					_tower(p,r,line,i)
			if i == 9 or i == line.size()-16 or (main and i%140 == 70):
				_board(p,f,graph.names[road.b],line[-1].distance_to(p))
				_board(p,-f,graph.names[road.a],line[0].distance_to(p))
		_finish("%s_%s_%04d" % [road.a,road.b,first])

func _joint(p: Vector3,r: Vector3) -> void:
	var f := UP.cross(r)*.12
	var edge := r*W
	var at := p-UP*.023
	_quad(CONCRETE,at-edge-f,at-edge+f,at+edge+f,at+edge-f,UP)

func _tower(p: Vector3,r: Vector3,line: PackedVector3Array,index: int) -> void:
	for side: float in [-1,1]:
		var base := p+r*side*6.7
		var head := p+r*side*4.4+UP*31
		_girder(CONCRETE,Vector3(base.x,-5,base.z),base+UP*1.2,1.5,1.5)
		_girder(SIGNAL,base,head,.86,.72)
		_girder(MAST,head-UP*.15,head+UP*.4,.5,.5)
		_girder(CONCRETE,p-UP*.96,base-UP*.96,.93,.5)
		for j in range(1,6):
			for dir: float in [-1,1]:
				var step := p.distance_to(line[index+1])
				# Match stays to the actual curved deck at each attachment.
				var k := clampi(index+roundi(dir*j*15.0/step),0,line.size()-1)
				var tie := line[k]+graph.right(line,k)*side*(W-.12)+UP
				_girder(STEEL,head-UP*(6-j),tie,.058,.058)
	for h: float in [10,27]:
		var half := r*(6.7-2.3*h/31)
		_girder(SIGNAL,p+UP*h-half,p+UP*h+half,.68,.72)
		_girder(MAST,p+UP*(h-.75)-half*.72,p+UP*(h-.75)+half*.72,.55,.055)

func _light(p: Vector3) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffd299")
	lamp.light_energy = 2.15
	lamp.omni_range = 11.0
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 72
	lamp.distance_fade_length = 40
	lamp.position = p
	add_child(lamp)

func _board(p: Vector3,f: Vector3,title: String,meters: float) -> void:
	var r := f.cross(UP)
	var base := p+r*(W-.15)
	var center := p+r*2.65+UP*6.6
	_girder(STEEL,base,base+UP*7.3,.112,.112)
	_girder(STEEL,center-r*2.62,center+r*3,.103,.81)
	_girder(MAST,center-r*2.62+UP*.79,center+r*3+UP*.79,.116,.025)
	var text := Label3D.new()
	text.position = center-f*.12
	text.rotation.y = atan2(-f.x,-f.z)
	text.text = title.to_upper()+"   ↑\n"+("%.1f km" % (meters*.001) if meters>160 else "ARRIVAL")
	text.font_size = 64
	text.pixel_size = .008
	text.outline_size = 0
	text.modulate = Color("edfff6")
	text.visibility_range_end = 155
	add_child(text)

const Street = preload("res://scripts/high_street.gd")
const MotionSites = preload("res://scripts/motion_sites.gd")
var media_roofs: Dictionary[String, Node3D] = {}
# Shop entries are [fixed name, shell, finish]. The second rank faces
# the service lane at -/+10.5 m along each block, never another shopping row.
# Its entries are [shell, setback from square centre]. Keep occupied rear
# walls inside the previous 51.1 m line. The clear habitat pad ends at 56.5 m.
const FRONTS = {
	"redwood-heights":[
		{"normal":Vector3.FORWARD, "shops":[["RANGER STATION","Lodge",1],["TRAIL SUPPLY","Arcade",0],["TIMBER HOUSE","Lodge",2]],
		 "lane":[["Duplex",46.6],["Duplex",47.0]]},
		{"normal":Vector3.LEFT, "shops":[["COFFEE","Lodge",0],["TOWN HALL","Arcade",2],["OUTFITTERS","Lodge",1]],
		 "lane":[["Duplex",46.9],["MachineHall",46.5]]}],
	"saltmere":[
		{"normal":Vector3.BACK, "shops":[["FISH MARKET","Arcade",1],["TIDE OFFICE","Lodge",2],["NET LOFT","Exchange",0]],
		 "lane":[["MachineHall",46.55],["Duplex",47.0]]},
		{"normal":Vector3.LEFT, "shops":[["COLD STORE","Exchange",0],["SMOKEHOUSE","Lodge",0],["INN","Arcade",2]],
		 "lane":[["AirPlant",46.6],["Duplex",46.85]]}],
	"ashford":[
		{"normal":Vector3.FORWARD, "shops":[["READING ROOM","Arcade",0],["CAMPUS BOOKS","Foundry",0],["PRINT SHOP","Exchange",0]],
		 "lane":[["Residence",46.7],["MachineHall",46.5]]},
		{"normal":Vector3.LEFT, "shops":[["STUDIOS","Exchange",0],["WEST HALL","Foundry",1],["RECORDS","Arcade",1]],
		 "lane":[["Residence",46.95],["Residence",46.5]]}],
	"silica-valley":[
		{"normal":Vector3.RIGHT, "shops":[["LAB 04","Research",2],["NIGHT CLINIC","Arcade",1],["DATA WORKS","Research",2]],
		 "lane":[["AirPlant",46.5],["AirPlant",46.8]]},
		{"normal":Vector3.BACK, "shops":[["COFFEE BAR","Arcade",0],["TRANSIT OFFICE","Exchange",0],["GALLERIA","Foundry",2]],
		 "lane":[["Residence",47.0],["Duplex",46.75]]}],
	"delta-junction":[
		{"normal":Vector3.FORWARD, "shops":[["MACHINE SHOP","Exchange",0],["UNION HALL","Foundry",0],["PARTS DEPOT","Exchange",0]],
		 "lane":[["MachineHall",46.5],["AirPlant",46.75]]},
		{"normal":Vector3.RIGHT, "shops":[["ROADHOUSE","Lodge",0],["FREIGHT DESK","Foundry",2],["MOTOR INN","Arcade",1]],
		 "lane":[["MachineHall",46.55],["Residence",47.0]]}]
}

func _pave(p: Vector3,f: Vector3,s: Vector3,a: float,b: float,u: float,v: float) -> void:
	var x := p+s*a+f*u
	var y := p+s*b+f*u
	var z := p+s*b+f*v
	var w := p+s*a+f*v
	var rise := UP*.109
	_quad(WALK,x+rise,y+rise,z+rise,w+rise,UP)
	# A broad, continuous bevel ties the dropped curb to the carriageway.
	# Omit the return on the square corner infill.
	if u<24. and absf(b-a)>6.:
		_quad(WALK,x-f*1.46+UP*.003,y-f*1.46+UP*.003,y+rise,x+rise,UP)
	for pair in [[x,y,-f],[y,z,s],[z,w,f],[w,x,-s]]:
		var l: Vector3=pair[0]
		var r: Vector3=pair[1]
		_quad(CONCRETE,l-UP*.79,r-UP*.79,r+rise,l+rise,pair[2])

func _shop(at: Vector3,f: Vector3,model: String,caption: String,tint: int) -> void:
	var yaw := atan2(-f.x,-f.z)
	var block := Street.put(self,model,at,yaw,tint)
	if MotionSites.REGIONAL.has(caption) and MotionSites.REGIONAL[caption][0] == model:
		media_roofs[caption] = block
	_sign(caption,at-f*4.978+UP*3.678,yaw)
	# A ceiling-mounted storefront pool for the arcade under the canopy.
	# Centre of the entry transom tube, 6 cm below the diffuser. Avoid
	# reflecting a concentrated point on the display case.
	var tone:Color=[Color("ffb572"),Color("ffdaac"),Color("e6eef5")][tint]
	var lamp:=SpotLight3D.new()
	lamp.position=Vector3(-1.70,3.354,3.73)
	lamp.rotation.x=-PI*.5
	lamp.light_energy=2.36
	lamp.light_specular=.34
	lamp.light_color=tone
	lamp.spot_range=5.6
	lamp.spot_angle=64.
	lamp.distance_fade_enabled=true
	lamp.distance_fade_begin=27.
	lamp.distance_fade_length=13.
	block.add_child(lamp)

func _public_edge(id: String,row: Dictionary,p: Vector3,f: Vector3,s: Vector3) -> void:
	# One furniture strip facing the square, outside the through footway.
	var yaw := atan2(-f.x,-f.z)
	var curb := p+f*22.58+UP*.109
	var planting := [-17.,-5.,6.,17.] if id in ["redwood-heights","ashford"] else [-16.,16.]
	if id=="delta-junction" and f==Vector3.FORWARD:
		planting=[]
	for offset: float in planting:
		var pit := Street.put(self,"TreePit",curb+s*offset,yaw)
		var crown := MeshInstance3D.new()
		crown.mesh=habitat.street_canopy()
		crown.position=UP*.475
		crown.scale=Vector3.ONE*(1.15 if id=="redwood-heights" else .93)
		crown.rotation.y=PI*.5*signf(offset)
		crown.visibility_range_end=320
		crown.visibility_range_end_margin=24
		pit.add_child(crown)
	for offset: float in [-10.,10.]:
		var seat := curb+s*offset
		if id=="saltmere" and f==Vector3.BACK:
			Street.put(self,"Stall",seat,yaw,0 if offset>0 else 1)
		elif row.shops[0][0] in ["COFFEE","READING ROOM","COFFEE BAR","ROADHOUSE"] and offset<0:
			Street.put(self,"Table",seat,yaw)
			for sign_x in [-1.,1.]:
				Street.put(self,"Seat",seat+s*sign_x*1.17,yaw-sign_x*PI*.5,1)
		else:
			Street.put(self,"BenchSeat",seat,yaw)

func _square(id: String,p: Vector3) -> void:
	promenades.routes[id]=[]
	if id==Graph.PORT:
		# Walkable east and west aprons behind the dispatch lane. Keep the
		# north lot for the motor pool, and the through road open to Silica.
		for side in [-1,1]:
			var x := float(side)
			_pave(p,Vector3.BACK,Vector3.RIGHT,x*5.81,x*25.85,21.25,29.5)
			promenades.routes[id].append([p+Vector3(x*8,.116,23.67),p+Vector3(x*21.6,.116,23.67)])
			_shop(p+Vector3(x*17.21,.022,32.1),Vector3.BACK,"Foundry" if side>0 else "Exchange",
				"PORT DISPATCH" if side>0 else "SHIFT CANTEEN",int(side+1))
			# Shift change seating on the inner paving strip. The public
			# promenade stays at z=23.67 and shop thresholds at z=26.52.
			Street.put(self,"BenchSeat",p+Vector3(x*12.1,.109,22.12),0.)
			if side<0:
				var break_at:=p+Vector3(-21.72,.109,25.24)
				Street.put(self,"Table",break_at)
				for hand in [-1.,1.]:
					Street.put(self,"Seat",break_at+Vector3.RIGHT*hand*1.08,-hand*PI*.5,1)
		return
	for row in FRONTS[id]:
		var f: Vector3=row.normal
		var s := f.cross(UP)
		_pave(p,f,s,-21,21,21,28.6)
		var line := p+f*24.45+UP*.116
		promenades.routes[id].append([line-s*17.3,line+s*17.3])
		for j in 3:
			var shop: Array=row.shops[j]
			var pos := p+f*(31.2 if j!=1 else 31.5)+s*((j-1)*14.28)+UP*.021
			_shop(pos,f,shop[1],shop[0],shop[2])
		_public_edge(id,row,p,f,s)
		for j: int in row.lane.size():
			var lot: Array=row.lane[j]
			var at: Vector3=p+f*float(lot[1])+s*(21.*j-10.5)
			at.y = habitat.surface_y(at)
			Street.put(self,lot[0],at,atan2(-f.x,-f.z),1)
	var a: Vector3=FRONTS[id][0].normal
	var b: Vector3=FRONTS[id][1].normal
	_pave(p,a,b,21,26,21,26)

func _crosswalk(p: Vector3,f: Vector3) -> void:
	var side := f.cross(UP)
	for k in range(-6,7):
		var a := p+f*19.1+side*k*.83+UP*.036
		var b := a+f*2.1
		_quad(INK,a-side*.212,b-side*.212,b+side*.212,a+side*.212,UP)

func _terminal(id: String) -> void:
	_begin([WALK,ROAD,CONCRETE,INK,GOLD,STEEL,SIGNAL,LIGHT,MAST])
	var p: Vector3 = graph.sites[id]+UP*.008
	var half := Graph.APRON
	var x := Vector3.RIGHT*half
	var z := Vector3.BACK*half
	_quad(ROAD,p-x-z,p+x-z,p+x+z,p-x+z,UP)
	var dirs := {}
	for other: String in graph.exits[id]:
		var road: Dictionary = graph.roads[graph.exits[id][other]]
		var f: Vector3 = road.u if id == road.a else road.v
		dirs[f] = true
		_board(p+f*19,f,graph.names[other],road.length)
	for f: Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		var side := f.cross(UP)
		var edge := p+f*half
		if dirs.has(f):
			_crosswalk(p,f)
			if id!=Graph.PORT:
				# Keep all four corners of the Ironhaven exchange clear.
				for hand in [-1,1]:
					_pave(p,f,side,hand*W,hand*20.98,21.25,26.0)
			_stripe(edge-f*4-side*4,edge-f*4,f,f,0,INK)
			for k in 4:
				var start := edge-f*(k*4.0)
				_stripe(start,start-f*2.6,side,side,0,GOLD)
			for hand: float in [-1,1]:
				var prev := edge+side*hand*4.32
				for k in range(1,10):
					var theta := k*PI/18
					var point := edge-f*sin(theta)*12+side*hand*(4.32+12*(1-cos(theta)))
					var right := (point-prev).cross(UP).normalized()
					_stripe(prev,point,right,right,0,INK)
					prev = point
		else:
			if id==Graph.PORT or not FRONTS[id].any(func(row): return row.normal==f):
				_parapet(edge-side*half,edge+side*half,f)
		var beacon := edge+side*17
		if not dirs.has(f):
			continue
		_girder(SIGNAL,beacon,beacon+UP*10,.24,.24)
		_girder(LIGHT,beacon+UP*8,beacon+UP*10,.27,.27)
		_light(beacon-f*2+UP*6)
	_square(id,p)
	var entry: Vector3 = dirs.keys()[0]
	var sidepost := entry.cross(UP)
	var foot := p+entry*24+sidepost*10
	_girder(STEEL,foot,foot+UP*4.7,.095,.095)
	_girder(STEEL,foot+UP*4.63-sidepost*3.2,foot+UP*4.63+sidepost*3.2,.125,.75)
	_sign(graph.names[id].to_upper(),foot+entry*.142+UP*4.65,atan2(entry.x,entry.z))
	_place_identity(id,p)
	if id == Graph.PORT:
		for i in 3:
			var at := p+Vector3(-39-i*47,0,-36)
			_girder(CONCRETE,at-Vector3.RIGHT*18-UP*.54,at+Vector3.RIGHT*18-UP*.54,15,.54)
			get_parent().call("_gantry","Ironhaven_%d" % i,at,33+i*4)
	_finish(id)

func _place_identity(id: String,p: Vector3) -> void:
	# Industrial landmarks sit behind the parapets. Habitat owns every stand.
	match id:
		Graph.PORT:
			for x: float in [-119,-96,-73,-50,51,74]:
				_warehouse(p+Vector3(x,-.55,37),0.0)
			_warehouse(p+Vector3(38,-.55,-33),PI)
			get_parent().call("_gantry","EastFreight",p+Vector3(65,-.71,-49),41)
			# Dock authority sign and braced framework face the inbound lane.
			var base := p+Vector3(23,0,-15)
			for side: float in [-1,1]:
				var foot := base+Vector3.BACK*5*side
				_girder(SIGNAL,foot,foot+UP*10,.21,.21)
				_girder(STEEL,foot+UP*2,base+UP*8,.095,.095)
			_girder(STEEL,base+UP*9-Vector3.BACK*6,base+UP*9+Vector3.BACK*6,.3,1.22)
			_girder(MAST,base+UP*10.2-Vector3.BACK*6,base+UP*10.2+Vector3.BACK*6,.34,.039)
			var title := Label3D.new()
			title.text = "I R O N H A V E N\nPORT    /    07"
			title.position = base+UP*9+Vector3.LEFT*.32
			title.rotation.y = -PI*.5
			title.pixel_size = .013
			title.font_size = 64
			title.modulate = Color("ffd498")
			title.visibility_range_end = 200
			add_child(title)
			_light(base+UP*6-Vector3.RIGHT*2)
			return
		"delta-junction":
			get_parent().call("_gantry","RiverFreight",p+Vector3(39,-.71,32),38)
			_warehouse(p+Vector3(-38,-.55,36),0)
			return
		"saltmere":
			_warehouse(p+Vector3(-46,-.55,38),PI*.5)

func _warehouse(at: Vector3,yaw: float) -> void:
	var building := Warehouse.new()
	building.position = at
	building.rotation.y = yaw
	add_child(building)
	for part: MeshInstance3D in building.find_children("*","MeshInstance3D",true,false):
		part.create_trimesh_collision()
	_light(at+Vector3(0,5,-12.5).rotated(UP,yaw))
