extends Node3D
## Bounded static shop props, original print assets and four animated regulars.
const Baked = preload("res://scripts/anubis_fitted_dressing.gd")
const SPARE_CRT = preload("res://assets/art/anubis/arcade/spare-crt.glb")
const STOOL = preload("res://assets/art/anubis/arcade/stool-v1.glb")
# Four corresponding foot centers in signed +Y and +X views give this
# upward-facing support-plane normal; seat confirms the sign. See QA note.
const STOOL_SOURCE_UP = Vector3(.36064048,.00584802,.93268657)
static var _stool_mesh: ArrayMesh
const Human = preload("res://scripts/humanoid_visual.gd")
const REPAIR = preload("res://assets/arcade/repair_poster.svg")
const TOURNAMENT = preload("res://assets/arcade/tournament_poster.svg")
const REGULARS = [
	{"id":"ev","name":"Ev","role":"Modder","position":Vector3(-2.8,0.0,-.6),"palette":2,"lines":["I fixed a shader bug in a game once. The dev sent me a thank-you email.","The best patch notes are the ones that say what actually changed.","Back up your saves. Trust me.","There is a difference between a patch and a permission slip.","The engine-room tribute is my favorite. Modders kept a whole generation of games alive."]},
	{"id":"nyx","name":"Nyx","role":"Speedrunner","position":Vector3(2.8,0.0,-.6),"palette":3,"lines":["I lost a world record by one frame. The person who beat me gave me their route.","A good game makes you want another run, not another purchase.","Nobody gets fast without looking silly first.","We race old games because their rules don't change every Tuesday.","A leaderboard should be a challenge, not an advertisement."]},
	{"id":"ash","name":"Ash","role":"Squad regular","position":Vector3(-2.8,0.0,3.2),"palette":4,"lines":["Same friends, different sequel. I come for the friends.","We used to pass the controller around. This place gets it.","I let my kid beat my score. Don't tell Rook.","The new edition is mostly the same game. The laughter on voice chat is always new.","We still call it the Friday tournament even when we show up on Saturday."]},
	{"id":"hal","name":"Hal","role":"Former studio QA","position":Vector3(2.8,0.0,3.2),"palette":1,"lines":["A team of fifty people cared about that game. One executive cared about the date.","Report the bug, don't yell at the tester.","I still play games every weekend. Can't help it.","The Golden Apology is a joke, but please thank your testers.","Some of the best design decisions are the features the team decided not to add."]}
]
var _dialogue: Dictionary = {}
var _mats: Dictionary = {}

func _ready() -> void:
	_poster("RepairPoster",REPAIR,Vector3(-4.3,3.45,-8.64))
	_poster("TournamentPoster",TOURNAMENT,Vector3(4.3,3.45,-8.64))
	# Side bench behind the counter, outside the cabinet approach rectangles.
	_prop("RepairBench",Vector3(-3.4,.88,-7.2),Vector3(1.45,.16,.68),Color("756352"),true)
	for x in [-3.96,-2.84]:
		_prop("BenchLeg",Vector3(x,.41,-7.2),Vector3(.10,.82,.54),Color("3d454a"),true)
	if Baked.place(self,"BakedSpareCRT",SPARE_CRT,"spare-crt",Vector3(.49,.50,.44),Vector3(-3.68,.96,-7.2)) == null:
		_prop("SpareCRT",Vector3(-3.68,1.25,-7.2),Vector3(.49,.50,.44),Color("41474d"))
		_prop("SpareCRTGlass",Vector3(-3.68,1.25,-6.965),Vector3(.39,.38,.025),Color("212a2e"))
	# Keep a closed, correctly seated repair toolbox while source orientation is unresolved.
	_prop("Toolbox",Vector3(-3.0,1.05,-7.2),Vector3(.42,.18,.34),Color("8d494a"))
	_prop("ToolboxLid",Vector3(-3.0,1.155,-7.2),Vector3(.44,.03,.36),Color("8d494a"))
	_prop("ToolboxHandle",Vector3(-3.0,1.195,-7.2),Vector3(.17,.03,.08),Color("a1a6a3"))
	_mount_repair_stool()
	# Bench inventory is static, kept behind the staffed counter.
	_prop("CircuitBoard",Vector3(-3.38,.985,-7.0),Vector3(.34,.04,.22),Color("3d7768"))
	for n in range(4):
		_prop("Chip",Vector3(-3.49+n*.07,1.013,-7.0),Vector3(.045,.018,.10),Color("252b2e"))
	_prop("ServiceManual",Vector3(-3.12,.985,-7.0),Vector3(.19,.04,.24),Color("c3af8b"))
	for n in range(3):
		_parts_bin(n,Vector3(3.2+n*.43,.25,-7.3))
	for data in REGULARS:
		var human := Human.new()
		human.name = str(data["id"])
		human.configure(int(data["palette"]),"ARCADE")
		human.position = data["position"] + Vector3(0,1.02,0)
		human.rotation.y = PI if human.position.x < 0.0 else 0.0
		add_child(human)
		var body := StaticBody3D.new()
		body.position = data["position"] + Vector3(0,.9,0)
		var shape := CylinderShape3D.new()
		shape.radius = .35
		shape.height = 1.7
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		add_child(body)

func regular_near(at: Vector3) -> Dictionary:
	var local := to_local(at)
	var closest := 1.55
	var found := {}
	for data in REGULARS:
		var distance := local.distance_to(data["position"] + Vector3(0,1.05,0))
		if distance < closest:
			closest = distance
			found = data
	return found.duplicate(true)

func talk(at: Vector3) -> Dictionary:
	var data := regular_near(at)
	if data.is_empty():
		return {}
	var id := str(data["id"])
	var lines: Array = data["lines"]
	var index := int(_dialogue.get(id,0))
	_dialogue[id] = (index+1) % lines.size()
	return {"name":data["name"],"role":data["role"],"line":lines[index]}

func _poster(label: String, art: Texture2D, at: Vector3) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.45,1.53)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = art
	mat.roughness = .95
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = quad
	node.material_override = mat
	node.position = at
	add_child(node)

func _prop(label: String, at: Vector3, dimensions: Vector3, tint: Color, collidable: bool = false) -> void:
	var key := tint.to_html()
	if not _mats.has(key):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		mat.roughness = .78
		_mats[key] = mat
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.material_override = _mats[key]
	node.position = at
	add_child(node,true)
	if collidable:
		var body := StaticBody3D.new()
		body.position = at
		var shape := BoxShape3D.new()
		shape.size = dimensions
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)
		add_child(body)

## Exact original physical envelope, not the tilted candidate AABB.
func _parts_bin(index: int, at: Vector3) -> void:
	var label := "AuthoredPartsBin%d"%index
	_prop(label,at,Vector3(.38,.42,.54),Color("4c5759"))
	_prop("BinLabel%d"%index,at+Vector3(0,.10,.271),Vector3(.23,.08,.002),Color("c7b89a"))
	var body := StaticBody3D.new()
	body.name = label+"Collision"
	body.position = at
	var shape := BoxShape3D.new()
	shape.size = Vector3(.38,.42,.54)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)

## Rotate actual vertex geometry once, not its original AABB corners. An
## oblique source box otherwise overestimates the height and can float feet.
func _mount_repair_stool() -> void:
	if _stool_mesh == null:
		var model := STOOL.instantiate() as Node3D
		if model == null:
			return
		var views := model.find_children("*","MeshInstance3D",true,false)
		if model is MeshInstance3D:
			views.push_front(model)
		if views.size() != 1:
			model.free()
			return
		var view := views[0] as MeshInstance3D
		var pose := view.transform
		var ancestor := view.get_parent() as Node3D
		while ancestor != null:
			pose = ancestor.transform * pose
			ancestor = ancestor.get_parent() as Node3D
		var correction := Basis(Quaternion(STOOL_SOURCE_UP.normalized(),Vector3.UP))
		var corrected := Transform3D(correction,Vector3.ZERO) * pose
		if view.mesh == null:
			model.free()
			return
		var result := ArrayMesh.new()
		for surface in range(view.mesh.get_surface_count()):
			var tool := SurfaceTool.new()
			tool.begin(Mesh.PRIMITIVE_TRIANGLES)
			tool.append_from(view.mesh,surface,corrected)
			tool.set_material(view.get_active_material(surface))
			tool.commit(result)
		model.free()
		if result.get_surface_count() == 0:
			return
		_stool_mesh = result
	var box := _stool_mesh.get_aabb()
	if not box.size.is_finite() or box.size[box.size.min_axis_index()] <= .00001:
		return
	var ratios := Vector3(.55,.78,.55)/box.size
	var factor := minf(ratios.x,minf(ratios.y,ratios.z))
	var fitted_size := box.size*factor
	if fitted_size.y < .57 or minf(fitted_size.x,fitted_size.z) < .28:
		return
	var at := Vector3(-3.4,0,-6.42)
	var anchor := box.get_center()
	anchor.y = box.position.y
	var stool := MeshInstance3D.new()
	stool.name = "BakedRepairStool"
	stool.mesh = _stool_mesh
	stool.transform = Transform3D(Basis.from_scale(Vector3.ONE*factor),at-anchor*factor)
	stool.set_meta("anubis_dressing_asset","stool-v1")
	add_child(stool)
	var bounds: AABB = stool.transform * stool.mesh.get_aabb()
	var body := StaticBody3D.new()
	body.name = "BakedRepairStoolCollision"
	body.position = bounds.get_center()
	var shape := BoxShape3D.new()
	shape.size = bounds.size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)
