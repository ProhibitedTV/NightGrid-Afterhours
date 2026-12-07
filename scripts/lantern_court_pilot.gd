extends Node3D
## Bounded v3 parcel preview. Existing buildings, shops and street remain unchanged.
const Detail = preload("res://scripts/foundry_court_details.gd")
const Botanical = preload("res://scripts/botanical_bank.gd")
const BLOCK = Vector2i(0, 2)
const ORIGIN = Vector3(29, 0, 145)
const Materials = preload("res://scripts/material_library.gd")

func _ready() -> void:
	var pavers := Materials.surface("PHOTO_SIDEWALK", Color("778589"))
	var brass := Materials.surface("METAL", Color("b88653"))
	var steel := Materials.surface("METAL", Color("252d34"))
	var dark := Materials.surface("CONCRETE", Color("42494a"))
	var wood := Materials.surface("WOOD", Color("795234"))
	var enamel := Materials.surface("METAL", Color("143a3d"))
	var agave := StandardMaterial3D.new()
	agave.albedo_color = Color("426956")
	agave.roughness = .84
	agave.cull_mode = BaseMaterial3D.CULL_DISABLED
	var grass := agave.duplicate() as StandardMaterial3D
	grass.albedo_color = Color("667653")
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color("ffe0a3")
	lamp.emission_enabled = true
	lamp.emission = Color("ffb967")
	lamp.emission_energy_multiplier = .65

	# Preserve existing curb, ramp, destination, public sidewalk and bus stop.
	_box("LanePavers", Vector3(28.9,.164,141.2), Vector3(4.0,.028,27.6), pavers)
	_box("CourtyardPavers", Vector3(29,.164,160.25), Vector3(24,.028,10.5), pavers)
	for x in [27.05,30.75]:
		_box("BrassLaneInlay", Vector3(x,.185,141.1), Vector3(.045,.009,27.2), brass)
	for i in range(6):
		_box("LinearDrain", Vector3(28.94,.185,131.3 + i * 3.42),Vector3(.18,.009,1.16),steel)
	for x in [25.0,29.0,33.0]:
		_box("CourtJoint",Vector3(x,.181,160.25),Vector3(.025,.008,10.35),steel)
	for z in [157.65,162.85]:
		_box("CourtJoint",Vector3(29,.181,z),Vector3(23.8,.009,.025),steel)

	for z in [132.45,139.25,146.1]:
		_box("WallLampBase", Vector3(31.19,3.11,z), Vector3(.13,.25,.62), steel)
		_box("SconceHood", Vector3(31.089,3.136,z), Vector3(.119,.055,.65), steel)
		_box("WallLampLens", Vector3(31.085,3.05,z), Vector3(.043,.075,.44), lamp)
		_light(Vector3(30.93,2.93,z), .66, 4.2)

	# A pair of overhead wayfinding frames, no posts in pedestrian clearance.
	for z in [130.65,151.7]:
		_box("OverheadBeam",Vector3(28.88,3.92,z),Vector3(4.98,.23,.25),steel,true)
		_box("SignPlate", Vector3(28.88,3.68,z-.02), Vector3(2.96,.48,.12), enamel,true)
		_box("SignTrim", Vector3(28.88,3.423,z-.09), Vector3(2.92,.035,.034), brass)
		_text("SERVICE LANE" if z < 140 else "FOUNDRY COURT", Vector3(28.88,3.68,z-.087), PI, .0074)

	# Keep the existing central dumpster in place. The lane bypass is to its east.
	for x in [19.6, 36.75]:
		_box("PlanterBase",Vector3(x,.57,164.61),Vector3(4.05,.82,1.4),dark,true)
		_box("PlanterLip",Vector3(x,1.00,164.61),Vector3(4.12,.09,1.47),brass)
		_box("PlanterSoil",Vector3(x,1.055,164.61),Vector3(3.88,.045,1.23),dark)
		for i in range(7):
			var leaf := MeshInstance3D.new()
			var mesh := Botanical.mesh_for("agave" if i % 3 == 0 else "grass", 1)
			assert(mesh != null)
			var bounds := mesh.get_aabb()
			var scale_factor := (.53 + .09 * (i % 3)) / bounds.size.y
			leaf.mesh = mesh
			leaf.material_override = agave if i % 3 == 0 else grass
			leaf.scale = Vector3.ONE * scale_factor
			leaf.position = Vector3(x - 1.68 + i * .56, 1.078 - bounds.position.y * scale_factor, 164.60 + .11 * (i % 2)) - ORIGIN
			leaf.rotation.y = i * 2.39996
			add_child(leaf)
		for side in [-1.0,1.0]:
			_box("BenchFoot",Vector3(x+side*1.22,.31,163.22),Vector3(.11,.34,.48),steel,true)
		_box("BenchSeatCollider",Vector3(x,.46,163.22),Vector3(3.07,.085,.51),steel,true)
		for i in range(5):
			_box("SeatSlat", Vector3(x,.526,163.02+i*.10),Vector3(3.07,.044,.073),wood)
	for x in [23.9,34.1]:
		_box("CourtBollard",Vector3(x,.51,164.2),Vector3(.16,.72,.16),steel,true)
		_box("CourtBollardLens",Vector3(x,.87,164.2),Vector3(.166,.07,.166),lamp)
		_light(Vector3(x,.85,164.03), .39, 3.6)

	Detail.dress(self, steel, brass, dark)

func _box(label: String, at: Vector3, size: Vector3, mat: Material, solid: bool = false) -> void:
	var node := MeshInstance3D.new()
	node.name = label
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = mat
	node.position = at - ORIGIN
	add_child(node, true)
	if solid:
		var body := StaticBody3D.new()
		body.name = "Physical"
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collider.shape = shape
		body.add_child(collider)
		node.add_child(body)

func _light(at: Vector3, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at - ORIGIN
	light.light_color = Color("ffbd79")
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	add_child(light)

func _text(title: String, at: Vector3, angle: float, pixel_size: float) -> void:
	var mark := Label3D.new()
	mark.text = title
	mark.font_size = 43
	mark.pixel_size = pixel_size
	mark.modulate = Color("f1d6a6")
	mark.outline_size = 0
	mark.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	mark.position = at - ORIGIN
	mark.rotation.y = angle
	add_child(mark)
