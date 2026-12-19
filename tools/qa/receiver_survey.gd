extends RefCounted
## Offline geometry and fixture survey only. No runtime dependency on Blender.
static func xyz(v: Vector3) -> Array:
	return [v.x,v.y,v.z]

static func capture(site: Node3D, folder: String, cameras: Array = []) -> void:
	var raw := FileAccess.open(folder.path_join("survey.bin"),FileAccess.WRITE)
	var parts := []
	var lights := []
	for lamp: Light3D in site.find_children("*","Light3D",true,false):
		if not lamp.is_visible_in_tree(): continue
		var c := lamp.light_color.srgb_to_linear()
		lights.append([xyz(site.to_local(lamp.global_position)),xyz(-lamp.global_basis.z),[c.r,c.g,c.b],
			lamp.light_energy,lamp.spot_angle if lamp is SpotLight3D else 0.,str(lamp.name)])
	var views := site.find_children("*","MeshInstance3D",true,false)
	if site.name == &"BrickwaterServiceAlley":
		for shell in site.get_parent().find_children("BrickwaterEnvelope*","Node3D",false,false):
			views.append_array(shell.find_children("*","MeshInstance3D",true,false))
	# Transient stand-ins for the visible instance transforms in a survey.
	# No meshes are added to the gameplay tree or retained after writing.
	var copies := []
	# City chunks submit the pavement and street furniture as world-space RIDs.
	# Read the retained source transforms only during this offline export.
	var owner := site.get_node_or_null("VisualBatches")
	if owner:
		var groups: Array = owner.get("_meshes")
		var finishes: Array = owner.get("_materials")
		for group in groups.size():
			var batch_data: MultiMesh = groups[group]
			for index in batch_data.instance_count:
				var item := MeshInstance3D.new()
				item.name = "Batch_%d_%d"%[group,index]
				item.mesh = batch_data.mesh
				item.material_override = finishes[group]
				item.transform = batch_data.get_instance_transform(index)
				copies.append(item)
				views.append(item)
	for batch: MultiMeshInstance3D in site.find_children("*","MultiMeshInstance3D",true,false):
		if not batch.is_visible_in_tree() or batch.cast_shadow==3: continue
		var mm := batch.multimesh
		if not mm or not mm.mesh: continue
		for index in (mm.visible_instance_count if mm.visible_instance_count>=0 else mm.instance_count):
			var instance := MeshInstance3D.new()
			instance.mesh = mm.mesh
			instance.material_override = batch.material_override
			instance.transform = batch.global_transform * mm.get_instance_transform(index)
			instance.name = batch.name
			copies.append(instance)
			views.append(instance)
	for view: MeshInstance3D in views:
		var attached := view.is_inside_tree()
		if (attached and not view.is_visible_in_tree()) or not view.mesh or view.cast_shadow==3 or view.skin: continue
		var tr := site.global_transform.affine_inverse()*(view.global_transform if attached else view.transform)
		for i in view.mesh.get_surface_count():
			var arrays := view.mesh.surface_get_arrays(i)
			if arrays.is_empty(): continue
			var points: PackedVector3Array = tr * arrays[Mesh.ARRAY_VERTEX]
			var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array(range(points.size()))
			var m := view.get_active_material(i)
			var color := Color(.42,.41,.39)
			var rough := .74
			var metal := 0.
			var albedo := ""
			var normal := ""
			var emission := Color.BLACK
			if m is BaseMaterial3D:
				color = m.albedo_color
				rough = m.roughness
				metal = m.metallic
				if m.albedo_texture: albedo = m.albedo_texture.resource_path
				if m.normal_texture: normal = m.normal_texture.resource_path
				if m.emission_enabled: emission = m.emission.srgb_to_linear()*m.emission_energy_multiplier
			elif m is ShaderMaterial:
				for param in m.shader.get_shader_uniform_list():
					var slot := str(param.name)
					if slot not in ["concrete_color","concrete","paint","relief","brick","bump","substrate"]: continue
					var tex = m.get_shader_parameter(slot)
					if tex is Texture2D:
						if slot in ["relief","bump"]: normal = tex.resource_path
						else: albedo = tex.resource_path
				if "row_glass" in m.shader.resource_path:
					color = Color(.24,.33,.35,.26)
					rough = .18
			color = color.srgb_to_linear()
			parts.append([str(site.get_path_to(view)) if attached else str(view.name),points.size(),uvs.size(),indices.size(),
				[color.r,color.g,color.b,color.a],rough,metal,albedo,normal,[emission.r,emission.g,emission.b],
				xyz((tr*view.get_aabb()).position),xyz((tr*view.get_aabb()).end)])
			raw.store_buffer(points.to_byte_array())
			if uvs.size(): raw.store_buffer(uvs.to_byte_array())
			raw.store_buffer(indices.to_byte_array())
	raw.close()
	for instance in copies: instance.free()
	var manifest := FileAccess.open(folder.path_join("survey.json"),FileAccess.WRITE)
	manifest.store_string(JSON.stringify({"parts":parts,"lights":lights,"cameras":cameras}))
	manifest.close()
