extends RefCounted
## Foundry Court period details, applied only to the opt-in parcel.
const Masonry = preload("res://scripts/photo_masonry.gd")
const WorldPlan = preload("res://scripts/world_plan.gd")
const Materials = preload("res://scripts/material_library.gd")

static func dress(court: Node3D, steel: Material, brass: Material, dark: Material) -> void:
	var visual := {}
	var clay := Masonry.surface(Color("572e24"))
	var smoke_brick := Masonry.surface(Color("4d4441"))
	var sill := Materials.surface("PHOTO_CURB", Color("626762"))
	var copper := Materials.surface("METAL", Color("71563d"))
	var paint := Materials.surface("METAL", Color("414d45"))
	var rust := Materials.surface("METAL", Color("805132"))
	for which in range(2):
		var lot := court.get_parent().get_node("WalkInLot_%d" % which) as Node3D
		var profile := WorldPlan.lot_profile(0, 2, which)
		var inward := 1.0 if which == 0 else -1.0
		# Fit the veneer to the generated walls. No doorway or physics ownership changes.
		var x := lot.position.x + inward * float(profile["width"]) * .5
		var n := maxf(127.4, lot.position.z + .23)
		var s := minf(151.3, lot.position.z + float(profile["depth"]) - .21)
		var z := (s + n) * .5
		var clad_front := lot.position.z + .04
		var clad_rear := lot.position.z + float(profile["depth"]) + .018
		var clad_span := clad_rear - clad_front
		var clad_center := lerpf(clad_front,clad_rear,.5)
		_piece(visual, clay if which == 0 else smoke_brick, Vector3(x+inward*.013,2.34,clad_center), Vector3(.036,4.36,clad_span))
		_piece(visual, dark, Vector3(x+inward*.032,.36,clad_center), Vector3(.050,.41,clad_span))
		_piece(visual, sill, Vector3(x+inward*.041,.59,clad_center), Vector3(.079,.075,clad_span))
		_piece(visual, sill, Vector3(x+inward*.039,4.55,clad_center), Vector3(.072,.13,clad_span))
		for t in [.15,.52,.88]:
			var drain_z := lerpf(n,s,t)
			_piece(visual, rust, Vector3(x+inward*.076,2.40,drain_z), Vector3(.079,4.54,.102))
			for y in [.51,1.64,2.77,4.11]:
				_piece(visual, steel, Vector3(x+inward*.076,y,drain_z), Vector3(.112,.054,.127))
			_piece(visual, steel, Vector3(x+inward*.090,.23,drain_z), Vector3(.168,.15,.30))
		for t in [.32,.71]:
			var vent_z := lerpf(n,s,t)
			_piece(visual, steel, Vector3(x+inward*.038,1.03,vent_z), Vector3(.09,.55,.89))
			_piece(visual, dark, Vector3(x+inward*.092,1.03,vent_z), Vector3(.026,.43,.75))
			for v in range(6):
				_piece(visual, paint, Vector3(x+inward*.106,.854+v*.071,vent_z), Vector3(.058,.026,.72))
			for side in [-1.0,1.0]:
				_piece(visual, brass, Vector3(x+inward*.102,1.24,vent_z+side*.376), Vector3(.018,.041,.04))
		if which == 0:
			# Later retrofit: conduit visibly runs into a junction box above head height.
			_piece(visual, copper, Vector3(x+.068,3.37,z), Vector3(.06,.045,s-n-.25))
			_piece(visual, paint, Vector3(x+.087,3.37,lerpf(n,s,.43)), Vector3(.12,.25,.25))
			for t in [.11,.26,.58,.74,.90]:
				_piece(visual, steel, Vector3(x+.064,3.37,lerpf(n,s,t)), Vector3(.086,.084,.052))
		var rear := lot.position.z + float(profile["depth"])
		var center := lot.position.x
		var span := float(profile["width"]) - .04
		_piece(visual, clay if which == 0 else smoke_brick, Vector3(center,2.34,rear+.012), Vector3(span,4.36,.034))
		_piece(visual, dark, Vector3(center,.36,rear+.030), Vector3(span,.41,.047))
		_piece(visual, sill, Vector3(center,.59,rear+.041), Vector3(span,.075,.079))
		_piece(visual, sill, Vector3(center,4.55,rear+.039), Vector3(span,.13,.072))
		# Sealed hoist openings read as former service entries, not new usable doors.
		var bay := center + inward * 3.65
		_piece(visual, steel, Vector3(bay,1.62,rear+.047),Vector3(2.13,2.91,.065))
		_piece(visual, paint, Vector3(bay,1.61,rear+.088),Vector3(1.88,2.66,.035))
		_piece(visual, sill, Vector3(bay,3.18,rear+.084),Vector3(2.48,.19,.145))
		for row in range(17):
			_piece(visual, steel, Vector3(bay,.37 + row*.149,rear+.116),Vector3(1.84,.024,.024))
		for dir in [-1.0, 1.0]:
			_piece(visual, steel, Vector3(bay + dir*.95,1.60,rear+.111),Vector3(.069,2.72,.058))
		_piece(visual, rust, Vector3(bay,2.74,rear+.124),Vector3(.46,.19,.019))
		_piece(visual, dark, Vector3(bay,.39,rear+.135),Vector3(1.82,.115,.087))

		_upper_elevations(visual, which, lot.position, profile, steel, sill, clay if which == 0 else smoke_brick, paint)

	# Banded hardscape and readable slots rather than painted rectangles.
	for iz in range(13):
		var z := 128.30 + iz * 1.91
		_piece(visual, dark, Vector3(28.9,.183,z), Vector3(3.87,.008,.021))
	for i in range(6):
		var z := 131.3+i*3.42
		for bar in range(15):
			_piece(visual, sill, Vector3(28.94,.194,z-.50+bar*.071), Vector3(.129,.008,.022))
		for side in [-1.0,1.0]:
			_piece(visual, copper, Vector3(28.94+side*.086,.193,z), Vector3(.019,.010,1.16))
	for x in [19.6,36.75]:
		# Existing seat is unchanged; steel straps and through-bolts explain its structure.
		for side in [-1.0,1.0]:
			_piece(visual, steel, Vector3(x+side*1.21,.49,163.22), Vector3(.074,.037,.54))
			for i in range(5):
				_piece(visual, brass, Vector3(x+side*1.22,.551,163.02+i*.10),Vector3(.029,.009,.029))
		for sign in [-1.0,1.0]:
			_piece(visual, sill, Vector3(x+sign*1.96,.57,163.91),Vector3(.12,.77,.037))
		for i in range(3):
			_piece(visual, sill, Vector3(x-1.04+i*1.04,.29,163.906),Vector3(.021,.19,.024))
	for x in [23.9,34.1]:
		_piece(visual, steel, Vector3(x,.176,164.2), Vector3(.32,.043,.32))
		for dx in [-.124,.124]:
			for dz in [-.124,.124]:
				_piece(visual, brass, Vector3(x+dx,.201,164.2+dz), Vector3(.031,.016,.031))
		_piece(visual, steel, Vector3(x,.92,164.2), Vector3(.198,.043,.198))
	_install_batches(court, visual, court.position)

static func _install_batches(parent: Node3D, visual: Dictionary, origin: Vector3) -> void:
	# One batch per material; no light or physics process per decorative element.
	for mat: Material in visual:
		var transforms: Array = visual[mat]
		var multi := MultiMesh.new()
		multi.mesh = BoxMesh.new()
		(multi.mesh as BoxMesh).size = Vector3.ONE
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.instance_count = transforms.size()
		for i in transforms.size():
			var item: Transform3D = transforms[i]
			item.origin -= origin
			multi.set_instance_transform(i, item)
		var batch := MultiMeshInstance3D.new()
		batch.name = "FoundryDetailBatch"
		batch.multimesh = multi
		batch.material_override = mat
		parent.add_child(batch, true)

static func _upper_elevations(visual: Dictionary, which: int, lot: Vector3, profile: Dictionary,
		steel: Material, sill: Material, stone: Material, paint: Material) -> void:
	var width := float(profile["width"])
	var depth := float(profile["depth"])
	var height := float(profile["height"])
	var inward := 1.0 if which == 0 else -1.0
	var x := lot.x + inward * width * .5
	var rear := lot.z + depth
	var center_z := lot.z + depth * .5
	var top := float(int(height / 3.3) - 1) * 3.3 + 1.0
	var bottom := 4.61
	# One continuous field behind the framing. Glass is fitted over a deep dark
	# surround; the exterior stays opaque and does not show through to a room.
	_piece(visual, stone, Vector3(x+inward*.016,(bottom+top)*.5,center_z),Vector3(.043,top-bottom,depth-.08))
	_piece(visual, stone, Vector3(lot.x,(bottom+top)*.5,rear+.016),Vector3(width-.04,top-bottom,.043))
	for edge in [-1.0,1.0]:
		_piece(visual, sill, Vector3(lot.x + edge*(width*.5-.24),(bottom+top)*.5,rear+.06),Vector3(.43,top-bottom,.09))
		_piece(visual, sill, Vector3(x+inward*.061,(bottom+top)*.5,center_z+edge*(depth*.5-.20)),Vector3(.09,top-bottom,.35))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("283842")
	glass.roughness = .37
	glass.metallic = .09
	var lit := glass.duplicate() as StandardMaterial3D
	lit.albedo_color = Color("ac9071")
	lit.emission_enabled = true
	lit.emission = Color("eab588")
	lit.emission_energy_multiplier = .24
	for floor in range(2,int(height/3.3)):
		var y := floor*3.3 + .10
		_piece(visual, sill, Vector3(lot.x,y-1.49,rear+.057),Vector3(width-.10,.13,.094))
		_piece(visual, sill, Vector3(x+inward*.057,y-1.49,center_z),Vector3(.094,.13,depth-.10))
		for column in range(4):
			var cx := lot.x + (column-1.5)*width*.205
			_window(visual, Vector3(cx,y,rear), Vector3.RIGHT, Vector3.BACK, width*.135,
				steel,sill,paint,lit if (floor*7+column*11+which)%5 == 3 else glass)
		for column in range(2):
			var wz := center_z + (column-.5)*depth*.38
			_window(visual, Vector3(x,y,wz), Vector3.BACK, Vector3.RIGHT*inward,2.0,
				steel,sill,paint,lit if (floor*3+column+which)%5 == 2 else glass)

static func _window(visual: Dictionary, at: Vector3, across: Vector3, out: Vector3, width: float,
		steel: Material, sill: Material, paint: Material, pane: Material) -> void:
	var rear := is_zero_approx(out.x)
	var dark := Vector3(width+.19,1.63,.125)
	_piece(visual, steel, at+out*.103, dark if rear else Vector3(dark.z,dark.y,dark.x))
	var glass := Vector3(width-.05,1.37,.026)
	_piece(visual, pane, at+out*.176, glass if rear else Vector3(glass.z,glass.y,glass.x))
	for offset in [-width*.49,0.0,width*.49]:
		var side := Vector3(.059,1.50,.051)
		_piece(visual, paint, at+out*.199+across*offset, side if rear else Vector3(side.z,side.y,side.x))
	for offset in [-.71,.26,.71]:
		var rail := Vector3(width,.054,.05)
		_piece(visual, paint, at+out*.199+Vector3.UP*offset, rail if rear else Vector3(rail.z,rail.y,rail.x))
	var ledge := Vector3(width+.17,.11,.22)
	_piece(visual, sill, at+out*.138+Vector3.DOWN*.803,ledge if rear else Vector3(ledge.z,ledge.y,ledge.x))

static func dress_dumpster(body: StaticBody3D) -> void:
	# Dimensions intentionally fit inside the two existing collision boxes.
	var visual := {}
	var enamel := Materials.surface("METAL", Color("47534b"))
	var lower := Materials.surface("METAL", Color("323d37"))
	var rim := Materials.surface("METAL", Color("4b5049"))
	var exposed := Materials.surface("METAL", Color("816248"))
	var rubber := Materials.surface("CONCRETE", Color("252827"))
	_piece(visual, lower, Vector3(0,.65,0), Vector3(2.15,.91,1.60))
	_piece(visual, enamel, Vector3(0,.88,0),Vector3(2.315,.77,1.765))
	_piece(visual, rim, Vector3(0,1.263,0),Vector3(2.34,.065,1.79))
	_piece(visual, lower, Vector3(0,1.348,0),Vector3(2.42,.092,1.85))
	for half in [-1.0,1.0]:
		_piece(visual, rubber, Vector3(half*.591,1.407,0),Vector3(1.161,.058,1.80))
		for rib in range(6):
			_piece(visual, rim, Vector3(half*(.16+rib*.175),1.432,0),Vector3(.033,.014,1.69))
		_piece(visual, exposed, Vector3(half*.68,1.377,-.917),Vector3(.24,.073,.05))
		_piece(visual, rim, Vector3(half*1.164,.76,0),Vector3(.019,.16,1.32))
		for side in [-1.0,1.0]:
			_piece(visual, rim, Vector3(half*.89,.185,side*.66),Vector3(.17,.17,.13))
			_piece(visual, rim, Vector3(half*1.090,.74,side*.84),Vector3(.10,.85,.114))
			var wheel := MeshInstance3D.new()
			var round_wheel := CylinderMesh.new()
			round_wheel.top_radius = .103
			round_wheel.bottom_radius = .103
			round_wheel.height = .078
			round_wheel.radial_segments = 16
			wheel.mesh = round_wheel
			wheel.material_override = rubber
			wheel.position = Vector3(half*.89,.103,side*.66)
			wheel.rotation.z = PI*.5
			body.add_child(wheel)
	for z in [-.886,.886]:
		_piece(visual, rim,Vector3(0,.48,z),Vector3(2.19,.074,.024))
		for i in range(4):
			var x := (i-1.5)*.414
			_piece(visual, lower,Vector3(x,.86,z),Vector3(.029,.57,.027))
			_piece(visual, exposed,Vector3(x,.60,z),Vector3(.074,.025,.025))
	_piece(visual, exposed, Vector3(-.661,.985,.891),Vector3(.68,.245,.014))
	var label := Label3D.new()
	label.text = "SOUTHWORKS\nSERVICE 07"
	label.pixel_size = .0034
	label.font_size = 22
	label.outline_size = 0
	label.modulate = Color("dbcba7")
	label.position = Vector3(-.661,.985,.904)
	body.add_child(label)
	_install_batches(body, visual, Vector3.ZERO)


static func _piece(batches: Dictionary, mat: Material, at: Vector3, size: Vector3) -> void:
	if not batches.has(mat):
		batches[mat] = []
	batches[mat].append(Transform3D(Basis.from_scale(size), at))
