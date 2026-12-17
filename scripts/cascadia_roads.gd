extends "res://scripts/tideway_pier.gd"
## Share the quay kit's oriented UV strips, barrier profile and girder stock.
const Graph = preload("res://scripts/cascadia_graph.gd")
const LAND := "Shore"
const RIDGE := "Escarpment"
const MAST := "NavigationLight"
const UP := Vector3.UP
const Warehouse = preload("res://scripts/crane_gear_warehouse.gd")
const Trees = preload("res://scripts/botanical_bank.gd")
const W := Graph.HALF
var graph := Graph.new()
var _finishes := {}

func _ready() -> void:
	var paving := get_node("../../PhotoRoadNetwork/DryPhotographicAsphalt") as MeshInstance3D
	_finishes = {
		ROAD:paving.material_override, CONCRETE:Materials.surface("CONCRETE",Color("78878c")),
		STEEL:Materials.surface("METAL",Color("344954")), SIGNAL:Materials.surface("METAL",Color("d85537")),
		INK:Materials.surface("CONCRETE",Color("ecead9")), GOLD:Materials.surface("CONCRETE",Color("ffc350")),
		LAND:_soil("45604d"), RIDGE:_soil("354840"),
		LIGHT:_lens("ffdb95"),MAST:_lens("65f3db")}
	_terrain()
	for road in graph.roads:
		_corridor(road)
	for id: String in graph.sites:
		if id != Graph.HOME:
			_terminal(id)

func _soil(tint: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(tint)
	material.roughness = .96
	return material

func _lens(tint: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.emission_enabled = true
	material.emission = Color(tint)
	material.emission_energy_multiplier = 2.6
	return material

var _populated := {}

func _quad(key: String,a: Vector3,b: Vector3,c: Vector3,d: Vector3,facing: Vector3) -> void:
	_populated[key] = true
	super._quad(key,a,b,c,d,facing)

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
	_begin([LAND,RIDGE])
	_populated[LAND] = true
	for polygon in graph.shores:
		var indices := Geometry2D.triangulate_polygon(polygon)
		var batch: SurfaceTool = _batches[LAND]
		for i in range(0,indices.size(),3):
			for j in [0,1,2]:
				var v := polygon[indices[i+j]]
				batch.set_normal(UP)
				batch.set_uv(v/7)
				batch.add_vertex(Vector3(v.x,-.55,v.y))
	for hill in graph.hills:
		for i in 16:
			var a := Vector3.RIGHT.rotated(UP,TAU*i/16.0)
			var b := Vector3.RIGHT.rotated(UP,TAU*(i+1)/16.0)
			var base := Vector3(hill.x,-1,hill.z)
			var c := base+a*(120+sin(i*5.0)*17)
			var d := base+b*(120+sin(((i+1)%16)*5.0)*17)
			_quad(RIDGE,c,d,hill+b*14,hill+a*14,a+b)
			if i < 8:
				_quad(RIDGE,hill+a*14,hill+b*14,hill-b*14,hill-a*14,UP)
	_finish("CoastalShelves")

func _stripe(p: Vector3,q: Vector3,r: Vector3,s: Vector3,x: float,key: String) -> void:
	var h := UP*.028
	_quad(key,p+r*(x-.072)+h,q+s*(x-.072)+h,q+s*(x+.072)+h,p+r*(x+.072)+h,UP)

func _corridor(road: Dictionary) -> void:
	var line: PackedVector3Array = road.line
	var bridge: bool = road.kind in ["north-bridge","bay-crossing"]
	var main: bool = road.kind == "bay-crossing"
	for first in range(0,line.size()-1,64):
		_begin([ROAD,CONCRETE,INK,GOLD,STEEL,SIGNAL,LIGHT,MAST])
		for i in range(first,mini(first+64,line.size()-1)):
			var p := line[i]
			var q := line[i+1]
			var r := graph.right(line,i)
			var s := graph.right(line,i+1)
			var f := UP.cross(r)
			var t := float(i)/(line.size()-1)
			var a := p-r*W
			var b := q-s*W
			var c := q+s*W
			var d := p+r*W
			_quad(ROAD,a,b,c,d,UP)
			# A recessed bearing strip under each construction joint covers
			# millimetre float cracks at long range and the hub thresholds.
			_joint(p,r)
			if i == line.size()-2:
				_joint(q,s)
			for side: float in [-1,1]:
				var left := r*side
				var right := s*side
				_parapet(p+left*W,q+right*W,left,right)
				_stripe(p,q,r,s,side*4.32,INK)
				_stripe(p,q,r,s,side*.15,GOLD)
				if not bridge:
					_quad(CONCRETE,p+left*W,q+right*W,Vector3(q.x,-1,q.z)+right*14,Vector3(p.x,-1,p.z)+left*14,left)
				if bridge and i%10 == 0:
					var pier := p+left*3.9
					_girder(CONCRETE,Vector3(pier.x,-5,pier.z),pier-UP*.55,.85,.85)
					_girder(CONCRETE,p-UP*.9,p+left*W-UP*.9,.75,.35)
				if i% (7 if main else 14) == 3 and (main or side > 0):
					var foot := p+left*(W-.13)+UP
					var tip := foot+UP*5.55
					_girder(STEEL,foot,tip,.085,.085)
					_girder(STEEL,tip,tip-left*2.3,.085,.085)
					_girder(LIGHT,tip-left*1.25-UP*.12,tip-left*2.35-UP*.12,.17,.05)
					if main and (i%28 == 3 or t>.94):
						_light(tip-left*2-UP*.24)
			if bridge:
				_quad(CONCRETE,p-r*W-UP*.62,q-s*W-UP*.62,q+s*W-UP*.62,p+r*W-UP*.62,-UP)
				if i%48 == 24 and t>.045 and t<.955:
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
		for j in range(1,6):
			for dir: float in [-1,1]:
				var step := p.distance_to(line[index+1])
				# Match stays to the actual curved deck at each attachment.
				var k := clampi(index+roundi(dir*j*14.0/step),0,line.size()-1)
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

func _terminal(id: String) -> void:
	_begin([ROAD,CONCRETE,INK,GOLD,STEEL,SIGNAL,LIGHT,MAST])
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
			_parapet(edge-side*half,edge-side*W,f)
			_parapet(edge+side*W,edge+side*half,f)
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
			_parapet(edge-side*half,edge+side*half,f)
		var beacon := edge+side*17
		_girder(SIGNAL,beacon,beacon+UP*10,.24,.24)
		_girder(LIGHT,beacon+UP*8,beacon+UP*10,.27,.27)
		_light(beacon-f*2+UP*6)
	_girder(STEEL,p+Vector3(8,5,25),p+Vector3(22,5,25),.12,.9)
	_girder(STEEL,p+Vector3(15,0,25),p+Vector3(15,5,25),.16,.16)
	_sign(graph.names[id].to_upper(),p+Vector3(15,5,24.85),PI)
	_place_identity(id,p)
	if id == Graph.PORT:
		for i in 3:
			var at := p+Vector3(-39-i*47,0,-36)
			_girder(CONCRETE,at-Vector3.RIGHT*18-UP*.54,at+Vector3.RIGHT*18-UP*.54,15,.54)
			get_parent().call("_gantry","Ironhaven_%d" % i,at,33+i*4)
	_finish(id)

func _place_identity(id: String,p: Vector3) -> void:
	# Behind the solid parapets. Use the actual port and botanical kit for
	# the near silhouettes, leave the later districts as signed turnarounds.
	var species := "coast_oak"
	match id:
		Graph.PORT:
			for x: float in [-119,-96,-73,-50,-27,28,51,74]:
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
			_warehouse(p+Vector3(-32,-.55,-38),PI)
			return
		"redwood-heights":
			species = "cypress"
		"silica-valley":
			species = "date_palm"
		"saltmere":
			_warehouse(p+Vector3(-41,-.55,28),PI*.5)
			species = "shrub"
	var mesh := Trees.mesh_for(species,1)
	if mesh == null:
		return
	var grove := MultiMeshInstance3D.new()
	var trees := MultiMesh.new()
	trees.transform_format = MultiMesh.TRANSFORM_3D
	trees.mesh = mesh
	trees.instance_count = 32
	for i in trees.instance_count:
		var x := (32+float(i%8)*5.8)*(-1 if i%16<8 else 1)
		var z := (31+sin(i*3.7)*8)*(-1 if i<16 else 1)
		var scale_factor := (1.5 if id=="redwood-heights" else 1.0)+.18*cos(i)
		trees.set_instance_transform(i,Transform3D(Basis(UP,i*1.27).scaled(Vector3.ONE*scale_factor),Vector3(x,-.55,z)))
	grove.multimesh = trees
	grove.position = p
	grove.visibility_range_end = 460
	add_child(grove)

func _warehouse(at: Vector3,yaw: float) -> void:
	var building := Warehouse.new()
	building.position = at
	building.rotation.y = yaw
	add_child(building)
	for part: MeshInstance3D in building.find_children("*","MeshInstance3D",true,false):
		part.create_trimesh_collision()
	_light(at+Vector3(0,5,-12.5).rotated(UP,yaw))
