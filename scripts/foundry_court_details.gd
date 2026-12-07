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
		_piece(visual, clay if which == 0 else smoke_brick, Vector3(x+inward*.013,2.34,z), Vector3(.036,4.36,s-n))
		_piece(visual, dark, Vector3(x+inward*.032,.36,z), Vector3(.050,.41,s-n))
		_piece(visual, sill, Vector3(x+inward*.041,.59,z), Vector3(.079,.075,s-n))
		_piece(visual, sill, Vector3(x+inward*.039,4.55,z), Vector3(.072,.13,s-n))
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
			item.origin -= court.position
			multi.set_instance_transform(i, item)
		var batch := MultiMeshInstance3D.new()
		batch.name = "FoundryDetailBatch"
		batch.multimesh = multi
		batch.material_override = mat
		court.add_child(batch, true)

static func _piece(batches: Dictionary, mat: Material, at: Vector3, size: Vector3) -> void:
	if not batches.has(mat):
		batches[mat] = []
	batches[mat].append(Transform3D(Basis.from_scale(size), at))
