extends RefCounted
## Same visible and physical vertices; only a disposable QA scene attaches this.
const SPAN: float = 3.20
static func stage(world: Node3D, garage: StaticBody3D) -> MeshInstance3D:
	var driveway := MeshInstance3D.new()
	driveway.name = "LanternDrivewayQA"
	driveway.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	driveway.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var b := SurfaceTool.new()
	b.begin(Mesh.PRIMITIVE_TRIANGLES)
	b.set_material(preload("res://scripts/material_library.gd").surface("PHOTO_SIDEWALK",Color("a4a098")))
	var baseline := -.080
	var span := SPAN
	var ease := .12
	var x0 := garage.global_position.x - 4.8
	var x1 := garage.global_position.x + 4.8
	for i in range(80):
		var t0 := span*float(i)/80.0
		var t1 := span*float(i+1)/80.0
		var z0 := garage.global_position.z-span+t0
		var z1 := garage.global_position.z-span+t1
		var y0 := baseline + .230*_eased(t0,span,ease)
		var y1 := baseline + .230*_eased(t1,span,ease)
		for v in [Vector3(x0,y0,z0),Vector3(x1,y0,z0),Vector3(x1,y1,z1),
				Vector3(x0,y0,z0),Vector3(x1,y1,z1),Vector3(x0,y1,z1)]:
			b.add_vertex(v)
	b.generate_normals()
	driveway.mesh = b.commit()
	world.add_child(driveway)
	driveway.create_trimesh_collision()
	return driveway

static func _eased(at: float, length: float, ease: float) -> float:
	if at<ease:
		return at*at/(2*ease*(length-ease))
	if at>length-ease:
		return 1-(length-at)*(length-at)/(2*ease*(length-ease))
	return (at-ease*.5)/(length-ease)
