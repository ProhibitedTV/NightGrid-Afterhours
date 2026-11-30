extends Node3D
## Connected staff core, standalone or explicit save-isolated tower preview.
## Slab and aperture are authored as one contract; no fire rating claimed.
const Stair=preload("res://scripts/synaxis_staff_stair.gd")
const Finish=preload("res://scripts/synaxis_architecture.gd")
const LEVELS=2
const FOOTPRINT=Rect2(-.25,-1.5,4.4,7.6)
const APERTURE=Rect2(.25,1.5,3.4,4.4)
const THICKNESS=.30
const DESIGN_REVISION="connected-staff-core-v1"
var levels:=LEVELS
var enclose_roof:=false
var _landing_lights:Array[OmniLight3D]=[]

## Difference of axis-aligned rectangles, non-overlapping full-height slab
## pieces. Shared by visual and collision geometry, suitable for an offline
## exporter. A future tower caller must reserve a surveyed compatible bay.
static func slab_pieces(outer:Rect2,hole:Rect2) -> Array[Rect2]:
	var pieces:Array[Rect2]=[]
	if not outer.encloses(hole) or hole.size.x<=0 or hole.size.y<=0:
		return pieces
	for piece in [
		Rect2(outer.position,Vector2(outer.size.x,hole.position.y-outer.position.y)),
		Rect2(Vector2(outer.position.x,hole.end.y),Vector2(outer.size.x,outer.end.y-hole.end.y)),
		Rect2(Vector2(outer.position.x,hole.position.y),Vector2(hole.position.x-outer.position.x,hole.size.y)),
		Rect2(Vector2(hole.end.x,hole.position.y),Vector2(outer.end.x-hole.end.x,hole.size.y))]:
		if piece.size.x>0 and piece.size.y>0:
			pieces.append(piece)
	return pieces

func _box(parent:Node3D,id:String,at:Vector3,size:Vector3,material:Material) -> void:
	var body:=StaticBody3D.new()
	body.name=id
	body.position=at
	var hit:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	hit.shape=shape
	body.add_child(hit)
	var view:=MeshInstance3D.new()
	view.name="Surface"
	var mesh:=BoxMesh.new()
	mesh.size=size
	mesh.add_uv2=true
	view.mesh=mesh
	view.material_override=material
	view.gi_mode=GeometryInstance3D.GI_MODE_STATIC
	body.add_child(view)
	parent.add_child(body)

func _ready() -> void:
	var structure:=Node3D.new()
	structure.name="CoreStructure"
	add_child(structure)
	var concrete:=Finish.surface("Concrete")
	var steel:=Finish.surface("LiftSteel")
	# Base is continuous; both upper floors have matching apertures.
	for level in range(levels+1):
		var y:=level*Stair.FLOOR_HEIGHT
		var pieces:Array[Rect2]=[]
		if level==0:
			pieces.append(FOOTPRINT)
		else:
			pieces.assign(slab_pieces(FOOTPRINT,APERTURE))
		for i in pieces.size():
			var part:=pieces[i]
			var center:=part.get_center()
			_box(structure,"Slab%d_%d"%[level,i],Vector3(center.x,y-THICKNESS*.5,center.y),Vector3(part.size.x,THICKNESS,part.size.y),concrete)
		if level==0:
			continue
		# Edge protection belongs to the slab rather than to an imaginary
		# isolated landing. Front has the two clear stair mouths.
		for x:float in [APERTURE.position.x,APERTURE.end.x]:
			_box(structure,"SideGuard%d_%s"%[level,"West" if x<APERTURE.get_center().x else "East"],Vector3(x,y+.525,APERTURE.get_center().y),Vector3(.06,1.05,APERTURE.size.y),steel)
		_box(structure,"RearGuard%d"%level,Vector3(APERTURE.get_center().x,y+.525,APERTURE.end.y),Vector3(APERTURE.size.x,1.05,.06),steel)
		# Uppermost level has no continuing lower-flight stair; protect it.
		if level==levels:
			_box(structure,"TopUnusedMouth",Vector3(Stair.LOW_X,y+.525,Stair.START_Z),Vector3(Stair.CLEAR_WIDTH,1.05,.06),steel)
	# Non-combustible-looking enclosure with a generous front opening at
	# each floor. These are architectural candidates, not certified ratings.
	var height:=levels*Stair.FLOOR_HEIGHT+3.35
	for x:float in [FOOTPRINT.position.x-.10,FOOTPRINT.end.x+.10]:
		_box(structure,"SideWallWest" if x<0 else "SideWallEast",Vector3(x,height*.5,FOOTPRINT.get_center().y),Vector3(.20,height,FOOTPRINT.size.y),concrete)
	_box(structure,"RearWall",Vector3(FOOTPRINT.get_center().x,height*.5,FOOTPRINT.end.y+.10),Vector3(FOOTPRINT.size.x+.40,height,.20),concrete)
	for level in range(levels+1):
		var base:=level*Stair.FLOOR_HEIGHT
		# Open connection to future floor corridor: 2 m wide by 2.35 m tall.
		for interval:Vector2 in [Vector2(FOOTPRINT.position.x,.95),Vector2(2.95,FOOTPRINT.end.x)]:
			_box(structure,"FrontJamb%d_%s"%[level,"West" if interval.x<1.95 else "East"],Vector3((interval.x+interval.y)*.5,base+1.675,FOOTPRINT.position.y-.10),Vector3(interval.y-interval.x,3.35,.20),concrete)
		_box(structure,"FrontHeader%d"%level,Vector3(1.95,base+2.85,FOOTPRINT.position.y-.10),Vector3(2.0,1.0,.20),concrete)
	for level in levels:
		var stair:=Stair.new()
		stair.name="FlightPair%d"%level
		stair.connected_landing=true
		stair.position.y=level*Stair.FLOOR_HEIGHT
		add_child(stair)

	if enclose_roof:
		var center:=FOOTPRINT.get_center()
		_box(structure,"Roof",Vector3(center.x,height+THICKNESS*.5,center.y),Vector3(FOOTPRINT.size.x+.4,THICKNESS,FOOTPRINT.size.y+.4),concrete)
		_build_architectural_detail(height,steel,concrete)
		for level in range(levels+1):
			var lamp:=OmniLight3D.new()
			lamp.name="LandingLight%d"%level
			lamp.position=Vector3(1.95,level*Stair.FLOOR_HEIGHT+2.95,.45)
			lamp.omni_range=5.0
			lamp.light_energy=.8
			lamp.shadow_enabled=false
			lamp.light_bake_mode=Light3D.BAKE_DISABLED
			lamp.visible=false
			add_child(lamp)
			_landing_lights.append(lamp)

func _detail(parent:Node3D,id:String,at:Vector3,size:Vector3,material:Material) -> void:
	var view:=MeshInstance3D.new()
	view.name=id
	var mesh:=BoxMesh.new()
	mesh.size=size
	mesh.add_uv2=true
	view.mesh=mesh
	view.position=at
	view.material_override=material
	view.gi_mode=GeometryInstance3D.GI_MODE_STATIC
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view)

func _build_architectural_detail(height:float,steel:Material,concrete:Material) -> void:
	var art:=Node3D.new()
	art.name="ArchitecturalDetail"
	add_child(art)
	# Visible reinforcement and slab edge bands inside the surveyed envelope.
	# Architectural support detail only; no load rating or ground-shell cut.
	for side in range(2):
		var x:float=-.445 if side==0 else 4.345
		for i in range(3):
			var z:float=[-1.15,2.25,5.8][i]
			_detail(art,"Pilaster%d_%d"%[side,i],Vector3(x,height*.5,z),Vector3(.09,height,.28),concrete)
		for level in range(levels+1):
			_detail(art,"SlabEdgeBand%d_%d"%[side,level],Vector3(x,level*Stair.FLOOR_HEIGHT-.14,FOOTPRINT.get_center().y),Vector3(.095,.28,FOOTPRINT.size.y),steel)
	# Parked-open door art, outside the tested portal. Not animated or rated.
	var leaf:=Finish.surface("Drywall").duplicate() as StandardMaterial3D
	leaf.albedo_color=Color("656c68")
	for level in range(levels+1):
		var y:=level*Stair.FLOOR_HEIGHT
		for side in range(2):
			var x:float=.89 if side==0 else 3.01
			_detail(art,"DoorJamb%d_%d"%[level,side],Vector3(x,y+1.17,-1.48),Vector3(.10,2.34,.11),steel)
			_detail(art,"ParkedDoorLeaf%d_%d"%[level,side],Vector3(x,y+1.12,-.99),Vector3(.045,2.24,.90),leaf)
			_detail(art,"DoorPushPlate%d_%d"%[level,side],Vector3(x+(.026 if side==0 else -.026),y+1.04,-.98),Vector3(.009,.105,.56),steel)
		_detail(art,"DoorHead%d"%level,Vector3(1.95,y+2.40,-1.48),Vector3(2.20,.10,.11),steel)
		Finish.nameplate(self,"StairLandingSign%d"%level,"STAIR E / LEVEL %d"%[level+2],Vector3(1.95,y+2.76,-1.47),0.0,Vector2(1.55,.24))

func set_active_landing(index:int) -> void:
	for i in _landing_lights.size():
		_landing_lights[i].visible=index>=0 and i==index

func static_bake_root() -> Node3D:
	# No dynamic doors or signage in this candidate. A future connected
	# floor recipe must include these meshes, not reuse the prior slab atlas.
	return self
