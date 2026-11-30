extends RefCounted
## Only the independently reviewed fitout candidate. Never bind its atlas to
## separately instantiated meshes: keep the entire packed receiver hierarchy.
const SHELL_SHA = "194345a9499e351cadcdbbb36860118f979d28e90869f3a62579fdaeaf7221f8"
const SCENE_SHA = "249f09109584a6b2437aaa1aa628fc4baf722285715821e4eec58fef23f59724"
const EXR_SHA = "528f6d78180b6feea64a7d0682c2de7766f80ea33d5d6f95254fb691d88b33c6"
const DATA_SHA = "d3cd32a235fede4a60156ba0960bd17cb92db9415f73a8def0668f8ca6243441"
const RECEIVERS = 124
const PROBES = 14

static func valid(packed: PackedScene) -> bool:
	if packed == null:
		return false
	var scene := packed.instantiate() as Node3D
	if scene == null:
		return false
	var ok := _valid_root(scene)
	scene.free()
	return ok

static func _valid_root(scene: Node3D) -> bool:
	var gi := scene.get_node_or_null("Indirect") as LightmapGI
	var art := scene.get_node_or_null("BreakroomFitout") as Node3D
	if gi == null or gi.light_data == null or gi.get_child_count()!=PROBES or not gi.directional or not gi.interior:
		return false
	if art == null or not art.position.is_equal_approx(Vector3(20.015,0,27.45)) or not art.basis.is_equal_approx(Basis(Vector3.UP,PI)):
		return false
	if art.find_children("*","MeshInstance3D",true,false).size()!=15 or not scene.find_children("*","Light3D",true,false).is_empty():
		return false
	var meshes := scene.find_children("*","MeshInstance3D",true,false)
	var data := gi.light_data
	if meshes.size()!=RECEIVERS or data.get_user_count()!=RECEIVERS or not data.is_using_spherical_harmonics() or data.lightmap_textures.is_empty():
		return false
	var assigned := {}
	for i in data.get_user_count():
		var path := data.get_user_path(i)
		var mesh := gi.get_node_or_null(path) as MeshInstance3D
		if assigned.has(path) or mesh == null or mesh.mesh == null or mesh.gi_mode!=GeometryInstance3D.GI_MODE_STATIC:
			return false
		for surface in mesh.mesh.get_surface_count():
			var arrays := mesh.mesh.surface_get_arrays(surface)
			var uv: Variant = arrays[Mesh.ARRAY_TEX_UV2]
			if not uv is PackedVector2Array or uv.size()!=arrays[Mesh.ARRAY_VERTEX].size():
				return false
		assigned[path]=true
	return true

static func load_review(path: String, expected: String) -> PackedScene:
	if not path.begins_with("res://") or not path.ends_with(".res") or expected.length()!=64 or FileAccess.get_sha256(path)!=expected:
		return null
	# Never silently resolve an original production atlas or mutable mesh.
	if not ResourceLoader.get_dependencies(path).is_empty():
		return null
	var packed := ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not valid(packed) or packed.get_meta("native_baked_scene_sha256","")!=SCENE_SHA or packed.get_meta("native_shell_sha256","")!=SHELL_SHA:
		return null
	return packed
