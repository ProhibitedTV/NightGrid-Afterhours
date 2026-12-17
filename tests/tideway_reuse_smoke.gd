extends SceneTree
## Exercise the exact authored parts that are shared across the Tideway fleet.
const Hero = preload("res://scripts/kestrel_s6_visual.gd")

func _initialize() -> void:
	call_deferred("_check")

func _fail(message: String) -> void:
	push_error("TIDEWAY_REUSE " + message)
	quit(1)

func _check() -> void:
	var enabled := "--tideway-pilot" in OS.get_cmdline_user_args() and not "--tideway-reference" in OS.get_cmdline_user_args()
	var first := Hero.new()
	var second := Hero.new()
	var original := Hero.new()
	original.set("_reuse",false)
	for vehicle in [first,second,original]:
		vehicle.configure(Color("667788") if vehicle != second else Color("ab2345"))
		root.add_child(vehicle)
	var owned := first.find_children("*","MeshInstance3D",true,false)
	var baseline := original.find_children("*","MeshInstance3D",true,false)
	var neighbor := second.find_children("*","MeshInstance3D",true,false)
	if owned.size() != baseline.size() or neighbor.size() != owned.size() or owned.is_empty():
		_fail("Changed mesh instance count")
		return
	var count := 0
	for i in owned.size():
		var part := owned[i] as MeshInstance3D
		var other := neighbor[i] as MeshInstance3D
		var base := baseline[i] as MeshInstance3D
		if part.global_transform != base.global_transform or part.cast_shadow != base.cast_shadow or part.visible != base.visible:
			_fail("Changed transform, visibility or shadow")
			return
		if not (part.mesh is BoxMesh or part.mesh is CylinderMesh):
			continue
		count += 1
		if (part.mesh == other.mesh) != enabled or base.mesh == part.mesh:
			_fail("Unexpected mesh sharing for %s" % part.name)
			return
		if part.mesh.get_class() != base.mesh.get_class() or part.mesh.get_aabb() != base.mesh.get_aabb():
			_fail("Geometry changed")
			return
		var src := base.mesh.surface_get_arrays(0)
		var dst := part.mesh.surface_get_arrays(0)
		for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TANGENT,Mesh.ARRAY_INDEX]:
			if src[channel] != dst[channel]:
				_fail("Vertex channel changed on %s" % part.name)
				return
		var mat := part.material_override as StandardMaterial3D
		var reference := base.material_override as StandardMaterial3D
		if mat.albedo_color != reference.albedo_color or mat.roughness != reference.roughness or mat.metallic != reference.metallic:
			_fail("Surface changed")
			return
	if count < 70 or (first.get_node("CarbonUndertray").material_override == second.get_node("CarbonUndertray").material_override) != enabled:
		_fail("Expected the complete model and flag-dependent trim reuse")
		return
	var shell := second.get_node("KestrelMonocoque") as MeshInstance3D
	var source_mesh := shell.mesh
	var source_color := (shell.material_override as StandardMaterial3D).albedo_color
	var mount := second.get_node("FrontSplitter") as MeshInstance3D
	var position := mount.transform
	first.apply_damage(Vector4(.95,.96,.80,.75))
	first.update_motion(12.0,.5,true,true,false,.1)
	if shell.mesh != source_mesh or shell.material_override.albedo_color != source_color or mount.transform != position or not mount.visible or first.get_node("FrontSplitter").visible:
		_fail("Crash or paint state leaked to another car")
		return
	print("TIDEWAY_REUSE PASS enabled=",enabled," exact primitive meshes=",count)
	quit(0)
