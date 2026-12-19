extends SceneTree
## Authoring only. Build the same shared hospitality meshes once, outside streaming.
const FILE = "res://assets/art/anubis/hospitality/service_fit.res"

func _initialize() -> void:
	var bank := Resource.new()
	bank.set_meta("plates",plates())
	for id in ["grinder","taps"]:
		bank.set_meta(id,appliance(id))
	var error := ResourceSaver.save(bank,FILE,ResourceSaver.FLAG_COMPRESS)
	print("SERVICE FIT ",error_string(error))
	quit(int(error != OK))

static func plates() -> ArrayMesh:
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
	return builder.commit()

static func appliance(id: String) -> ArrayMesh:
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
	return result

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
