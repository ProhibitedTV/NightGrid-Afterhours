extends SceneTree
const Cars = preload("res://scripts/road_car_catalog.gd")
const Finishes = preload("res://scripts/fleet_finishes.gd")
const Fleet = preload("res://scripts/imported_vehicle_visual.gd")
const Cinder = preload("res://scripts/road_car_visual.gd")
## Derive closed-door traffic from the same finished rigs as the street cars.
## Run with Godot 4.8 --audio-driver Dummy --path . --script tools/art/bake_traffic_fleet.gd
const DEST = "res://assets/models/nightgrid/motor_pool/traffic.res"
const Rider = preload("res://scripts/pedestrian_rig_visual.gd")
const Cast = preload("res://scripts/resident_cast.gd")
const Trim = preload("res://shaders/traffic_hardware.gdshader")

var hardware := ShaderMaterial.new()
var passenger := "--passenger-s6" in OS.get_cmdline_user_args()
var stock := passenger or "--street-s6" in OS.get_cmdline_user_args()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not stock and DisplayServer.get_name() == "headless":
		push_error("Resident skinning requires the native renderer")
		quit(1)
		return
	hardware.shader = Trim
	var bank := Resource.new()
	for key: String in Cars.CITY_BAYS:
		if stock and key != Cars.S6:
			continue
		var rig: Node3D
		var color := Color(Cars.POOL[key][1])
		if key == Cars.R9:
			rig = Cinder.new()
			rig.call("configure",color)
		else:
			rig = Fleet.new()
			rig.call("configure",key,color)
		root.add_child(rig)
		Finishes.mount(rig,key)
		var data := await bake(key, rig)
		if data.is_empty():
			quit(1)
			return
		bank.set_meta(key, data)
		rig.free()
	var destination := DEST.get_base_dir() + "/street_s6.res" if stock else DEST
	if passenger:
		destination=DEST.get_base_dir()+"/s6_passenger.res"
	var error := ResourceSaver.save(bank, destination, ResourceSaver.FLAG_COMPRESS)
	print("Traffic fleet ", error_string(error))
	quit(int(error != OK))

func bake(key: String, rig: Node3D) -> Dictionary:
	var door:Dictionary={}
	var hinge:Node3D
	if passenger:
		hinge=rig.get("_shell").get_node("DoorHingeR")
	var mounts := {}
	var bounds := AABB()
	var panels := {}
	var wheels := {}
	for node: Node3D in rig.get("_knuckles"):
		mounts[node] = node.global_position
	var rolling: Array = rig.get("_wheels" if key == Cars.R9 else "_wheel_spins")
	for part: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree() or not part.mesh:
			continue
		var pose := part.global_transform
		bounds = bounds.merge(pose * part.mesh.get_aabb())
		var rotating := false
		for spin: Node3D in rolling:
			if part == spin or spin.is_ancestor_of(part):
				rotating = true
				break
		if rotating:
			# Only the left-front wheel is needed. Instance it four times about
			# the source pivots, with fixed calipers retained in the body.
			var hub: Vector3 = mounts[rolling[0].get_parent()]
			if not (part == rolling[0] or rolling[0].is_ancestor_of(part)):
				continue
			assert(hub.x < 0 and hub.z < 0)
			pose.origin -= hub
		var target:=wheels if rotating else panels
		if passenger and hinge.is_ancestor_of(part):
			target=door
			pose.origin-=hinge.global_position
		for slot in part.mesh.get_surface_count():
			append(target, part, slot, pose)
	if not stock:
		await seat_driver(key, panels)
	var extent := bounds.position.abs().max(bounds.end.abs())
	# Uniform fit to the established traffic footprint, with tires at road level.
	var factor := minf(1.0, minf(1.12 / extent.x, 2.27 / extent.z))
	var shift := Vector3.UP * (.825 * factor - .992)
	if stock:
		# Legacy drive slots use the full-size S6 at the player's ground
		# datum. Leave the cabin clear for the player and taxi passenger.
		factor = 1.0
		shift = Vector3.ZERO
	var body := finish(panels, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * factor), shift))
	if passenger:
		if not door.has("paint"):
			push_error("S6 passenger door assembly is missing")
			return {}
		print("Passenger hinge ",hinge.global_position," body ",panels.keys()," door ",door.keys())
		return {"body":body,"door":finish(door,Transform3D.IDENTITY),"pivot":hinge.global_position}
	var wheel := finish(wheels, Transform3D.IDENTITY)
	var transforms: Array[Transform3D] = []
	for position: Vector3 in mounts.values():
		var axes := Basis(Vector3.UP, PI if position.x > 0 else 0.0)
		transforms.append(Transform3D(axes.scaled(Vector3.ONE * factor), position * factor + shift))
	assert(transforms.size() == 4 and panels.has("paint") and panels.has("glass") and wheels.has("tire"))
	print(key, " ", panels.keys(), " ", wheels.keys(), " ", body.get_aabb())
	return {"body":body, "wheel":wheel, "poses":transforms, "radius":Cars.DATA[key].tire * factor}

func seat_driver(key: String, panels: Dictionary) -> void:
	# Freeze a licensed street resident into the rigid batch. No per-car
	# skeleton, actor, animation tick or new material submission.
	var driver := Rider.new()
	var style := Cars.CITY_BAYS.keys().find(key) % Cast.MODELS.size()
	driver.set_pedestrian_model(Cast.MODELS[style])
	root.add_child(driver)
	var seated := driver.pose_taxi_seated()
	assert(not seated.is_empty())
	await RenderingServer.frame_post_draw
	var basis := Basis(Vector3.UP, PI).scaled(Vector3.ONE * seated.scale)
	var cushion: Vector3 = Cars.DATA[key].seat + Vector3.UP * .84
	var pose := Transform3D(basis, cushion - basis * seated.hip)
	for part: MeshInstance3D in driver.find_children("*", "MeshInstance3D", true, false):
		if not part.is_visible_in_tree() or not part.skin:
			continue
		var frozen := part.bake_mesh_from_current_skeleton_pose()
		assert(frozen != null)
		for slot in frozen.get_surface_count():
			append(panels, part, slot, pose * part.global_transform, frozen)
	driver.free()

func append(groups: Dictionary, part: MeshInstance3D, slot: int, pose: Transform3D, frozen: ArrayMesh = null) -> void:
	var material := part.get_active_material(slot)
	var original := part.mesh.surface_get_material(slot)
	var label := original.resource_name if original else ""
	var kind := "trim"
	if material is ShaderMaterial:
		match material.shader:
			Fleet.Paint: kind = "paint"
			Fleet.Glass: kind = "glass"
			Finishes.Rubber: kind = "tire"
	elif material is StandardMaterial3D and material.albedo_texture == Finishes.Plates:
		kind = "plate"
	if not groups.has(kind):
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		batch.set_material(hardware if kind == "trim" else material)
		groups[kind] = batch
	var target: SurfaceTool = groups[kind]
	var arrays := (frozen if frozen else part.mesh).surface_get_arrays(slot)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uv = arrays[Mesh.ARRAY_TEX_UV]
	var normal_basis := pose.basis.inverse().transposed()
	var color := Color("212630")
	var finish_data := Vector2(0, .52)
	if material is StandardMaterial3D:
		color = material.albedo_color
		finish_data = Vector2(material.metallic, material.roughness)
	color.a = 0
	if label in ["Headlamp","ProjectorOptic","LightWhite","RunningStrip"]:
		color = Color(.86,.93,1,.68)
	elif label in ["Taillamp","LightRed","StopRail"]:
		color = Color(.84,.07,.09,1)
	elif stock and "Reverse" in part.name and label == "ReverseLamp":
		color = Color(.78,.84,.90,.33)
	var fabric: Image
	if frozen and material is StandardMaterial3D and material.albedo_texture and uv != null:
		fabric = Image.load_from_file(ProjectSettings.globalize_path(material.albedo_texture.resource_path))
	var base: int = target.get_meta("count", 0)
	for i in vertices.size():
		target.set_normal((normal_basis * normals[i]).normalized())
		target.set_uv(uv[i] if uv != null else Vector2.ZERO)
		if kind == "trim":
			var tint := color
			if fabric:
				var coord: Vector2 = uv[i].posmod(1.0) * Vector2(fabric.get_size())
				tint *= fabric.get_pixelv(Vector2i(coord))
			target.set_color(tint)
			target.set_uv2(finish_data)
		target.add_vertex(pose * vertices[i])
	var indices = arrays[Mesh.ARRAY_INDEX]
	if indices == null:
		for i in vertices.size():
			target.add_index(base + i)
	else:
		for i in indices:
			target.add_index(base + i)
	target.set_meta("count", base + vertices.size())

func finish(groups: Dictionary, pose: Transform3D) -> ArrayMesh:
	var output := ImporterMesh.new()
	for key in groups:
		var batch: SurfaceTool = groups[key]
		if key in ["paint", "glass"]:
			batch.generate_tangents()
		var raw := batch.commit()
		var arrays := raw.surface_get_arrays(0)
		arrays[Mesh.ARRAY_VERTEX] = pose * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var mat := raw.surface_get_material(0)
		if key == "tire":
			mat = mat.duplicate()
			var dim := raw.get_aabb().size
			mat.set_shader_parameter("dimensions", Vector2(dim.y, dim.x) * .5)
		output.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat, key)
	output.generate_lods(60, 25, [])
	print("LODs: ", output.get_surface_lod_count(0))
	return output.get_mesh()
