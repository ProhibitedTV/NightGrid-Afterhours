extends SceneTree

const Depth = preload("res://scripts/rigid_depth.gd")
const Row = preload("res://scripts/shop_row.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1

func _initialize() -> void:
	var kit := Row.new()
	var depth := Depth.new()
	var view := MeshInstance3D.new()
	var source := kit._model("Gallery") as ArrayMesh
	view.mesh = source
	var opaque := PackedVector3Array()
	var original := source.shadow_mesh if source.shadow_mesh else source
	for i in source.get_surface_count():
		var material := source.surface_get_material(i)
		if material is BaseMaterial3D and material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
			continue
		var surface := original.surface_get_arrays(i)
		for index in surface[Mesh.ARRAY_INDEX]:
			opaque.append(surface[Mesh.ARRAY_VERTEX][index])
	depth.attach(view)
	var caster := view.get_node_or_null("RigidDepth") as MeshInstance3D
	check(view.mesh == source and view.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "visible source")
	check(caster and caster.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "depth only")
	if caster:
		var merged := caster.mesh.surface_get_arrays(0)
		var triangles := PackedVector3Array()
		for index in merged[Mesh.ARRAY_INDEX]:
			triangles.append(merged[Mesh.ARRAY_VERTEX][index])
		check(caster.mesh.get_surface_count() == 1 and triangles == opaque, "opaque triangles and winding")
		var poses: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D(Basis.IDENTITY,Vector3.UP*3.4)]
		var pair := depth.stack(source,poses)
		check(pair.size()==2 and pair[1].mesh == caster.mesh and pair[0].instance_count == pair[1].instance_count,"reuse floor depth")
		if DisplayServer.get_name() != "headless" and pair.size()==2:
			check(pair[0].buffer == pair[1].buffer, "matching floor transforms")
	view.free()
	for mode in ["alpha","shader","two sided","disabled"]:
		view = MeshInstance3D.new()
		view.mesh = source
		var mat := StandardMaterial3D.new()
		view.set_surface_override_material(0,mat)
		match mode:
			"alpha": mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			"two sided": mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			"shader":
				var other := ShaderMaterial.new()
				other.shader = preload("res://shaders/passage_paving.gdshader")
				view.set_surface_override_material(0,other)
			"disabled": view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var before := view.cast_shadow
		depth.attach(view)
		check(view.get_child_count()==0 and view.cast_shadow==before, "fallback "+mode)
		view.set_surface_override_material(0,null)
		view.free()
	print("RIGID DEPTH ", "PASS" if failures==0 else "FAIL")
	quit(int(failures>0))
