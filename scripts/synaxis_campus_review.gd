extends RefCounted
## Digest-verified standalone or explicit opt-in playable preview only.
const SHELL_FILE = "ground_envelope_campus_candidate.glb"
const PLAN_FILE = "campus_layout.json"
const RECOVERED_REVISION = "467c34ace01cfac0020f968dbd3753d7c872eb87"
const Materials = preload("res://scripts/material_library.gd")
const Furnishings = preload("res://scripts/synaxis_campus_furnishings.gd")
const Lighting = preload("res://scripts/synaxis_campus_lighting.gd")
const Baked = preload("res://scripts/synaxis_baked_preview.gd")
const WALKS = [Rect2(8.5,-11.0,22.45,2.5), Rect2(28.5,-8.5,2.45,31.5), Rect2(8.5,23.0,22.45,2.44)]
# Rigid half-turn from the existing authored room, not resized furniture.
# Old rear finish backs onto the new north partition; old west casework
# backs onto the east facade. Leave the west doorway and approach open.
const BREAKROOM_ART_ORIGIN = Vector3(20.015,0,27.45)
const BREAKROOM_BOUNDS = Rect2(17.08,17.58,11.34,5.34)
static func breakroom_point(old: Vector3) -> Vector3:
	return BREAKROOM_ART_ORIGIN+Vector3(-old.x,old.y,-old.z)

const PARTS = ["Walls","CampusFloor","CampusCeiling","CampusWalls"]

static func prepare(directory: String, baked_path: String = "", baked_sha: String = "") -> PackedScene:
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
	var edges: Array = []
	for box in east:
		_append_wall_edge(edges,box[0],box[1])
	for box in annex:
		if box[0]=="CampusWalls":
			_append_wall_edge(edges,box[1],box[2])
	candidate.set_meta("radar_wall_edges",edges)
	candidate.set_meta("shell_sha256",plan["shell_sha256"])
	if not baked_path.is_empty():
		var baked := Baked.load_review(baked_path,baked_sha)
		if baked == null or plan["shell_sha256"] != Baked.SHELL_SHA:
			candidate.free()
			return null
		candidate.set_meta("baked_review_scene",baked)
		candidate.set_meta("baked_review_sha256",baked_sha)
	var packed := PackedScene.new()
	var error := packed.pack(candidate)
	candidate.free()
	return packed if error==OK else null

static func _append_wall_edge(edges: Array,center: Array,dimensions: Array) -> void:
	# Exclude lintels: their clearance is walkable at player height.
	if float(center[1])-float(dimensions[1])*.5>.4:
		return
	var at := Vector2(float(center[0]),float(center[2]))
	var half := Vector2(float(dimensions[0]),0)*.5 if float(dimensions[0])>float(dimensions[2]) else Vector2(0,float(dimensions[2]))*.5
	edges.append([at-half,at+half])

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
	if candidate.has_meta("baked_review_scene"):
		var baked := candidate.get_meta("baked_review_scene") as PackedScene
		# Replace the entire bound receiver hierarchy, not only the GI node.
		# Preserve gameplay collisions, signage, encounter and lights.
		envelope.free()
		for id in PARTS:
			candidate.get_node(id).free()
		var baked_envelope := baked.instantiate() as Node3D
		baked_envelope.name="GroundEnvelope"
		office.add_child(baked_envelope)
		# Match existing runtime visible lamp intensity without rebaking.
		var practical := baked_envelope.get_node("Shell/Practicals") as MeshInstance3D
		var lens := practical.material_override.duplicate() as StandardMaterial3D
		lens.emission_energy_multiplier=.85
		practical.material_override=lens
		for i in range(20):
			var fixture_name := "ReceptionLuminaire" if i==0 else "CampusLuminaire%02d"%(i-1)
			var diffuser := baked_envelope.get_node(fixture_name+"/Diffuser") as MeshInstance3D
			diffuser.material_override=lens
		office.get_node("BreakroomArt/AuthoredRoom").free()
		candidate.remove_meta("baked_review_scene")
		office.set_meta("baked_campus_review_sha256",candidate.get_meta("baked_review_sha256"))
	var furnishings := Furnishings.new()
	furnishings.name="CampusFurnishings"
	candidate.add_child(furnishings)
	var lights := Lighting.new()
	lights.name="CampusLighting"
	lights.baked_visuals=office.has_meta("baked_campus_review_sha256")
	candidate.add_child(lights)
	var table := breakroom_point(Vector3(-4.2,0,8.12))
	office.get("_radar").call("configure_campus",candidate.get_meta("radar_wall_edges"),Vector2(table.x,table.z))
	# The old east-side notices were authored against a continuous wall.
	# Keep their printed artwork, relocate/resize it to intact substrates.
	var propaganda := office.get_node("CorporatePropaganda")
	for id in ["QuarterlyRecord","AIPledge"]:
		var board := propaganda.get_node(id) as Node3D
		board.position.z=1.4 if id=="QuarterlyRecord" else 7.9
		board.scale.x=minf(board.scale.x,.50)
		board.scale.y=minf(board.scale.y,.50)
	# Keep the route physically supported beyond the rear aperture.
	# Paved review surface uses the existing photographic sidewalk material.
	var walk := Node3D.new()
	walk.name="CampusPedestrianWalks"
	candidate.add_child(walk)
	var material := Materials.surface("PHOTO_SIDEWALK",Color("a4a6a4"))
	for i in WALKS.size():
		var rect: Rect2 = WALKS[i]
		var at := Vector3(rect.get_center().x,0,rect.get_center().y)
		var view := MeshInstance3D.new()
		view.name="Walk%d"%i
		var plane := PlaneMesh.new()
		plane.size=rect.size
		view.mesh=plane
		view.material_override=material
		view.position=at
		view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		walk.add_child(view)
		_add_box(walk,[at.x,-.08,at.z],[rect.size.x,.16,rect.size.y])
