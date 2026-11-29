extends SceneTree
## Diagnostic model views, not gameplay screenshots. Real Godot imported resources.
const CONTRACT = "res://docs/qa/anubis_orientation_contract.json"
const OUT = "res://qa-output/anubis-orientation"
const VIEWS = [
	["plus-x",Vector3.RIGHT,Vector3.UP],
	["minus-x",Vector3.LEFT,Vector3.UP],
	["plus-y",Vector3.UP,Vector3.BACK],
	["minus-y",Vector3.DOWN,Vector3.FORWARD],
	["plus-z",Vector3.BACK,Vector3.UP],
	["minus-z",Vector3.FORWARD,Vector3.UP],
	["iso",Vector3(.615457,.492366,.615457),Vector3.UP]
]
var stage: Node3D
var camera: Camera3D
var rows: Array = []

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("ANUBIS_ORIENTATION: "+message)
	quit(1)

func _vector(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var contract: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONTRACT))
	if not contract is Dictionary:
		_fail("Invalid review contract")
		return
	stage = Node3D.new()
	root.add_child(stage)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color("343b44")
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("dbe5f4")
	environment.environment.ambient_light_energy = .8
	stage.add_child(environment)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = .01
	camera.far = 100.0
	stage.add_child(camera)
	camera.make_current()
	for item in [Vector3(-4,5,5),Vector3(4,3,-4),Vector3(0,-4,1)]:
		var light := DirectionalLight3D.new()
		stage.add_child(light)
		light.position = item
		light.look_at(Vector3.ZERO,Vector3.UP)
		light.light_energy = .65
		light.shadow_enabled = false
	for entry in contract["assets"]:
		if not await _review(entry):
			return
	var output := FileAccess.open(OUT+"/geometry.json",FileAccess.WRITE)
	if output == null:
		_fail("Cannot write geometry report")
		return
	output.store_string(JSON.stringify(rows,"  ")+"\n")
	output.close()
	print("ANUBIS_ORIENTATION PASS: ",rows.size()," models, seven views each")
	quit(0)

func _review(entry: Dictionary) -> bool:
	var path: String = entry["path"]
	if entry.has("expected_sha256") and FileAccess.get_sha256("res://"+path) != entry["expected_sha256"]:
		_fail("Source hash mismatch "+path)
		return false
	var scene := load("res://"+path) as PackedScene
	if scene == null:
		_fail("Cannot load "+path)
		return false
	var model := scene.instantiate() as Node3D
	if model == null:
		_fail("Not a 3D scene "+path)
		return false
	stage.add_child(model)
	var meshes := model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D:
		meshes.push_front(model)
	if meshes.is_empty():
		_fail("No mesh "+path)
		return false
	var box: AABB
	var first := true
	var surface_area := Vector3.ZERO
	var triangle_count := 0
	for node in meshes:
		var view := node as MeshInstance3D
		var bounds: AABB = view.global_transform * view.mesh.get_aabb()
		box = bounds if first else box.merge(bounds)
		first = false
		for surface in view.mesh.get_surface_count():
			var arrays: Array = view.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var count: int = indices.size() if not indices.is_empty() else vertices.size()
			for i in range(0,count-2,3):
				var a: Vector3 = view.global_transform * vertices[indices[i] if not indices.is_empty() else i]
				var b: Vector3 = view.global_transform * vertices[indices[i+1] if not indices.is_empty() else i+1]
				var c: Vector3 = view.global_transform * vertices[indices[i+2] if not indices.is_empty() else i+2]
				var normal := (b-a).cross(c-a)*.5
				surface_area += normal.abs()
				triangle_count += 1
	if not box.position.is_finite() or not box.size.is_finite() or box.size[box.size.min_axis_index()] <= .00001:
		_fail("Degenerate bounds "+path)
		return false
	var row: Dictionary = entry.duplicate(true)
	row["source_sha256"] = FileAccess.get_sha256("res://"+path)
	row["imported_aabb_min"] = _vector(box.position)
	row["imported_aabb_size"] = _vector(box.size)
	row["absolute_projected_surface_area_xyz"] = _vector(surface_area)
	row["triangles"] = triangle_count
	if entry["envelope_m"] != null:
		var e: Array = entry["envelope_m"]
		var envelope := Vector3(float(e[0]),float(e[1]),float(e[2]))
		var ratio := envelope / box.size
		var factor: float = minf(ratio.x,minf(ratio.y,ratio.z))
		row["identity_fit_scale"] = factor
		row["identity_envelope_utilization_xyz"] = _vector(box.size*factor/envelope)
	# Center the model without changing its imported orientation. Camera
	# directions describe the source axes; no view is inferred as "front".
	model.global_position -= box.get_center()
	camera.size = box.size.length()*1.12
	var dist := maxf(3.0,box.size.length()*3.0)
	var stem: String = str(entry["id"]).replace("/","__")
	for v in VIEWS:
		camera.global_position = (v[1] as Vector3)*dist
		camera.look_at(Vector3.ZERO,v[2])
		await process_frame
		await RenderingServer.frame_post_draw
		await process_frame
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if frame == null or frame.is_empty() or frame.save_png(OUT+"/"+stem+"__"+str(v[0])+".png") != OK:
			_fail("Framebuffer failure "+stem)
			return false
	rows.append(row)
	model.queue_free()
	await process_frame
	return true
