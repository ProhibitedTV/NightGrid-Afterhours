extends SceneTree
## Exercise the same stage and retirement owners as the connected campaign.
const Sites = preload("res://scripts/motion_sites.gd")
const PrintArt = preload("res://scripts/motion_print.gd")
const Plan = preload("res://scripts/world_plan.gd")
var failures := 0
var materials := {}

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error("MOTION PRINT " + what)

func _inspect(board: Node3D, id: int, wide: bool) -> void:
	_check(board.find_children("*", "CollisionObject3D", true, false).is_empty(), "collision")
	_check(board.find_children("*", "Light3D", true, false).is_empty(), "light budget")
	_check(board.find_children("*", "MeshInstance3D", true, false).size() == 2, "two parts")
	var steel := board.get_node("FoldedSteel") as MeshInstance3D
	var glass := board.get_node("Phosphor") as MeshInstance3D
	_check(steel.mesh.get_surface_count() == 1 and glass.mesh.get_surface_count() == 1, "one surface per part")
	_check(steel.mesh.get_aabb().size.y > 3.6 and glass.mesh.get_aabb().size.y >= 3.59, "metre scale")
	_check(glass.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "redundant glass shadows")
	_check(glass.get_instance_shader_parameter("landscape") == wide, "format")
	var mat := glass.material_override as ShaderMaterial
	_check(mat.shader == PrintArt.Motion and mat.get_shader_parameter("campaign") == id, "identity")
	_check(mat.get_shader_parameter("plates") == PrintArt.PLATES[id], "atlas")
	if materials.has(id):
		_check(materials[id] == mat, "shared material")
	materials[id] = mat

func _run() -> void:
	var city := preload("res://scripts/city_details.gd").new()
	root.add_child(city)
	city.generate()
	var districts := {}
	var visited := {}
	for key: Vector3i in Sites.SITES:
		var site: Array = Sites.SITES[key]
		var block := Vector2i(key.x, key.y)
		_check(not visited.has(block) and Plan.landmark_for_block(key.x, key.y).is_empty(), "exclusive plot")
		visited[block] = true
		var c := Vector3((key.x+.5)*Plan.BLOCK_SIZE, 0, (key.y+.5)*Plan.BLOCK_SIZE)
		districts[Plan.district_at(c)] = true
		city._load_block(block)
		var chunk: Node3D = city._loaded[block]
		var board := chunk.get_node_or_null("MotionPrint") as Node3D
		_check(board != null, str(key))
		if not board:
			continue
		_inspect(board, site[0], site[1] != Sites.PIER)
		_check(board.transform.is_equal_approx(Sites.mount(key)), "transform")
		var profile := Plan.lot_profile(key.x, key.y, key.z)
		var face := board.get_node("Phosphor") as MeshInstance3D
		var bounds: AABB = face.global_transform * face.get_aabb()
		if site[1] == Sites.PIER:
			_check(bounds.position.y > 8.35 and bounds.end.y < profile.height, "vertical clearance")
			_check(bounds.size.z + .34 < 5.23 * float(profile.depth) / 24., "window clearance")
		else:
			_check(bounds.position.y > profile.height + .85, "parapet clearance")
	_check(districts.size() == 8 and materials.size() == 5, "coverage")
	var line := preload("res://scripts/rail_system.gd").new()
	root.add_child(line)
	# Reuse the real shop factory without constructing the entire region.
	var region := preload("res://scripts/cascadia_roads.gd").new()
	region.add_child(region.promenades) # Normally parented by the full region's _ready.
	for town in region.FRONTS.values():
		for row in town:
			for shop in row.shops:
				if Sites.REGIONAL.has(shop[0]):
					region._shop(Vector3.ZERO, row.normal, shop[1], shop[0], shop[2])
	region._shop(Vector3.ZERO, Vector3.BACK, "Foundry", "PORT DISPATCH", 2)
	city.fit_platform_signs(line, region)
	_check(region.media_roofs.size() == 6, "regional leases")
	for caption in region.media_roofs:
		var shop: Node3D = region.media_roofs[caption]
		var roof := shop.get_node("MotionPrint") as Node3D
		_inspect(roof, Sites.REGIONAL[caption][1], true)
		var panel := roof.get_node("Phosphor") as MeshInstance3D
		_check(panel.visibility_range_end == shop.get_node("Model").visibility_range_end, "shop culling")
		var skin := roof.get_node("FoldedSteel") as MeshInstance3D
		var envelope := roof.transform * skin.get_aabb()
		_check(envelope.position.z > 1.65 and envelope.end.z < 4.41, "front roof strip")
	region.free()
	for i in [1, 2, 3]:
		var board := line.get_node("MLineStation_%02d/MotionPrint" % i) as Node3D
		_inspect(board, [Sites.BLUE, Sites.QUAY, Sites.SYNAXIS][i-1], true)
		var frame := board.get_node("FoldedSteel") as MeshInstance3D
		var bounds: AABB = frame.global_transform * frame.get_aabb()
		_check(bounds.position.y > 7.6 and absf(bounds.end.y-11.86) < .025, "platform mount")
	city.set_night_factor(1.)
	for mat in materials.values():
		_check(is_equal_approx(mat.get_shader_parameter("night"), 1.), "dimmer")
	city.set_night_factor(0.)
	for mat in materials.values():
		_check(is_zero_approx(mat.get_shader_parameter("night")), "day")
	var key := Vector2i(-3,-2)
	var old: Node3D = city._loaded[key].get_node("MotionPrint")
	city.set_focus(Vector3(195, 1, 195))
	await process_frame
	_check(not is_instance_valid(old), "unloaded board")
	city.set_focus(Vector3(-145, 1, -87))
	_inspect(city._loaded[key].get_node("MotionPrint"), Sites.MOON, false)
	if failures == 0:
		print("MOTION PRINT PASS / 16 lots, 3 platforms, 6 towns, 5 shared campaigns, night and reload")
	quit(1 if failures else 0)
