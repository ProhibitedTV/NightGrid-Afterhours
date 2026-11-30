extends Node3D
## Authored static ground-floor finish and tower curtain wall. Shared primitive
## meshes are batched by material, primitive and zone; no process or extra lights.
const PALETTE = {
	"stone": Color("637078"), "joint": Color("28343b"), "trim": Color("a4aeb1"),
	"steel": Color("465159"), "black": Color("1c242a"),
	"laminate": Color("d0b58e"), "walnut": Color("644b3c"), "leather": Color("30353b"),
	"paper": Color("e5e4d8"), "screen": Color("142a31"), "signal": Color("85c9bc"),
	"blue": Color("547d9a"), "amber": Color("d5ae63"), "red": Color("b55850"),
	"porcelain": Color("d8dedb"), "card": Color("ae9169"), "glass": Color("405d70"),
	"glass_dark": Color("304656"), "glass_lit": Color("6a797e"), "rubber": Color("343a3d"),
	"food": Color("d9a951")
}
# Front door at z=-10; shell and authored arrival route are the datum.
const ENTRY_CANOPY_CENTER = Vector3(0,3.44,-10.98)
const ENTRY_CANOPY_SIZE = Vector3(5.8,.28,1.94)
const ENTRY_CLEAR_HALF_WIDTH = 1.30
const ChairAsset=preload("res://scripts/synaxis_chair_asset.gd")
const Architecture=preload("res://scripts/synaxis_architecture.gd")
var survey_workplaces_only:=false
var static_workplace_sources:Array[Dictionary]=[]
const Desktop=preload("res://scripts/synaxis_desktop_material.gd")
const GroundLayout=preload("res://scripts/synaxis_ground_layout.gd")
const Workfloor = preload("res://scripts/synaxis_workfloor.gd")
const Executive = preload("res://scripts/synaxis_executive_floor.gd")
const StaffSite=preload("res://scripts/synaxis_staff_core_site.gd")
const CURTAIN_BAY_HEIGHT = 3.02
const CURTAIN_BAY_CENTER = 1.675
const CURTAIN_SPANDREL_HEIGHT = .36
var _chair_poses:Array[Transform3D]=[]
var _groups: Dictionary = {}
var _materials: Dictionary = {}
var _part_count := 0

func _ready() -> void:
	if survey_workplaces_only:
		_workplaces()
		_survey_workplaces()
		return
	_architecture()
	_facade()
	_entrance()
	_workplaces()
	_lobby()
	_flush()
	_install_canopy()

func _install_canopy() -> void:
	# One dedicated dimensioned mesh makes the physical surface datum
	# renderer-independent (headless dummy rendering may not round-trip
	# MultiMesh instance transforms). No other entry detail casts shadows.
	var mesh := BoxMesh.new()
	mesh.size = ENTRY_CANOPY_SIZE
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = 1
	batch.set_instance_transform(0,Transform3D.IDENTITY)
	var view := MultiMeshInstance3D.new()
	view.name = "EntryCanopy"
	view.position = ENTRY_CANOPY_CENTER
	view.multimesh = batch
	view.material_override = _material("steel")
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(view)
	_part_count += 1

func get_detail_stats() -> Dictionary:
	return {"parts": _part_count, "batches": get_child_count()}

func _material(key: String) -> StandardMaterial3D:
	if key.begins_with("desktop"):
		return Desktop.material(key)
	if not _materials.has(key):
		var mat := StandardMaterial3D.new()
		if key in ["laminate","walnut"]:
			mat=Architecture.surface("Walnut").duplicate() as StandardMaterial3D
			mat.uv1_triplanar=true
			mat.uv1_world_triplanar=true
			mat.uv1_scale=Vector3(1.7,1.7,1.7)
		mat.albedo_color = PALETTE[key]
		mat.roughness = .84
		match key:
			"trim", "steel":
				mat.metallic = .65
				mat.roughness = .37
			"glass", "glass_dark", "glass_lit":
				mat.metallic = .26
				mat.roughness = .23
			"walnut", "laminate", "porcelain":
				mat.roughness = .48
			"signal", "amber", "red":
				mat.emission_enabled = true
				mat.emission = PALETTE[key]
				mat.emission_energy_multiplier = .38
		_materials[key] = mat
	return _materials[key]

func _part(zone: String,key: String,at: Vector3,size: Vector3,yaw: float=0.0,primitive: String="box") -> void:
	var id := zone+"_"+key+"_"+primitive
	if not _groups.has(id):
		_groups[id] = []
	var basis := Basis.from_euler(Vector3(0,yaw,0)).scaled_local(size)
	_groups[id].append(Transform3D(basis,at))
	_part_count += 1

func _flush() -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = .5
	cylinder.bottom_radius = .5
	cylinder.height = 1.0
	cylinder.radial_segments = 16
	for id in _groups:
		var parts: Array = _groups[id]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = quad if str(id).ends_with("_quad") else (cylinder if str(id).ends_with("_cyl") else box)
		mm.instance_count = parts.size()
		for i in range(parts.size()):
			mm.set_instance_transform(i,parts[i])
		var node := MultiMeshInstance3D.new()
		node.name = id
		node.multimesh = mm
		var key: String = str(id).get_slice("_",1)
		if (str(id).begins_with("tower_glass_") or str(id).begins_with("entry_glass_")) and str(id).get_slice_count("_") == 4:
			key += "_"+str(id).get_slice("_",2)
		node.material_override = _material(key)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_groups.clear()
	ChairAsset.install(self,_chair_poses)
	_chair_poses.clear()

func _architecture() -> void:
	# Large-format stone joints, recessed skirting and ceiling service hardware.
	# All floor trim is at most 6 mm tall; circulation remains unchanged.
	for x in range(-8,9):
		_part("interior","joint",Vector3(x,.003,0),Vector3(.012,.006,19.7))
	for z in range(-9,10):
		_part("interior","joint",Vector3(0,.003,z),Vector3(16.7,.006,.012))
	for side in [-1.0,1.0]:
		if side<0:
			for span in [Vector2(-9.85,3.5),Vector2(5.5,9.85)]:
				var bounds:Vector2=span
				_part("interior","steel",Vector3(-8.32,.09,(bounds.x+bounds.y)*.5),Vector3(.055,.18,bounds.y-bounds.x))
				_part("interior","trim",Vector3(-8.30,.19,(bounds.x+bounds.y)*.5),Vector3(.06,.025,bounds.y-bounds.x))
		else:
			var spans := [Vector2(-9.85,9.85)]
			if get_parent().has_meta("retained_campus_review"):
				spans=[Vector2(-9.85,3.35),Vector2(5.65,9.85)]
			for span: Vector2 in spans:
				_part("interior","steel",Vector3(8.32,.09,(span.x+span.y)*.5),Vector3(.055,.18,span.y-span.x))
				_part("interior","trim",Vector3(8.30,.19,(span.x+span.y)*.5),Vector3(.06,.025,span.y-span.x))
	_part("interior","steel",Vector3(0,.09,9.82),Vector3(16.7,.18,.05))
	_part("interior","steel",Vector3(4.9,.09,-9.82),Vector3(7,.18,.05))
	_part("interior","steel",Vector3(-4.9,.09,-9.82),Vector3(7,.18,.05))
	for x in [-6.0,6.0]:
		for z in [-7.0,-1.0,5.0]:
			_part("interior","steel",Vector3(x,3.30,z),Vector3(.85,.07,.85))
			for i in range(7):
				_part("interior","black",Vector3(x-.33+i*.11,3.258,z),Vector3(.05,.012,.69))
	for z in [-7.5,-2.5,2.5,7.5]:
		for x in [-3.7,3.7]:
			if z < 6.05 or x > 0.0:
				_part("interior","steel",Vector3(x,3.317,z),Vector3(3.34,.04,.38))
	# Floor inlay defines the two circulation zones without collision.
	for x in [-1.55,1.55]:
		_part("interior","trim",Vector3(x,.007,1.1),Vector3(.035,.008,17.0))
	# Partition trim and a framed security door, outside the mission paths.
	for x in [-1.35,1.35]:
		_part("interior","trim",Vector3(x,1.45,-7.49),Vector3(.08,2.90,.09))
	_part("interior","trim",Vector3(0,2.85,-7.49),Vector3(2.78,.10,.09))

# The building structure, facade and executive terrace share the same
# vertical datum. All heights are metres above HQ ground-floor finish.
func _facade() -> void:
	var parent:=get_parent()
	var staff_preview:=parent!=null and parent.has_meta("staff_core_preview")
	# One panel band per actual floor, with opaque reflective glazing
	# backed by the shell. Spandrels conceal the structural slab edges.
	# Level 13's east wall is a real glazed suite / terrace, not a decal.
	for level in range(1,Executive.FLOOR+1):
		var base := float(level)*Workfloor.FLOOR_HEIGHT
		var y := base+CURTAIN_BAY_CENTER
		for side in [-1.0,1.0]:
			for bay in range(7):
				var x := -7.2+bay*2.4
				var key := "glass_lit" if (bay+level*3+int(side))%9==0 else ("glass_dark" if (bay+level)%4==0 else "glass")
				_part("tower",key,Vector3(x,y,side*10.15),Vector3(2.28,CURTAIN_BAY_HEIGHT,.045))
			_part("tower","steel",Vector3(0,base-.15,side*10.15),Vector3(17,CURTAIN_SPANDREL_HEIGHT,.065))
			# On the terrace side stop above the last opaque story. The
			# real crown window, mullions and balcony own the final level.
			if side>0 and level==Executive.FLOOR:
				continue
			for bay in range(8):
				var z := -8.75+bay*2.5
				var key := "glass_dark" if (bay+level)%5==0 else "glass"
				if staff_preview and side>0 and level<=StaffSite.LAST:
					for span:Vector2 in StaffSite.spans(z,2.37):
						_part("tower",key,Vector3(side*8.65,y,(span.x+span.y)*.5),Vector3(.045,CURTAIN_BAY_HEIGHT,span.y-span.x))
				else:
					_part("tower",key,Vector3(side*8.65,y,z),Vector3(.045,CURTAIN_BAY_HEIGHT,2.37))
			_part("tower","steel",Vector3(side*8.65,base-.15,0),Vector3(.065,CURTAIN_SPANDREL_HEIGHT,20.2))
	# Tall continuous mullions terminate at the roof or the terrace slab,
	# not halfway through the last glazing band.
	var bottom := Workfloor.FLOOR_HEIGHT-.33
	var top := Executive.BASE+3.35
	for side in [-1.0,1.0]:
		for bay in range(8):
			_part("tower","trim",Vector3(-8.4+bay*2.4,(bottom+top)*.5,side*10.19),Vector3(.065,top-bottom,.12))
		var side_top := Executive.BASE-.30 if side>0 else top
		for bay in range(9):
			var z:float=-10+bay*2.5
			if staff_preview and side>0 and z>StaffSite.PORTAL_MIN and z<StaffSite.PORTAL_MAX:
				var start:=StaffSite.FIRST*StaffSite.PITCH
				var end:=StaffSite.LAST*StaffSite.PITCH+3.35
				for span:Vector2 in [Vector2(bottom,start),Vector2(end,side_top)]:
					if span.y>span.x:
						_part("tower","trim",Vector3(side*8.69,(span.x+span.y)*.5,z),Vector3(.12,span.y-span.x,.065))
			else:
				_part("tower","trim",Vector3(side*8.69,(bottom+side_top)*.5,z),Vector3(.12,side_top-bottom,.065))

func _entrance() -> void:
	# Ground-floor curtain-wall base: opaque reflective spandrel finish
	# against the existing baked walls, never pretend these are see-through
	# rooms. All vertical finish is mounted outside the wall face.
	for side in [-1.0,1.0]:
		for bay in range(3):
			var x: float = side*(2.48+bay*2.27)
			_part("entry","glass_dark",Vector3(x,1.74,-10.153),Vector3(2.17,2.44,.045))
			_part("entry","stone",Vector3(x,.27,-10.17),Vector3(2.17,.48,.10))
			_part("entry","steel",Vector3(x,3.12,-10.18),Vector3(2.17,.24,.13))
		for x in [1.34,3.61,5.88,8.15]:
			_part("entry","trim",Vector3(side*x,1.70,-10.18),Vector3(.075,3.32,.11))
		# Load-bearing-looking portal cheeks sit against the existing front
		# wall, wholly beyond the clear employee doorway.
		_part("entry","steel",Vector3(side*1.62,1.70,-10.29),Vector3(.54,3.40,.34))
		_part("entry","trim",Vector3(side*1.37,1.43,-10.47),Vector3(.045,2.78,.055))
		_part("entry","black",Vector3(side*1.52,.055,-10.49),Vector3(.27,.11,.39))
	# Continuous plinth cap and head tie the portal into the facade.
	_part("entry","trim",Vector3(0,3.44,-11.96),Vector3(5.8,.16,.035))
	_part("entry","black",Vector3(0,3.286,-10.98),Vector3(5.56,.024,1.72))
	for x in [-1.88,1.88]:
		_part("entry","signal",Vector3(x,3.266,-10.98),Vector3(.92,.018,.052))
	# Door tracks and threshold read as an open, sheltered portal. No
	# raised step or props within the employee lane or camera path.
	_part("entry","trim",Vector3(0,2.79,-10.32),Vector3(2.60,.045,.08))
	_part("entry","rubber",Vector3(0,.008,-9.55),Vector3(2.38,.012,.72))
	for x in [-1.22,1.22]:
		_part("entry","trim",Vector3(x,.013,-9.55),Vector3(.035,.012,.72))

func _desk(at: Vector3,width: float,depth: float,finish: String,executive: bool=false) -> void:
	_part("furniture",finish,at+Vector3(0,1.025,0),Vector3(width,.11,depth))
	_part("furniture","trim",at+Vector3(0,1.05,depth*.5+.008),Vector3(width,.035,.025))
	for side in [-1.0,1.0]:
		_part("furniture","steel",at+Vector3(side*(width*.5-.10),.49,0),Vector3(.065,.98,depth-.12))
		_part("furniture","rubber",at+Vector3(side*(width*.5-.10),.035,0),Vector3(.11,.07,depth-.08))
	_part("furniture",finish,at+Vector3(0,.57,-depth*.28),Vector3(width-.26,.62,.075))
	# Locking drawer pedestal with seams and handles, under the existing footprint.
	var drawer := at+Vector3(width*.5-.36,.49,0)
	_part("furniture",finish,drawer,Vector3(.48,.92,depth-.15))
	for y in [.23,.47,.71]:
		_part("furniture","black",Vector3(drawer.x,y,at.z+depth*.5-.067),Vector3(.44,.013,.018))
		_part("furniture","trim",Vector3(drawer.x,y+.10,at.z+depth*.5-.045),Vector3(.16,.026,.04))
	if executive:
		_part("furniture","walnut",at+Vector3(0,.57,depth*.40),Vector3(width-.20,.80,.09))

func _seated_desk(at:Vector3,dimensions:Vector3) -> void:
	# Thin commercial laminate worktop, open knee space and a narrow
	# storage pedestal. Keep screen/keyboard dimensions independent.
	var w:=dimensions.x
	var h:=dimensions.y
	var d:=dimensions.z
	_part("furniture","laminate",at+Vector3(0,h-.018,0),Vector3(w,.036,d))
	_part("furniture","trim",at+Vector3(0,h-.018,d*.5),Vector3(w,.026,.012))
	for side in [-1.0,1.0]:
		_part("furniture","steel",at+Vector3(side*(w*.5-.065),(h-.036)*.5,0),Vector3(.05,h-.036,d-.10))
		_part("furniture","rubber",at+Vector3(side*(w*.5-.065),.018,0),Vector3(.08,.036,d-.08))
	_part("furniture","steel",at+Vector3(0,h-.12,-d*.32),Vector3(w-.13,.08,.045))
	# Suspended cable basket and short riser are within the desk envelope.
	_part("furniture","steel",at+Vector3(0,h-.14,-d*.26),Vector3(w-.22,.028,.13))
	for side in [-1.0,1.0]:
		_part("furniture","steel",at+Vector3(0,h-.106,-d*.26+side*.062),Vector3(w-.22,.065,.014))
	_part("furniture","black",at+Vector3(-w*.5+.14,h*.40,-d*.32),Vector3(.035,h*.70,.036))
	_part("furniture","black",at+Vector3(-w*.5+.23,h-.10,-d*.26),Vector3(.28,.045,.055))
	_part("furniture","trim",at+Vector3(-w*.5+.23,h-.075,-d*.26),Vector3(.20,.012,.038))
	var x:=w*.5-.24
	_part("furniture","laminate",at+Vector3(x,.31,0),Vector3(.32,.62,d-.17))
	for y in [.17,.37,.56]:
		_part("furniture","trim",at+Vector3(x,y,d*.5-.076),Vector3(.12,.018,.025))

func _monitor(at: Vector3,face: float,key: String) -> void:
	_part("furniture","black",at,Vector3(.71,.43,.048))
	_part("furniture","steel",at+Vector3(0,0,-face*.027),Vector3(.61,.34,.014))
	# Rear ventilation and actual mount housing, inside the monitor depth.
	_part("furniture","black",at+Vector3(0,-.055,-face*.038),Vector3(.16,.14,.028))
	for i in 6:
		_part("furniture","black",at+Vector3(-.19+i*.076,.15,-face*.036),Vector3(.045,.012,.012))
	_part("furniture","desktop"+key,at+Vector3(0,0,face*.038),Vector3(.66,.38,1.0),0.0 if face>0 else PI,"quad")
	_part("furniture","steel",at-Vector3.UP*.24,Vector3(.07,.18,.08))
	_part("furniture","steel",at-Vector3.UP*.29,Vector3(.37,.04,.23))
	_part("furniture","black",at+Vector3(0,-.23,-face*.055),Vector3(.018,.15,.018))
	_part("furniture","signal",at+Vector3(.30,-.195,face*.037),Vector3(.025,.013,.008))


func _keyboard(at: Vector3) -> void:
	_part("furniture","black",at,Vector3(.43,.035,.155))
	for row in range(4):
		for col in range(12):
			_part("furniture","steel",at+Vector3(-.194+col*.035,.021,-.058+row*.035),Vector3(.027,.009,.026))
	_part("furniture","rubber",at+Vector3(.33,.003,0),Vector3(.18,.012,.21))
	_part("furniture","black",at+Vector3(.33,.035,0),Vector3(.08,.055,.13))

func _chair(at: Vector3,face: float,executive: bool=false) -> void:
	_chair_poses.append(ChairAsset.pose(at,face,1.13 if executive else 1.08))
	_part_count+=1


func _paperwork(at: Vector3,yaw: float) -> void:
	_part("furniture","paper",at,Vector3(.29,.024,.22),yaw)
	for i in range(4):
		_part("furniture","paper",at+Vector3(.007*i,.014+i*.002,-.003*i),Vector3(.28,.003,.21),yaw)
	_part("furniture","blue",at+Vector3(.09,.029,0),Vector3(.13,.008,.012),yaw)

func _workplaces() -> void:
	var desk04_drop := GroundLayout.desktop_offset(GroundLayout.DESK_04)
	var records_drop := GroundLayout.desktop_offset(GroundLayout.RECORDS_DESK)
	_seated_desk(GroundLayout.DESK_04_CENTER,GroundLayout.DESK_04)
	_monitor(Vector3(4.55,1.39+desk04_drop,1.60),1.0,"blue")
	_keyboard(Vector3(4.55,1.10+desk04_drop,1.88))
	_chair_poses.append(ChairAsset.pose(Vector3(4.5,0,2.55),-1.0,1.0))
	_part_count+=1
	_seated_desk(GroundLayout.RECORDS_CENTER,GroundLayout.RECORDS_DESK)
	_desk(Vector3(5,0,-5.4),3.8,1.0,"walnut",true)
	_desk(Vector3(-5,0,-5.4),2.7,1.0,"laminate")
	_desk(Vector3(5,0,6.5),3.0,.9,"laminate")
	_monitor(Vector3(-5.40,1.39+records_drop,2.40),1.0,"signal")
	_monitor(Vector3(-4.65,1.39+records_drop,2.40),1.0,"amber")
	_monitor(Vector3(5.85,1.39,-5.46),-1.0,"signal")
	_monitor(Vector3(-5.55,1.39,-5.46),-1.0,"blue")
	_monitor(Vector3(4.35,1.39,6.5),1.0,"signal")
	_keyboard(Vector3(-5.08,1.10+records_drop,2.78))
	_keyboard(Vector3(5.8,1.10,-5.72))
	_keyboard(Vector3(-5.55,1.10,-5.72))
	_keyboard(Vector3(4.4,1.10,6.76))
	_chair(Vector3(5,0,-6.65),1.0,true)
	_chair(Vector3(-5,0,-6.65),1.0)
	_paperwork(Vector3(4.22,1.10,-5.26),.13)
	_paperwork(Vector3(-4.1,1.10,-5.51),-.09)
	_paperwork(Vector3(6.15,1.10,6.5),.05)
	# Reuse existing desk/desktop batches and imported task-chair mesh.
	for i in GroundLayout.ANALYST_CENTERS.size():
		var at: Vector3 = GroundLayout.ANALYST_CENTERS[i]
		_seated_desk(at,GroundLayout.ANALYST_DESK)
		_monitor(at+Vector3(0,1.06,-.17),1.0,"blue" if i==0 else "signal")
		_keyboard(at+Vector3(0,.77,.16))
		_chair_poses.append(ChairAsset.pose(at+GroundLayout.ANALYST_CHAIR_OFFSET,-1.0,1.0))
		_part_count+=1
		_paperwork(at+Vector3(-.50,.762,.12),.08 if i==0 else -.07)
	# Cable raceway along west wall, not across walking lanes.
	_part("interior","steel",Vector3(-8.30,.32,1.0),Vector3(.09,.15,4.0))

func _lobby() -> void:
	# Reuse the existing finish as independent moving leaf batches.
	# Keep every surface inside the 240 mm wall depth when pocketed.
	for side in [-1.0,1.0]:
		var zone := "gateleft" if side < 0.0 else "gateright"
		# The actual moving pane is transparent; only these perimeter
		# extrusions and kick plate are opaque. Both faces share a frame.
		for dx in [-.606,.606]:
			_part(zone,"steel",Vector3(side*.65+dx,1.40,-7.65),Vector3(.078,2.78,.10))
		for y in [.055,2.745]:
			_part(zone,"steel",Vector3(side*.65,y,-7.65),Vector3(1.29,.09,.10))
		_part(zone,"steel",Vector3(side*.65,.23,-7.65),Vector3(1.134,.26,.095))
		# A slim etched manifestation band is part of the glazing assembly.
		_part(zone,"trim",Vector3(side*.65,1.23,-7.65),Vector3(1.134,.045,.041))
		_part("interior","trim",Vector3(side*1.55,1.10,-8.1),Vector3(.26,.045,.28))
		# The badge reader itself owns the access indicator; do not cover
		# its dynamic face with a permanently red decorative overlay.
	_part("interior","trim",Vector3(0,2.92,-7.80),Vector3(.37,.04,.035))
	# Public entry threshold and tactile mat edge: flat and non-obstructive.
	_part("interior","trim",Vector3(0,.008,-9.96),Vector3(2.54,.012,.22))
	# Flush CCTV mounting plate and cylindrical lens, no surveillance simulation.
	for x in [-7.8,7.8]:
		_part("interior","steel",Vector3(x,3.24,-8.0),Vector3(.26,.09,.23))
		_part("interior","porcelain",Vector3(x,3.09,-8.0),Vector3(.20,.22,.20),0.0,"cyl")
		_part("interior","black",Vector3(x,2.965,-8.0),Vector3(.11,.045,.11),0.0,"cyl")

## Pre-batch source transforms from the exact live furniture recipe.
func _survey_workplaces() -> void:
	var box:=BoxMesh.new()
	box.size=Vector3.ONE
	var cylinder:=CylinderMesh.new()
	cylinder.top_radius=.5
	cylinder.bottom_radius=.5
	cylinder.height=1.0
	cylinder.radial_segments=16
	for id: String in _groups:
		if not id.begins_with("furniture_") or id.begins_with("furniture_desktop") or id.begins_with("furniture_signal_") or id.ends_with("_quad"):
			continue
		var key:String=id.get_slice("_",1)
		var mesh:Mesh=cylinder if id.ends_with("_cyl") else box
		static_workplace_sources.append({"id":"Core_"+id,"mesh":mesh,"poses":_groups[id],"override":_material(key)})
	static_workplace_sources.append({"id":"CoreTaskChairs","mesh":ChairAsset.mesh_resource(),"poses":_chair_poses,"override":null})
