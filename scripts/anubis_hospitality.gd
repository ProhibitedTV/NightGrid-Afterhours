extends RefCounted
## Actual venue furnishings, fitted to existing table and counter tops.
## Shared imported mesh cache; the room owns all instances and no new physics/process callbacks.
const Baked = preload("res://scripts/anubis_fitted_dressing.gd")
const SHAKER = preload("res://assets/art/anubis/hospitality/shaker.glb")
const CUP = preload("res://assets/art/anubis/hospitality/cup.glb")
const ESPRESSO = preload("res://assets/art/anubis/hospitality/espresso.glb")
static var _plate_stack: ArrayMesh
static var _ceramic: StandardMaterial3D
static var _appliance_meshes: Dictionary = {}

static func dress(room: Node3D, kind: String) -> void:
	if kind != "CAFE" and kind != "BAR":
		return
	var group := Node3D.new()
	group.name = "AnubisHospitality"
	room.add_child(group)
	# Existing counter top: y=1.885, 4.45 x 1.40 m. Keep the central host sightline clear.
	if kind == "CAFE":
		Baked.place(group,"Espresso",ESPRESSO,"espresso",Vector3(.78,.53,.58),Vector3(-1.45,1.885,-5.72))
		_place_appliance(group,"Grinder","grinder",Vector3(1.45,1.885,-5.72))
		# Existing table tops: y=.915. Six tables, separated cups and plate stacks.
		var i := 0
		for x in [-5.1,5.1]:
			for z in [-4.1,.5,4.5]:
				Baked.place(group,"Cup%d"%i,CUP,"cup",Vector3(.19,.14,.19),Vector3(x-.36,.915,z))
				_place_plates(group,"Plates%d"%i,Vector3(x+.36,.915,z))
				i += 1
	else:
		_place_appliance(group,"Taps","taps",Vector3(-1.45,1.885,-5.72))
		Baked.place(group,"Shaker",SHAKER,"shaker",Vector3(.12,.28,.12),Vector3(1.45,1.885,-5.72))

## Actual physical Helix lot. Reuse its six authored support surfaces, not the
## remote-room coordinates. Appliances and cups never add new obstacles.
static func dress_physical_cafe(lot: Node3D, tops: Array[Vector3]) -> void:
	if tops.size() != 6 or lot.has_node("AnubisHospitality"):
		return
	var group := Node3D.new()
	group.name = "AnubisHospitality"
	lot.add_child(group)
	var service := tops[0]
	Baked.place(group,"Espresso",ESPRESSO,"espresso",Vector3(.78,.53,.58),service+Vector3(0,0,-.53))
	_place_appliance(group,"Grinder","grinder",service+Vector3(0,0,.53))
	for i in tops.size():
		var at: Vector3 = tops[i]
		Baked.place(group,"Cup%d"%i,CUP,"cup",Vector3(.19,.14,.19),at+Vector3(-.52,0,-.23))
		_place_plates(group,"Plates%d"%i,at+Vector3(.52,0,.23))

## One shared static mesh, no physics or per-frame callbacks. Replaces the
## disconnected multi-object reconstruction while its single-stack alternate is reviewed.
static func _place_plates(parent: Node3D, label: String, bottom: Vector3) -> void:
	if _plate_stack == null:
		var plate := CylinderMesh.new()
		plate.top_radius = .13
		plate.bottom_radius = .108
		plate.height = .022
		plate.radial_segments = 32
		plate.rings = 1
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(4):
			builder.append_from(plate,0,Transform3D(Basis.IDENTITY,Vector3(0,.011+float(i)*.022,0)))
		_plate_stack = builder.commit()
		_ceramic = StandardMaterial3D.new()
		_ceramic.albedo_color = Color("d7d8d4")
		_ceramic.roughness = .28
	var view := MeshInstance3D.new()
	view.name = label
	view.mesh = _plate_stack
	view.material_override = _ceramic
	view.position = bottom
	view.set_meta("anubis_authored_fallback","plates")
	parent.add_child(view)

## Authored stand-ins for unresolved grinder and malformed tap cluster.
## Shared mesh surfaces, no physical or per-frame callbacks.
static func _place_appliance(parent: Node3D,label: String,id: String,bottom: Vector3) -> void:
	if not _appliance_meshes.has(id):
		var result := ArrayMesh.new()
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		if id == "grinder":
			_appliance_box(tool,Vector3(0,.025,0),Vector3(.28,.05,.34))
			_appliance_box(tool,Vector3(0,.18,.035),Vector3(.22,.26,.23))
			_appliance_box(tool,Vector3(0,.19,-.12),Vector3(.16,.06,.08))
		else:
			_appliance_box(tool,Vector3(0,.025,0),Vector3(.60,.05,.34))
			_appliance_box(tool,Vector3(0,.33,.04),Vector3(.56,.065,.065))
			for x in [-.21,.21]:
				_appliance_cylinder(tool,Vector3(x,.165,.04),.036,.28)
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color("8f969d")
		steel.metallic = .75
		steel.roughness = .32
		tool.set_material(steel)
		tool.commit(result)
		tool = SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		if id == "grinder":
			_appliance_cylinder(tool,Vector3(0,.40,.035),.107,.18)
			_appliance_cylinder(tool,Vector3(0,.50,.035),.12,.02)
			_appliance_box(tool,Vector3(0,.10,-.13),Vector3(.14,.035,.10))
		else:
			for x in [-.21,0,.21]:
				_appliance_box(tool,Vector3(x,.405,.04),Vector3(.037,.14,.046))
				_appliance_box(tool,Vector3(x,.31,-.045),Vector3(.045,.04,.14))
				_appliance_cylinder(tool,Vector3(x,.27,-.115),.023,.075)
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color("282e35")
		dark.roughness = .45
		tool.set_material(dark)
		tool.commit(result)
		_appliance_meshes[id] = result
	var view := MeshInstance3D.new()
	view.name = label
	view.mesh = _appliance_meshes[id]
	view.position = bottom
	view.set_meta("anubis_authored_fallback",id)
	parent.add_child(view)

static func _appliance_box(tool: SurfaceTool, at: Vector3, size: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	tool.append_from(mesh,0,Transform3D(Basis.IDENTITY,at))

static func _appliance_cylinder(tool: SurfaceTool, at: Vector3, radius: float, height: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	tool.append_from(mesh,0,Transform3D(Basis.IDENTITY,at))
