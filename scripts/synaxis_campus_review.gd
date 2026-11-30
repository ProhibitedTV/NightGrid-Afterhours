extends RefCounted
## Explicit standalone city review only. Never load this candidate in gameplay.
const SHELL_FILE = "ground_envelope_campus_candidate.glb"
const PLAN_FILE = "campus_layout.json"
const RECOVERED_REVISION = "467c34ace01cfac0020f968dbd3753d7c872eb87"
const PARTS = ["Walls","CampusFloor","CampusCeiling","CampusWalls"]

static func prepare(directory: String) -> PackedScene:
	if directory.is_empty() or not directory.is_absolute_path():
		return null
	var source := directory.path_join(SHELL_FILE)
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(directory.path_join(PLAN_FILE)))
	if not raw is Dictionary:
		return null
	var plan: Dictionary = raw
	if plan.get("mode")!="candidate-not-production" or plan.get("recovered_from")!=RECOVERED_REVISION or plan.get("requires_rebake")!=true or not FileAccess.file_exists(source):
		return null
	if FileAccess.get_sha256(source)!=plan.get("shell_sha256",""):
		return null
	var podium: Array = plan.get("podium",[])
	if podium.size()!=4 or not is_equal_approx(float(podium[0]),8.5) or not is_equal_approx(float(podium[1]),-8.5) or not is_equal_approx(float(podium[2]),28.5) or not is_equal_approx(float(podium[3]),23.0):
		return null
	var state := GLTFState.new()
	var document := GLTFDocument.new()
	if document.append_from_file(source,state)!=OK:
		return null
	var imported := document.generate_scene(state) as Node3D
	if imported==null:
		return null
	var candidate := Node3D.new()
	candidate.name="RetainedCampusReview"
	for id in PARTS:
		var mesh := imported.find_child(id,true,false) as MeshInstance3D
		if mesh==null or mesh.mesh==null:
			imported.free()
			candidate.free()
			return null
		var relative := mesh.transform
		var parent := mesh.get_parent() as Node3D
		while parent!=null:
			relative=parent.transform*relative
			if parent==imported:
				break
			parent=parent.get_parent() as Node3D
		var view := MeshInstance3D.new()
		view.name=id
		view.mesh=mesh.mesh
		view.transform=relative
		candidate.add_child(view)
		view.owner=candidate
	imported.free()
	var annex: Array = plan.get("annex_boxes",[])
	var east: Array = plan.get("east_wall_boxes",[])
	if annex.size()!=25 or east.size()!=3:
		candidate.free()
		return null
	# The manifest is paired with the exact GLB digest. Only the changed
	# east-wall and annex boxes own new physics; retain all old core colliders.
	for box in east:
		_add_box(candidate,box[0],box[1])
	for box in annex:
		_add_box(candidate,box[1],box[2])
	candidate.set_meta("shell_sha256",plan["shell_sha256"])
	var packed := PackedScene.new()
	var error := packed.pack(candidate)
	candidate.free()
	return packed if error==OK else null

static func _add_box(root: Node3D,center: Array,dimensions: Array) -> void:
	var body := StaticBody3D.new()
	body.position=Vector3(float(center[0]),float(center[1]),float(center[2]))
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size=Vector3(float(dimensions[0]),float(dimensions[1]),float(dimensions[2]))
	hit.shape=shape
	root.add_child(body)
	body.owner=root
	body.add_child(hit)
	hit.owner=root

static func install(office: Node3D,packed: PackedScene) -> void:
	var candidate := packed.instantiate() as Node3D
	var envelope := office.get_node("GroundEnvelope")
	var old_walls := envelope.get_node("Shell/Walls") as MeshInstance3D
	var floor := envelope.get_node("Shell/Floor") as MeshInstance3D
	var ceiling := envelope.get_node("Shell/Ceiling") as MeshInstance3D
	for id in PARTS:
		var view := candidate.get_node(id) as MeshInstance3D
		view.material_override=floor.material_override if id=="CampusFloor" else (ceiling.material_override if id=="CampusCeiling" else old_walls.material_override)
	old_walls.hide()
	# The old atlas belongs to the old receiver mesh. No mismatched bake.
	envelope.get_node("Indirect").free()
	office.get_node("EastWallCollision").free()
	office.add_child(candidate)
