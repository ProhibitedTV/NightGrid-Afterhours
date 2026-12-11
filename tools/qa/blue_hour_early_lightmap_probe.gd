extends RefCounted
## Disposable feature canary. Never referenced by the game or its launcher.
const SIZE := Vector2i(32, 32)

static func run(tree: SceneTree, mode: String, fixture: bool) -> Dictionary:
	if mode == "none":
		return {"mode": mode, "rendered": false, "total_us": 0}
	var started := Time.get_ticks_usec()
	var viewport := SubViewport.new()
	viewport.name = "EarlyLightmapFeatureCanary"
	viewport.size = SIZE
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.2
	var world := WorldEnvironment.new()
	world.environment = env
	viewport.add_child(world)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.0
	camera.position.z = 2.0
	camera.current = true
	viewport.add_child(camera)

	var mesh := QuadMesh.new()
	mesh.size = Vector2(1.4, 1.4)
	mesh.add_uv2 = true
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.WHITE
	material.roughness = 1.0
	mesh.material = material
	var receiver := MeshInstance3D.new()
	receiver.name = "CanaryReceiver"
	receiver.mesh = mesh
	receiver.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	receiver.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	viewport.add_child(receiver)

	# Both non-baseline modes allocate the same procedural atlas; only the
	# lit mode binds it to the receiver. No production texture or asset loads.
	var pixel := Image.create_empty(8, 8, false, Image.FORMAT_RGBAH)
	pixel.fill(Color(1.0, 1.0, 1.0, 1.0))
	var atlas := Texture2DArray.new()
	var data := LightmapGIData.new()
	var gi := LightmapGI.new()
	gi.interior = false
	gi.directional = false
	viewport.add_child(gi)
	if atlas.create_from_images([pixel]) != OK:
		viewport.free()
		return {"error": "procedural lightmap texture array could not be created"}
	var textures: Array[TextureLayered] = [atlas]
	data.set_lightmap_textures(textures)
	data.add_user(NodePath("../CanaryReceiver"), Rect2(0, 0, 1, 1), 0, -1)
	if mode == "atlas":
		gi.light_data = data
	tree.root.add_child(viewport)
	var arrays := mesh.surface_get_arrays(0)
	if data.get_user_count() != 1 or gi.get_node_or_null(data.get_user_path(0)) != receiver or (
		not arrays[Mesh.ARRAY_TEX_UV2] is PackedVector2Array or arrays[Mesh.ARRAY_TEX_UV2].is_empty()
		or (gi.light_data != null) != (mode == "atlas")):
		viewport.free()
		return {"error": "synthetic canary receiver, UV2 or atlas binding is invalid"}
	var ready := Time.get_ticks_usec()
	var result := {"mode": mode, "bound": gi.light_data != null, "rendered": false,
		"setup_us": ready - started, "receivers": data.get_user_count(), "atlas_resolution": [8, 8],
		"viewport": [SIZE.x, SIZE.y]}
	if not fixture:
		viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var drawn := Time.get_ticks_usec()
		var draws := RenderingServer.viewport_get_render_info(viewport.get_viewport_rid(),
			RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		var image := viewport.get_texture().get_image()
		var read := Time.get_ticks_usec()
		if draws < 1 or image == null or image.get_size() != SIZE:
			viewport.free()
			return {"error": "offscreen canary did not draw a real frame"}
		var center := image.get_pixel(16, 16).get_luminance()
		var corner := image.get_pixel(1, 1).get_luminance()
		if center <= corner + 0.015:
			viewport.free()
			return {"error": "canary receiver not distinguishable from background"}
		result.merge({"rendered": true, "draw_calls": draws, "first_draw_us": drawn - ready,
			"readback_us": read - drawn, "center_luma": center, "corner_luma": corner}, true)
	viewport.free()
	result["total_us"] = Time.get_ticks_usec() - started
	return result
