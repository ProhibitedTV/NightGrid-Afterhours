extends RefCounted
## Repair equipment stays inside the transient service room. Only floor props
## receive fitted collision; bench-top equipment sits above existing solids.
## Signed review found all seven source poses unresolved or unusable. Preserve
## the authored placement envelopes using cached, dimensioned service models.
static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}

static func dress(room: Node3D, kind: String) -> void:
	if kind != "GARAGE" and kind != "UTILITY":
		return
	var group := Node3D.new()
	group.name = "AnubisServiceEquipment"
	room.add_child(group)
	if kind == "GARAGE":
		# Rear side bays, outside the central aisle and existing vehicle-lift strips.
		_place(group,"Jack","jack",Vector3(.58,.26,1.08),Vector3(-6.65,0,-7.25),true)
		_place(group,"Compressor","compressor",Vector3(.95,.88,.65),Vector3(-5.2,0,-7.75),true)
		_place(group,"Chest","chest",Vector3(.95,1.13,.65),Vector3(5.2,0,-7.75),true)
		_place(group,"Tires","tires",Vector3(.78,.93,.78),Vector3(6.65,0,-7.25),true)
		# Existing service workbench has a top at y=1.805.
		_place(group,"Welder","welder",Vector3(.52,.48,.42),Vector3(-5.3,1.805,-4.6))
	else:
		_place(group,"Cabinet","cabinet",Vector3(.96,1.85,.55),Vector3(-5.3,0,-7.75),true)
		_place(group,"Junction","junction",Vector3(.45,.56,.24),Vector3(5.3,1.805,-4.6))

static func _material(tint: String) -> StandardMaterial3D:
	if not _materials.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(tint)
		mat.roughness = .68
		_materials[tint] = mat
	return _materials[tint]

# normalized box pieces, position relative to floor/bench, dimensions within envelope.
static func _piece(parts: Dictionary, color: String, center: Vector3, size: Vector3) -> void:
	if not parts.has(color):
		parts[color] = []
	parts[color].append([center,size])

static func _build(id: String, envelope: Vector3) -> ArrayMesh:
	var parts: Dictionary = {}
	var steel := "65737c"
	var dark := "293039"
	var accent := "ad6b39"
	match id:
		"jack":
			_piece(parts,accent,Vector3(0,.19,0),Vector3(.64,.34,.90))
			_piece(parts,steel,Vector3(0,.57,-.14),Vector3(.52,.30,.38))
			_piece(parts,dark,Vector3(0,.88,-.14),Vector3(.28,.20,.23))
			for x in [-.4,.4]:
				for z in [-.33,.33]:
					_piece(parts,dark,Vector3(x,.17,z),Vector3(.18,.32,.18))
		"compressor":
			_piece(parts,steel,Vector3(0,.30,0),Vector3(.92,.48,.78))
			_piece(parts,dark,Vector3(0,.66,-.08),Vector3(.60,.24,.48))
			_piece(parts,steel,Vector3(0,.89,-.08),Vector3(.35,.20,.32))
			for x in [-.35,.35]:
				_piece(parts,dark,Vector3(x,.08,0),Vector3(.20,.16,.67))
			_piece(parts,accent,Vector3(.38,.63,.22),Vector3(.18,.13,.15))
		"chest":
			_piece(parts,accent,Vector3(0,.53,0),Vector3(.94,.84,.90))
			_piece(parts,steel,Vector3(0,.97,0),Vector3(1,.06,1))
			for i in range(5):
				var y := .20+float(i)*.15
				_piece(parts,dark,Vector3(0,y,.463),Vector3(.85,.12,.04))
				_piece(parts,steel,Vector3(0,y,.49),Vector3(.48,.025,.02))
			for x in [-.38,.38]:
				for z in [-.35,.35]:
					_piece(parts,dark,Vector3(x,.06,z),Vector3(.15,.12,.15))
		"welder":
			_piece(parts,accent,Vector3(0,.43,0),Vector3(.95,.72,.94))
			_piece(parts,dark,Vector3(0,.52,.48),Vector3(.80,.44,.04))
			_piece(parts,steel,Vector3(0,.92,0),Vector3(.48,.12,.18))
			for x in [-.23,.23]:
				_piece(parts,steel,Vector3(x,.48,.49),Vector3(.16,.14,.02))
			for x in [-.32,.32]:
				_piece(parts,dark,Vector3(x,.04,0),Vector3(.18,.08,.72))
		"cabinet","junction":
			_piece(parts,steel,Vector3(0,.50,0),Vector3(.96,1,.90))
			_piece(parts,dark,Vector3(0,.52,.465),Vector3(.84,.89,.04))
			_piece(parts,steel,Vector3(0,.52,.48),Vector3(.76,.81,.02))
			_piece(parts,dark,Vector3(.29,.52,.49),Vector3(.05,.18,.02))
			for i in range(4):
				_piece(parts,dark,Vector3(0,.17+float(i)*.035,.49),Vector3(.45,.012,.02))
		"tires":
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			var tire := TorusMesh.new()
			tire.inner_radius = .22
			tire.outer_radius = .39
			tire.rings = 32
			tire.ring_segments = 12
			for i in range(5):
				tool.append_from(tire,0,Transform3D(Basis.IDENTITY,Vector3(0,.085+float(i)*.17,0)))
			tool.set_material(_material(dark))
			return tool.commit()
	var mesh := ArrayMesh.new()
	for color in parts:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in parts[color]:
			var box := BoxMesh.new()
			box.size = part[1] * envelope
			tool.append_from(box,0,Transform3D(Basis.IDENTITY,part[0] * envelope))
		tool.set_material(_material(color))
		tool.commit(mesh)
	return mesh

static func _place(parent: Node3D,label: String,id: String,envelope: Vector3,bottom: Vector3,solid: bool=false) -> void:
	if not _meshes.has(id):
		_meshes[id] = _build(id,envelope)
	var view := MeshInstance3D.new()
	view.name = label
	view.mesh = _meshes[id]
	# Seat even the tire torus on the exact support plane.
	var raw: AABB = view.mesh.get_aabb()
	view.position = bottom-Vector3(0,raw.position.y,0)
	view.set_meta("anubis_authored_fallback",id)
	parent.add_child(view)
	if solid:
		var bounds: AABB = view.transform * view.mesh.get_aabb()
		var body := StaticBody3D.new()
		body.name = label+"Collision"
		body.position = bounds.get_center()
		var shape := BoxShape3D.new()
		shape.size = bounds.size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		parent.add_child(body)
