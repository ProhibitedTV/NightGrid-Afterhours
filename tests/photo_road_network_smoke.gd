extends SceneTree
const Road = preload("res://scripts/photo_road_network.gd")
const Maps = preload("res://scripts/material_library.gd")
const Regional = preload("res://scripts/cascadia_roads.gd")
func _initialize() -> void:
	call_deferred("_verify")
func _check(ok:bool,message:String)->bool:
	if not ok:
		push_error("PHOTO_ROAD_NETWORK: "+message)
		quit(1)
	return ok

func _check_assembly(world: Node3D, finish: ShaderMaterial) -> bool:
	var network := world.get_node_or_null("MorrowBayPerimeter/Cascadia") as Regional
	if not _check(network != null, "missing Assembly roads"):
		return false
	var links := {}
	var aprons := 0
	for piece in network.get_children():
		var deck := piece.get_node_or_null("WearingCourse") as MeshInstance3D
		if deck == null:
			continue
		var label := str(piece.name)
		var apron := network.graph.sites.has(label)
		if not _check(deck.material_override == finish,"regional asphalt sharing at "+label):
			return false
		var data := deck.mesh.surface_get_arrays(0)
		var section: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
		if not _check(section.size() == (data[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(),"regional drainage channel at "+label):
			return false
		if apron:
			aprons += 1
			for value in section:
				if not _check(value == Vector2.ZERO,"unstriped turning apron at "+label):
					return false
		else:
			links[label.get_slice("_",0)+"_"+label.get_slice("_",1)] = true
			if not _check(section.has(Vector2(-1,1)) and section.has(Vector2(1,1)),"both signed shoulders at "+label):
				return false
	return _check(links.size() == network.graph.roads.size() and aprons == 6,"all links and turning aprons")

func _verify()->void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var world:Node3D = packed.instantiate()
	root.add_child(world)
	await process_frame
	var road := world.get_node_or_null("PhotoRoadNetwork")
	if not _check(road!=null and road.get_child_count()==2,"real scene has two photographic road drawables"):
		return
	var rects: Array[Rect2] = road.call("rectangles")
	var area := 0.0
	for i in range(rects.size()):
		var rect := rects[i]
		area += rect.get_area()
		for j in range(i):
			if rect.intersection(rects[j]).get_area()>0.01:
				_check(false,"overlapping road rectangles")
				return
	if not _check(rects.size()==837 and is_equal_approx(area,18.0*490.0*14.0-81.0*196.0),"exact original road union coverage"):
		return
	var dry := road.get_child(0) as MeshInstance3D
	var damp := road.get_child(1) as MeshInstance3D
	var a := dry.material_override as ShaderMaterial
	if not _check(a != null and a == damp.material_override and a.shader == Road.FINISH,"one finish across the crown and shoulders"):
		return
	if world.get("assembly") and not _check_assembly(world,a):
		return
	var albedo := a.get_shader_parameter(&"bitumen_color") as Texture2D
	var normal := a.get_shader_parameter(&"bitumen_normal") as Texture2D
	var rough := a.get_shader_parameter(&"bitumen_roughness") as Texture2D
	if not _check(albedo != null and normal != null and rough != null and albedo == load(Road.ROOT+"diff_2k.jpg") and normal == load(Road.ROOT+"nor_gl_2k.png") and rough == load(Road.ROOT+"rough_2k.png") and Road.TILE_METRES==3.0,"actual source textures and scale"):
		return
	var sections := {}
	for node in [dry,damp]:
		var arrays: Array = node.mesh.surface_get_arrays(0)
		var vertices:PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var uv:PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		if not _check(vertices.size()==uv.size() and vertices.size()*4==(arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).size(),"UVs and tangents"):
			return
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
		var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
		var section: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		if not _check(section.size()==vertices.size() and a.shader.code.contains("cull_back"),"drainage channel and front-face culling"):
			return
		for i in range(0,vertices.size(),3):
			var cross:Vector3=(vertices[i+1]-vertices[i]).cross(vertices[i+2]-vertices[i])
			if not _check(cross.dot(Vector3.UP)<-0.00001,"clockwise upward-facing nondegenerate asphalt triangle"):
				return
		for i in range(vertices.size()):
			# ArrayMesh stores packed normals/tangents; compare directional
			# alignment rather than exact reconstructed vector components.
			var tangent := Vector3(tangents[i*4],tangents[i*4+1],tangents[i*4+2])
			var handedness:float = tangents[i*4+3]
			if not _check(normals[i].dot(Vector3.UP)>0.999 and tangent.dot(Vector3.RIGHT)>0.999 and handedness < -0.99,"correct photo normal and tangent basis: %s / %s / %f" % [normals[i],tangent,handedness]):
				return
			if not _check(is_equal_approx(vertices[i].y,Road.Y) and uv[i].is_equal_approx(Vector2(vertices[i].x,vertices[i].z)/Road.TILE_METRES),"world-aligned scale and road height"):
				return
			var key := Vector2i((Vector2(vertices[i].x,vertices[i].z)*1000.).round())
			if sections.has(key) and section[i].y > 0.:
				if not _check(section[i].is_equal_approx(sections[key]),"continuous crossfall at shared edge "+str(key)):
					return
			sections[key] = section[i]
			if node == damp and not _check(absf(section[i].x) >= .81 and section[i].y == 1.0,"gutter coverage outside the crossing"):
				return
	if not _check(sections[Vector2i(-7000,7000)].y == 0. and sections[Vector2i(-7000,14150)].is_equal_approx(Vector2(-1,1)) and sections[Vector2i(-14150,7000)].is_equal_approx(Vector2(1,1)),"both axes drain toward the shoulder and fade at intersections"):
		return
	var clock: Node = world.get("day_night")
	clock.set_process(false)
	clock.set("paused", true)
	var sidewalk := Maps.surface("PHOTO_SIDEWALK", Color("b2b0ac"))
	var curb := Maps.surface("PHOTO_CURB", Color("bfc0bd"))
	var puddles := world.get_node_or_null("WetStreets")
	if not _check(puddles != null and puddles.get_child_count() == 1 and puddles.call("patch_count") == 16, "sixteen authored puddles use one visual batch"):
		return
	var puddle_batch := puddles.get_node("WeatherPuddleBatch") as MeshInstance3D
	var hero_batch := world.get_node("CentralExchangeHero/WeatherPuddleBatch") as MeshInstance3D
	if not _check(hero_batch != null and not hero_batch.visible and hero_batch.material_override == a and puddle_batch.material_override == a,"both pool batches share the road finish and dry start"):
		return
	if not _check(puddle_batch != null and not puddle_batch.visible and puddle_batch.mesh is ArrayMesh, "clear weather hides puddle batch"):
		return
	var puddle_arrays: Array = puddle_batch.mesh.surface_get_arrays(0)
	var puddle_verts: PackedVector3Array = puddle_arrays[Mesh.ARRAY_VERTEX]
	var puddle_uv: PackedVector2Array = puddle_arrays[Mesh.ARRAY_TEX_UV]
	var radial: PackedVector2Array = puddle_arrays[Mesh.ARRAY_TEX_UV2]
	if not _check(puddle_verts.size() == 16 * 20 * 3 and puddle_uv.size() == puddle_verts.size(), "bounded original shoreline geometry"):
		return
	for k in range(0, puddle_verts.size(), 3):
		if not _check((puddle_verts[k+1]-puddle_verts[k]).cross(puddle_verts[k+2]-puddle_verts[k]).dot(Vector3.UP) < 0.0, "correct puddle winding"):
			return
	for k in puddle_verts.size():
		if not _check(is_equal_approx(puddle_verts[k].y, Road.Y + .006) and puddle_uv[k].is_equal_approx(Vector2(puddle_verts[k].x,puddle_verts[k].z)/Road.TILE_METRES), "puddles align to asphalt photo"):
			return
		var xz := Vector2(puddle_verts[k].x,puddle_verts[k].z)
		var distance := (xz-xz.snapped(Vector2.ONE*Road.Plan.BLOCK_SIZE)).abs()
		var across := minf(distance.x,distance.y)
		if not _check(across > .08 and across < 6.60 and maxf(distance.x,distance.y) > Road.CROSSING_CLEARANCE, "pools clear paint and intersections"):
			return
		if not _check(is_equal_approx(absf(radial[k].x),across/Road.HALF) and radial[k].y == (-1. if k%3 == 0 else -2.),"pool matches road section and radial bounds"):
			return
	var old_tint := sidewalk.albedo_color
	var old_sidewalk := sidewalk.roughness
	var old_curb := curb.roughness
	var old_mesh := dry.mesh
	clock.call("set_weather", "storm")
	clock.call("_process", 3.0)
	if not _check(puddle_batch.visible and hero_batch.visible, "storm activates both pooled water batches"):
		return
	if not _check(a.get_shader_parameter(&"surface_film") == 1.0 and sidewalk.albedo_color.r < old_tint.r and sidewalk.roughness < curb.roughness and curb.roughness < old_curb and sidewalk.clearcoat > 0., "shared city weather reaches all ground families"):
		return
	var new_sidewalk := Maps.surface("PHOTO_SIDEWALK", Color("b1b2b3"))
	if not _check(new_sidewalk.roughness < 1.0 and dry.mesh == old_mesh and dry.material_override == a, "newly cached ground inherits film without rebuilding meshes"):
		return
	clock.call("set_weather", "clear")
	clock.call("_process", 13.0)
	if not _check(a.get_shader_parameter(&"surface_film") == 14./64. and puddle_batch.visible and sidewalk.albedo_color.r < old_tint.r and sidewalk.clearcoat == 0., "retained water and damp concrete after open paving loses sheen"):
		return
	clock.call("_process", 20.0)
	if not _check(not puddle_batch.visible and not hero_batch.visible, "drying hides puddles"):
		return
	if not _check(a.get_shader_parameter(&"surface_film") == 0.0 and sidewalk.albedo_color.is_equal_approx(old_tint) and is_equal_approx(sidewalk.roughness, old_sidewalk) and is_equal_approx(curb.roughness, old_curb) and is_equal_approx(new_sidewalk.roughness,1.0), "drying restores baseline across city"):
		return
	# Assembly arrives in a vehicle. Allow the scene to consume its threaded
	# startup request before tearing down this otherwise single-frame check.
	if world.get("assembly"):
		var radio := world.get_node("NightGridFM")
		for _step in 120:
			await process_frame
			if radio.call("playback_stats").pending_loads == 0:
				break
	print("PHOTO_ROAD_NETWORK_SMOKE PASS: exact nonoverlapping street union, two drawables, photo PBR, UV scale, clockwise front faces and tangent basis")
	await preload("res://tests/retire_fixture.gd").finish(self, world)
