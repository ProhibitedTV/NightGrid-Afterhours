extends RefCounted
## QA-only ownership swap within the 28 m visual station window. A complete dry
## run validates production resources before any changes to renderer instances.
const EDGE = Color("707b88")
const NORTH = -220.0
const SOUTH = -192.0
const CROSS = -195.30
const CLIP = Rect2(-7.0,NORTH,14.0,28.0)
const WEST_CURB = -8.0
const EAST_CURB = -2.0
const ROAD_LEVEL = 0.020
const LEGACY_ASPHALT_DATUM = 0.008
const NORTH_COURSE_TAPER = 0.48
const SOUTH_COURSE_TAPER = 0.40
const WALK_LEVEL = 0.140
const GUTTER_BAND_WIDTH = .10
const TACTILE_SKIN = .002
const PAINT = Color("f0eadf")

func _clip(rect: Rect2, cut: Rect2) -> Array[Rect2]:
	var middle := rect.intersection(cut)
	if middle.get_area() < 0.00001:
		return [rect]
	var pieces: Array[Rect2] = [
		Rect2(rect.position,Vector2(rect.size.x,middle.position.y-rect.position.y)),
		Rect2(Vector2(rect.position.x,middle.end.y),Vector2(rect.size.x,rect.end.y-middle.end.y)),
		Rect2(Vector2(rect.position.x,middle.position.y),Vector2(middle.position.x-rect.position.x,middle.size.y)),
		Rect2(Vector2(middle.end.x,middle.position.y),Vector2(rect.end.x-middle.end.x,middle.size.y)),
	]
	return pieces.filter(func(piece: Rect2) -> bool: return piece.has_area())

func _road_mesh(rectangles: Array[Rect2]) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var tangents := PackedFloat32Array()
	for rect: Rect2 in rectangles:
		var a := Vector3(rect.position.x,.008,rect.position.y)
		var b := Vector3(rect.end.x,.008,rect.position.y)
		var c := Vector3(rect.end.x,.008,rect.end.y)
		var d := Vector3(rect.position.x,.008,rect.end.y)
		for at: Vector3 in [a,b,c,a,c,d]:
			verts.append(at)
			normals.append(Vector3.UP)
			uv.append(Vector2(at.x,at.z)/3.5)
			tangents.append_array(PackedFloat32Array([1,0,0,-1]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _pavement_plan(world: Node3D) -> Dictionary:
	var roads := world.get_node_or_null("PhotoRoadNetwork")
	if roads == null:
		return {}
	var plan := []
	var area := 0.0
	for item: Array in [["_dry","DryPhotographicAsphalt"],["_damp","DampPhotographicGutters"]]:
		var node := roads.get_node_or_null(item[1]) as MeshInstance3D
		if node == null or node.mesh == null or node.material_override == null:
			return {}
		var all: Array[Rect2] = roads.get(item[0])
		var preserved: Array[Rect2] = []
		for rect: Rect2 in all:
			area += rect.intersection(CLIP).get_area()
			preserved.append_array(_clip(rect,CLIP))
		var replacement := _road_mesh(preserved)
		plan.append({"node":node,"render":replacement})
	if absf(area-392.0) > 0.02:
		return {}
	return {"patches":plan,"area":area}

func _walk_surface_plan(world: Node3D) -> Dictionary:
	var original := world.get_node_or_null("PhotographicSidewalk_-1_-4") as MeshInstance3D
	var box := original.mesh as BoxMesh if original != null else null
	if box == null or original.material_override == null or original.get_child_count() != 0:
		return {}
	var origin := original.global_position
	var old_bounds := Rect2(Vector2(origin.x-box.size.x*.5,origin.z-box.size.z*.5),
		Vector2(box.size.x,box.size.z))
	var ramp_mouth := Rect2(-11.0,CROSS-1.2,3.0,2.4)
	if not old_bounds.encloses(ramp_mouth) or absf((origin.y+box.size.y*.5)-WALK_LEVEL)>.001:
		return {}
	# The source material is world-space triplanar, so splitting the old box
	# preserves texture phase on the untouched sidewalk pieces.
	var material := original.material_override as StandardMaterial3D
	if material == null or not material.uv1_triplanar or not material.uv1_world_triplanar:
		return {}
	return {"original":original,"pieces":_clip(old_bounds,ramp_mouth),"height":box.size.y,
		"level":origin.y,"material":material,"clipped_area":old_bounds.intersection(ramp_mouth).get_area()}

func _restore_walk_surrounds(stage: Node3D, plan: Dictionary) -> void:
	for portion: Rect2 in plan["pieces"]:
		var visual := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(portion.size.x,float(plan["height"]),portion.size.y)
		visual.mesh = box
		visual.material_override = plan["material"]
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(visual)
		var center := portion.get_center()
		visual.global_position = Vector3(center.x,float(plan["level"]),center.y)

func _end_piece(pose: Transform3D, from: float, to: float) -> Transform3D:
	var result := pose
	result.origin.z = (from+to)*0.5
	result.basis.z.z = to-from
	return result

func _west_curb_plan(world: Node3D) -> Dictionary:
	# The visible toe is separate from PhotographicSidewalk's flat slab.
	var owner := world.get_node_or_null("CityDetails/Block_-1_-4/VisualBatches")
	if owner == null:
		return {}
	var meshes: Array = owner.get("_meshes")
	var materials: Array = owner.get("_materials")
	if meshes.size()!=materials.size():
		return {}
	var result := {}
	var hits := 0
	for j in range(meshes.size()):
		var batch := meshes[j] as MultiMesh
		var material := materials[j] as StandardMaterial3D
		if batch == null or material == null or not material.uv1_world_triplanar:
			continue
		var kept: Array[Transform3D] = []
		var changed := false
		for i in range(batch.instance_count):
			var pose := batch.get_instance_transform(i)
			var at := pose.origin
			var exact_west_curb := at.is_equal_approx(Vector3(-8.2,.18,-203.0)) and \
				pose.basis.is_equal_approx(Basis().scaled(Vector3(.48,.24,42.0)))
			if not exact_west_curb:
				kept.append(pose)
				continue
			hits += 1
			changed = true
			var mouth_from := CROSS-1.2
			var mouth_to := CROSS+1.2
			if mouth_from <= at.z-21.0 or mouth_to >= at.z+21.0:
				return {}
			kept.append(_end_piece(pose,at.z-21.0,mouth_from))
			kept.append(_end_piece(pose,mouth_to,at.z+21.0))
		if changed:
			result = {"batch":batch,"kept":kept}
	return result if hits==1 else {}

func _paint_plan(world: Node3D) -> Dictionary:
	var owner := world.get_node_or_null("CityDetails/GlobalVisualBatches")
	if owner == null:
		return {}
	var meshes: Array = owner.get("_meshes")
	var materials: Array = owner.get("_materials")
	var updates: Array = []
	var dashes := 0
	var edges := 0
	for j in range(meshes.size()):
		var batch := meshes[j] as MultiMesh
		var tint := materials[j] as StandardMaterial3D
		if tint == null:
			continue
		var kept: Array[Transform3D] = []
		var changed := false
		for i in range(batch.instance_count):
			var p := batch.get_instance_transform(i)
			var x := p.origin.x
			var z := p.origin.z
			var longitudinal_edge := absf(absf(x)-6.65)<.001 and absf(p.basis.z.z-490.0)<.001 and tint.albedo_color.is_equal_approx(EDGE)
			var crossing_dash := absf(x)<.001 and z>NORTH and z<SOUTH and absf(p.basis.z.z-2.3)<.001 and absf(p.basis.x.x-.16)<.001 and absf(p.origin.y-.018)<.001
			if longitudinal_edge:
				kept.append(_end_piece(p,-245.0,NORTH))
				kept.append(_end_piece(p,SOUTH,245.0))
				changed = true
				edges += 1
			elif crossing_dash:
				changed = true
				dashes += 1
			else:
				kept.append(p)
		if changed:
			updates.append({"batch":batch,"kept":kept})
	# In dummy/headless Godot reads no GPU-backed transforms. Do not silently
	# stamp new marks when the real ownership cannot be established.
	if edges!=2 or dashes!=4:
		return {}
	return {"patches":updates,"edges":edges,"dashes":dashes}

func _material(tint: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = tint
	result.roughness = .86
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	return result

func _quad(stage: Node3D, id: String, x0: float, x1: float, z0: float,
		z1: float, y0: float, y1: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	var a := Vector3(x0,y0,z0)
	var b := Vector3(x1,y1,z0)
	var c := Vector3(x1,y1,z1)
	var d := Vector3(x0,y0,z1)
	var normal := (b-a).cross(d-a).normalized()
	if normal.y < 0:
		normal = -normal
	for v: Vector3 in [a,b,c,a,c,d]:
		st.set_normal(normal)
		st.set_uv(Vector2(v.x,v.z)/3.5)
		st.add_vertex(v)
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = st.commit()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(node)

func _course_height(z: float) -> float:
	var blend := minf((z-NORTH)/NORTH_COURSE_TAPER,(SOUTH-z)/SOUTH_COURSE_TAPER)
	return lerpf(LEGACY_ASPHALT_DATUM,ROAD_LEVEL,clampf(blend,0.0,1.0))

func _course_section(stage: Node3D, label: String, from: float, to: float,
		material: Material, lift: float = 0.0, x0: float = WEST_CURB, x1: float = EAST_CURB) -> void:
	var builder := SurfaceTool.new()
	builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	builder.set_material(material)
	var a := Vector3(x0,_course_height(from)+lift,from)
	var b := Vector3(x1,a.y,from)
	var c := Vector3(x1,_course_height(to)+lift,to)
	var d := Vector3(x0,c.y,to)
	var normal := (d-a).cross(b-a).normalized()
	for at: Vector3 in [a,b,c,a,c,d]:
		builder.set_normal(normal)
		# Use the source PhotoRoadNetwork tangent and world UV stationing, so
		# the short end cuts don't restart or shear the photo-asphalt scan.
		builder.set_tangent(Plane(1.0,0.0,0.0,-1.0))
		builder.set_uv(Vector2(at.x,at.z)/3.5)
		builder.add_vertex(at)
	var visual := MeshInstance3D.new()
	visual.name = label
	visual.mesh = builder.commit()
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(visual)

func _lay_course_limits(stage: Node3D, original_asphalt: Material, gutter: Material = null) -> void:
	var owner := gutter if gutter != null else original_asphalt
	# One partitioned surface: the edge strips replace the corresponding
	# pavement triangles instead of lying on top, and share the same datum,
	# UV, normals and tapers. This is not a lowered trench or drain outlet.
	for band: Array in [
		["WearingCourseNorthTaper","North",NORTH,NORTH+NORTH_COURSE_TAPER],
		["OnlyWearingCourse","Core",NORTH+NORTH_COURSE_TAPER,SOUTH-SOUTH_COURSE_TAPER],
		["WearingCourseSouthTaper","South",SOUTH-SOUTH_COURSE_TAPER,SOUTH],
	]:
		_course_section(stage,band[0],band[2],band[3],original_asphalt,0.0,WEST_CURB+GUTTER_BAND_WIDTH,EAST_CURB-GUTTER_BAND_WIDTH)
		_course_section(stage,"InlaidWest"+str(band[1]),band[2],band[3],owner,0.0,WEST_CURB,WEST_CURB+GUTTER_BAND_WIDTH)
		_course_section(stage,"InlaidEast"+str(band[1]),band[2],band[3],owner,0.0,EAST_CURB-GUTTER_BAND_WIDTH,EAST_CURB)
	# 25mm repaired butt joints, not stripes or stop markings. Both are
	# inside the owned pavement window and before its unchanged endpoints.
	var sealed_joint := _material(Color("303437"))
	_course_section(stage,"NorthConstructionJoint",NORTH+.065,NORTH+.090,sealed_joint,.0014,WEST_CURB+GUTTER_BAND_WIDTH,EAST_CURB-GUTTER_BAND_WIDTH)
	_course_section(stage,"SouthConstructionJoint",SOUTH-.090,SOUTH-.065,sealed_joint,.0014,WEST_CURB+GUTTER_BAND_WIDTH,EAST_CURB-GUTTER_BAND_WIDTH)

func _ramp_top(x: float, west: bool) -> float:
	var meters_from_road := WEST_CURB-x if west else x-EAST_CURB
	return lerpf(ROAD_LEVEL,WALK_LEVEL,clampf(meters_from_road/1.8,0.0,1.0))

func _layout(stage: Node3D, original_asphalt: Material, walks: Material, gutter: Material) -> void:
	var white := _material(PAINT)
	var tactile := _material(Color("d0ad6a"))
	# Width 6m, carved out of the larger rectangular pavement instead of laid
	# as a thin stripe above 14m of existing traffic paint. The unused east
	# side reads as a plaza surface in QA; it is not yet a sidewalk authority.
	_lay_course_limits(stage,original_asphalt,gutter)
	_quad(stage,"MarketForecourt",-.2,8.0,NORTH,SOUTH,WALK_LEVEL,WALK_LEVEL,walks)
	# Draft bars at 1.58m/1.63m back from the zebra facing respective
	# right-hand travel lanes; signal operation does not change.
	_quad(stage,"StopNorthbound",-4.88,-2.14,-192.77,-192.53,ROAD_LEVEL+.005,ROAD_LEVEL+.005,white)
	_quad(stage,"StopSouthbound",-7.86,-5.12,-198.12,-197.88,ROAD_LEVEL+.005,ROAD_LEVEL+.005,white)
	# Each short zebra meets the two labeled curb/ramp mouths. No legacy
	# center or edge dash is allowed to cross through this strip of paint.
	for x: float in [-7.65,-7.05,-6.45,-5.85,-5.25,-4.65,-4.05,-3.45,-2.85,-2.25]:
		_quad(stage,"CrossingStripe",x-.16,x+.16,CROSS-1.07,CROSS+1.07,ROAD_LEVEL+.006,ROAD_LEVEL+.006,white)
	for z: float in [-215.4,-209.2,-203.0,-197.6]:
		_quad(stage,"ContinuityDash",-5.05,-4.95,z-.83,z+.83,ROAD_LEVEL+.004,ROAD_LEVEL+.004,white)
	# A pair of 1.8m run / 0.12m rise visual transitions with 2.4m mouth,
	# and 1.2m level landings at both ends. Existing collision is untouched.
	_quad(stage,"RampWest",-9.8,WEST_CURB,CROSS-1.2,CROSS+1.2,WALK_LEVEL,ROAD_LEVEL,walks)
	_quad(stage,"LandingWest",-11.0,-9.8,CROSS-1.2,CROSS+1.2,WALK_LEVEL,WALK_LEVEL,walks)
	_quad(stage,"RampEast",EAST_CURB,-.2,CROSS-1.2,CROSS+1.2,ROAD_LEVEL,WALK_LEVEL,walks)
	_quad(stage,"WarningTileWest",-8.72,-8.17,CROSS-1.14,CROSS+1.14,
		_ramp_top(-8.72,true)+TACTILE_SKIN,_ramp_top(-8.17,true)+TACTILE_SKIN,tactile)
	_quad(stage,"WarningTileEast",-1.92,-1.69,CROSS-1.2,CROSS+1.2,
		_ramp_top(-1.92,false)+TACTILE_SKIN,_ramp_top(-1.69,false)+TACTILE_SKIN,tactile)
	for span: Vector2 in [Vector2(NORTH,CROSS-1.2),Vector2(CROSS+1.2,SOUTH)]:
		_quad(stage,"ForecourtCurb",EAST_CURB,-.2,span.x,span.y,WALK_LEVEL,WALK_LEVEL,walks)


func apply(world: Node3D, stage: Node3D) -> bool:
	var roads := _pavement_plan(world)
	var paint := _paint_plan(world)
	var west_walk := _walk_surface_plan(world)
	var west_curb := _west_curb_plan(world)
	var exemplar := world.get_node_or_null("PhotographicSidewalk_0_-4") as MeshInstance3D
	if roads.is_empty() or paint.is_empty() or west_walk.is_empty() or west_curb.is_empty() or exemplar == null or exemplar.material_override == null:
		return false
	# Keep the existing physical geometry/road graph. This is a renderer
	# replacement only, and QA processes are never the playable Main launch.
	for item: Dictionary in roads["patches"]:
		(item["node"] as MeshInstance3D).mesh = item["render"]
	var owned_trim: Array = paint["patches"].duplicate()
	owned_trim.append(west_curb)
	for item: Dictionary in owned_trim:
		var batch := item["batch"] as MultiMesh
		var kept: Array[Transform3D] = item["kept"]
		batch.instance_count = 0
		batch.instance_count = kept.size()
		for i in range(kept.size()):
			batch.set_instance_transform(i,kept[i])
	(west_walk["original"] as MeshInstance3D).hide()
	_restore_walk_surrounds(stage,west_walk)
	var source := (roads["patches"][0]["node"] as MeshInstance3D).material_override
	var wet_gutter := (roads["patches"][1]["node"] as MeshInstance3D).material_override
	_layout(stage,source,exemplar.material_override,wet_gutter)
	print("QUAY_MARKING_OWNER_OK cut_m2=392 legacy_edges_split=2 legacy_dashes_removed=4 west_visual_curb_split=1 west_mouth_open_m=2.4 source_asphalt_joint_datum_m=0.008 construction_joints=2 inlaid_bands=6 band_width_m=0.10 band_lift_m=0 tactile_skin_m=0.002 curb_ramp_run_m=1.8 crossing_mouth_m=2.4 stop_bars=2 collision_changes=0")
	return true
