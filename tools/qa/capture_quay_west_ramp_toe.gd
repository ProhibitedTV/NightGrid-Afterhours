extends SceneTree
## Uses actual world and curb substrate. Isolated QA authoring only.
const Ramp = preload("res://tools/qa/quay_west_ramp_toe_fixture.gd")
const CONCRETE = preload("res://scripts/material_library.gd")

func _initialize() -> void:
	call_deferred("_capture")

func _fail(why: String) -> void:
	push_error("QUAY_WEST_RAMP_CAPTURE: " + why)
	quit(1)

func _cut_baseline_display_slab(world: Node3D) -> bool:
	var slab := world.get_node_or_null("PhotographicSidewalk_-1_-4") as MeshInstance3D
	if slab == null or not slab.mesh is BoxMesh or not slab.position.is_equal_approx(Vector3(-29, 0.07, -203)):
		return false
	var original := slab.mesh as BoxMesh
	if not original.size.is_equal_approx(Vector3(42,0.14,42)):
		return false
	var cut_z1 := Ramp.CROSS - Ramp.CLEAR_HALF - Ramp.FLARE_LENGTH
	var cut_z2 := Ramp.CROSS + Ramp.CLEAR_HALF + Ramp.FLARE_LENGTH
	var cut_x := Ramp.TOX - Ramp.RUN - Ramp.LANDING - Ramp.TEST_TIE
	var rects := [Rect2(-50,-224,42,cut_z1+224),
		Rect2(-50,cut_z2,42,-182-cut_z2),
		Rect2(-50,cut_z1,cut_x+50,cut_z2-cut_z1)]
	for r: Rect2 in rects:
		var box := BoxMesh.new()
		box.size = Vector3(r.size.x,original.size.y,r.size.y)
		var section := MeshInstance3D.new()
		section.name = "OriginalPavementRetention"
		section.mesh = box
		section.material_override = slab.material_override
		section.position = Vector3(r.get_center().x,slab.position.y,r.get_center().y)
		world.add_child(section)
	slab.hide()
	return true

func _release_visual_curb_toe(world: Node3D) -> bool:
	# The current generic curb is a single non-colliding MultiMesh instance.
	# Plan one exact owner before changing the isolated screenshot scene.
	var hit_mesh: MultiMesh
	var hit_material: Material
	var at_index := -1
	var city := world.get_node("CityDetails")
	for chunk: Node3D in (city.get("_loaded") as Dictionary).values():
		var owner := chunk.get_node_or_null("VisualBatches")
		if owner == null:
			continue
		var meshes: Array = owner.get("_meshes")
		var materials: Array = owner.get("_materials")
		for row in range(meshes.size()):
			var batch := meshes[row] as MultiMesh
			for i in range(batch.instance_count):
				var pose := batch.get_instance_transform(i)
				if pose.origin.distance_to(Vector3(-8.2,0.18,-203.0)) < 0.005 and (
						pose.basis.get_scale().distance_to(Vector3(0.48,0.24,42.0)) < 0.005):
					if hit_mesh != null:
						return false
					hit_mesh = batch
					hit_material = materials[row]
					at_index = i
	if hit_mesh == null or hit_material == null:
		return false
	# The backing MultiMesh is built separately for each streamed owner.
	# Mutate only its known existing non-colliding render transform in QA.
	hit_mesh.set_instance_transform(at_index,Transform3D(Basis.from_scale(Vector3.ZERO),Vector3.ZERO))
	for span: Vector2 in [Vector2(-224.0,Ramp.CROSS-Ramp.CLEAR_HALF-Ramp.FLARE_LENGTH),
			Vector2(Ramp.CROSS+Ramp.CLEAR_HALF+Ramp.FLARE_LENGTH,-182.0)]:
		var block := BoxMesh.new()
		block.size = Vector3(0.48,0.24,span.y-span.x)
		var retained := MeshInstance3D.new()
		retained.name = "RetainedStockQuayCurb"
		retained.mesh = block
		retained.position = Vector3(-8.2,0.18,(span.x+span.y)*0.5)
		retained.material_override = hit_material
		world.add_child(retained)
	return true

func _review_tactile_band(world: Node3D) -> void:
	# An illustrative warning panel across the ramp throat, not a collision
	# surrogate or a signal call. It must be coordinated with the final owner.
	var skin := SurfaceTool.new()
	skin.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mortar := StandardMaterial3D.new()
	mortar.albedo_color = Color("bd913f")
	mortar.roughness = 0.91
	skin.set_material(mortar)
	var x0 := Ramp.TOX - 0.05
	var x1 := x0 - 0.61
	var z0 := Ramp.CROSS - Ramp.CLEAR_HALF
	var z1 := Ramp.CROSS + Ramp.CLEAR_HALF
	for n in range(8):
		var a := lerpf(x0,x1,n / 8.0)
		var c := lerpf(x0,x1,(n+1) / 8.0)
		for p: Vector2 in [Vector2(a,z0),Vector2(c,z1),Vector2(c,z0),
			Vector2(a,z0),Vector2(a,z1),Vector2(c,z1)]:
			skin.set_normal(Vector3.UP)
			skin.add_vertex(Vector3(p.x,Ramp.height(p.x,p.y)+0.0035,p.y))
	var dome := CylinderMesh.new()
	dome.top_radius = 0.007
	dome.bottom_radius = 0.012
	dome.height = 0.004
	dome.radial_segments = 10
	dome.rings = 0
	for row in range(10):
		for col in range(39):
			var x := x1 + 0.045 + row * 0.058
			var z := z0 + 0.045 + col * 0.061
			skin.append_from(dome,0,Transform3D(Basis.IDENTITY,Vector3(x,Ramp.height(x,z)+0.0055,z)))
	var panel := MeshInstance3D.new()
	panel.name = "ProvisionalToeWarningBand"
	panel.mesh = skin.commit()
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panel.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	world.add_child(panel)

func _capture() -> void:
	var output := OS.get_environment("QUAY_RAMP_TOE_OUT")
	if DisplayServer.get_name() == "headless" or not output.is_absolute_path() or (
		not OS.get_user_data_dir().contains("quay-ramp-toe") or DirAccess.make_dir_recursive_absolute(output) != OK):
		_fail("Use graphical mode, isolated quay-ramp-toe profile and absolute output")
		return
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	await process_frame
	world.get_node("GameMenus").call("hide_for_game")
	(world.get_node("HUD") as CanvasLayer).visible = false
	world.set_process(false)
	world.set_physics_process(false)
	(world.get("player") as CharacterBody3D).set_physics_process(false)
	world.get_node("CityDetails").call("set_focus", Vector3(-13, 0, Ramp.CROSS))
	world.get_node("NightLighting").call("set_focus", Vector3(-13, 0, Ramp.CROSS))
	var phase := OS.get_environment("QUAY_RAMP_TOE_PHASE")
	world.get("day_night").call("set_hour", 12.0 if phase != "dusk" else 20.18)
	var revised := OS.get_cmdline_user_args().has("--ramp-fixture")
	if revised:
		if not _release_visual_curb_toe(world) or not _cut_baseline_display_slab(world):
			_fail("Could not identify exact stock curb and slab visual owners")
			return
		world.add_child(Ramp.new())
		_review_tactile_band(world)
	var camera: Camera3D = world.get("camera")
	camera.fov = 64.0
	for shot in [
		["toe", Vector3(-6.15, 1.53, Ramp.CROSS + 1.95), Vector3(-10.12, 0.02, Ramp.CROSS-0.45)],
		["diagonal", Vector3(-7.86, 1.60, Ramp.CROSS - 3.7), Vector3(-11.51, 0.09, Ramp.CROSS+0.25)]]:
		camera.global_position = shot[1]
		camera.look_at(shot[2])
		for frame in range(4):
			await process_frame
			await RenderingServer.frame_post_draw
		var path := output.path_join("%s-%s-%s.png" % ["ramp" if revised else "base", phase, shot[0]])
		if root.get_texture().get_image().save_png(path) != OK:
			_fail("Could not write actual framebuffer")
			return
		print("QUAY_WEST_RAMP_FRAME ", path, " ", FileAccess.get_sha256(path))
	quit(0)
