extends SceneTree
## Exercise the exact authored parts that are shared across the Tideway fleet.
const Hero = preload("res://scripts/kestrel_s6_visual.gd")

func _initialize() -> void:
	call_deferred("_check")

func _fail(message: String) -> void:
	push_error("TIDEWAY_REUSE " + message)
	quit(1)

func _check() -> void:
	var first := Hero.new()
	var second := Hero.new()
	first.configure(Color("667788"))
	second.configure(Color("ab2345"))
	root.add_child(first)
	root.add_child(second)
	var owned := first.find_children("*","MeshInstance3D",true,false)
	var neighbor := second.find_children("*","MeshInstance3D",true,false)
	if owned.size() != 6 or owned.size() != neighbor.size():
		_fail("Expected one body, four wheels and a detachable splitter")
		return
	for i in owned.size():
		var a := owned[i] as MeshInstance3D
		var b := neighbor[i] as MeshInstance3D
		if a.mesh != b.mesh or a.transform != b.transform or a.cast_shadow != b.cast_shadow:
			_fail("Missing shared art or differing pose on "+str(a.name))
			return
	var shell := second.get_node("KestrelMonocoque") as MeshInstance3D
	var source_mesh := shell.mesh
	var slot := second._source.surface_find_by_name("paint")
	var color := Color("ab2345")
	var mount := second.get_node("FrontSplitter") as MeshInstance3D
	var pose := mount.transform
	first.apply_damage(Vector4(.95,.96,.80,.75))
	first.update_motion(12.0,.5,true,true,false,.1)
	if shell.mesh != source_mesh or shell.get_active_material(slot).get_shader_parameter("enamel") != color or mount.transform != pose or not mount.visible or first.get_node("FrontSplitter").visible:
		_fail("Crash or paint state leaked to another car")
		return
	print("TIDEWAY_REUSE PASS shared fleet meshes, independent paint and damage")
	quit(0)
