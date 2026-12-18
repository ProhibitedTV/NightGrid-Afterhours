extends SceneTree
## Offline review. Save selected as-built mesh buffers and transforms in
## a private directory for Blender without attempting renderer readback.
const Street = preload("res://scripts/high_street.gd")
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/") or not "--cascadia-assembly" in OS.get_cmdline_user_args():
		push_error("Set an isolated QA APPDATA and select the Assembly.")
		quit(1)
		return
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await physics_frame
	await physics_frame
	var network = game.get_node("MorrowBayPerimeter/Cascadia")
	var output_directory := ProjectSettings.globalize_path("res://").path_join("qa-output/city/review")
	DirAccess.make_dir_recursive_absolute(output_directory)
	var sources := {}
	for label in ["Arcade","Lodge","Foundry","Stall","TreePit","Table","Seat","BenchSeat"]:
		for variant in 3:
			sources[Street.mesh_for(label,variant)]=label
	sources[network.habitat.street_canopy()]="Canopy"
	var info: Array = []
	var bays: PackedVector3Array=network.graph.roads[0].line
	var pier: Vector3=bays[257]
	var town: Vector3=network.graph.sites["saltmere"]
	var file:=FileAccess.open(output_directory.path_join("civil.bin"),FileAccess.WRITE)
	for node in network.find_children("*","MeshInstance3D",true,false):
		var mesh: Mesh = node.mesh
		var loc: Vector3 = node.global_position
		var center: Vector3 = node.global_transform * mesh.get_aabb().get_center()
		if center.distance_to(town)>240 and center.distance_to(pier)>1540:
			continue
		if mesh in sources:
			info.append([sources[mesh],loc.x,loc.y,loc.z,node.global_rotation.y,node.global_basis.get_scale().x])
			continue
		if node.get_parent()==network.habitat or not node.get_parent().get_parent()==network:
			continue
		for i in mesh.get_surface_count():
			var arrays:=mesh.surface_get_arrays(i)
			var vertices: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			if indices.is_empty():
				continue
			file.store_pascal_string(str(node.name))
			file.store_32(vertices.size())
			file.store_32(indices.size())
			file.store_buffer((node.global_transform * vertices).to_byte_array())
			file.store_buffer(indices.to_byte_array())
	file.close()
	for sign_node: Label3D in network.find_children("*","Label3D",true,false):
		var loc:=sign_node.global_position
		if loc.distance_to(town)<70:
			info.append(["Lettering",loc.x,loc.y,loc.z,sign_node.global_rotation.y,sign_node.font_size*sign_node.pixel_size,sign_node.text])
	var doc:=FileAccess.open(output_directory.path_join("civil.json"),FileAccess.WRITE)
	doc.store_string(JSON.stringify({"objects":info,"pier":[pier.x,pier.y,pier.z],"town":[town.x,town.y,town.z]}))
	doc.close()
	print("CIVIL DATA PASS ",info.size()," instances")
	game.queue_free()
	await process_frame
	quit()
