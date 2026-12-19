extends SceneTree
## Reproduce the original orientation correction offline. The source GLB
## still supplies the material slots and all textures at runtime.
const Art = preload("res://scripts/anubis_fitted_dressing.gd")
const Machine = preload("res://assets/art/anubis/hospitality/espresso.glb")
const OUTPUT = "res://assets/art/anubis/hospitality/espresso_fit.res"

func _initialize() -> void:
	var model := Machine.instantiate()
	var source := model.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var pose := source.transform
	var ancestor := source.get_parent() as Node3D
	while ancestor:
		pose = ancestor.transform * pose
		ancestor = ancestor.get_parent() as Node3D
	pose = Transform3D(Art._source_orientation(Machine.resource_path),Vector3.ZERO)*pose
	var corrected := ArrayMesh.new()
	for i in source.mesh.get_surface_count():
		var builder := SurfaceTool.new()
		builder.begin(Mesh.PRIMITIVE_TRIANGLES)
		builder.append_from(source.mesh,i,pose)
		builder.commit(corrected)
		corrected.surface_set_material(i,null)
	model.free()
	corrected.set_meta("pose",pose)
	var error := ResourceSaver.save(corrected,OUTPUT,ResourceSaver.FLAG_COMPRESS)
	print("HELIX ",error_string(error)," ",corrected.get_aabb()," surfaces=",corrected.get_surface_count())
	quit(int(error != OK))
