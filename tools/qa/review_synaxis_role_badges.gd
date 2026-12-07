extends SceneTree
## Explicit native review only. GPU mesh snapshots are never a gameplay cost.
const Office=preload("res://scripts/synaxis_office.gd")
const Staff=preload("res://scripts/synaxis_staff.gd")
const Fit=preload("res://tools/qa/synaxis_badge_fit.gd")
const PHASES=[0.0,.25,.5,.75]
# Exact source hashes from the retained, verified four-rig motion survey.
const MODEL_PINS={
	"eli":"66a6ba7cd8cadbfc281370397da8cad9c60c9aa78200f07e2071f3fb871dd9f7",
	"mika":"9c647f4b320e3f553198e8557834196f3a30fde1c57fa43d581391d6d55cfe4e",
	"reception":"dfea7a339a2e1392b14da177b5f019606a09415944b3e8b4912461222af20df6",
	"security":"95892b7fc792b65d7ae4d3b167ae99ad6dda20cd8d5c801ea0d42b7fd9d6aa0d"
}
func _initialize()->void:
	call_deferred("_review")
func _fail(reason:String)->void:
	push_error("SYNAXIS_BADGE_REVIEW FAIL: "+reason)
	quit(1)
func _frame(skeleton:Skeleton3D,index:int)->Transform3D:
	var t:=skeleton.global_transform*skeleton.get_bone_global_pose(index)
	return Transform3D(t.basis.orthonormalized(),t.origin)
func _garment(material:Material)->bool:
	if material==null:
		return false
	var label:=material.resource_name.to_lower()
	return "jacket" in label or "shirt" in label or "blazer" in label
func _triangles(rig:Node3D,skeleton:Skeleton3D,frame:Transform3D)->Array[Dictionary]:
	var result:Array[Dictionary]=[]
	for node in rig.find_children("*","MeshInstance3D",true,false):
		var instance:=node as MeshInstance3D
		if instance.skin==null or instance.get_node_or_null(instance.skeleton)!=skeleton or not instance.mesh is ArrayMesh:
			continue
		var baked:=instance.bake_mesh_from_current_skeleton_pose()
		if baked==null or baked.get_surface_count()!=instance.mesh.get_surface_count():
			return []
		var to_frame:=frame.affine_inverse()*instance.global_transform
		for surface in baked.get_surface_count():
			if baked.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES:
				continue
			var arrays:=baked.surface_get_arrays(surface)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
			var count:=indices.size() if not indices.is_empty() else vertices.size()
			var garment:=_garment(instance.mesh.surface_get_material(surface))
			for i in range(0,count-2,3):
				var a:=to_frame*vertices[indices[i] if not indices.is_empty() else i]
				var b:=to_frame*vertices[indices[i+1] if not indices.is_empty() else i+1]
				var c:=to_frame*vertices[indices[i+2] if not indices.is_empty() else i+2]
				if not a.is_finite() or not b.is_finite() or not c.is_finite():
					return []
				if maxf(a.x,maxf(b.x,c.x))<.05 or minf(a.x,minf(b.x,c.x))>.18 or maxf(a.y,maxf(b.y,c.y))<-.02 or minf(a.y,minf(b.y,c.y))>.14:
					continue
				result.append({"a":a,"b":b,"c":c,"garment":garment})
	return result
func _mount(skeleton:Skeleton3D,index:int,center:Vector2,back:float,texture:Texture2D)->BoneAttachment3D:
	var attachment:=BoneAttachment3D.new()
	attachment.name="RoleBadgeReviewSocket"
	attachment.bone_name=skeleton.get_bone_name(index)
	skeleton.add_child(attachment)
	var frame:=_frame(skeleton,index)
	attachment.global_transform=frame
	# BoneAttachment owns the bone pose; badge local transform is independent.
	var card:=MeshInstance3D.new()
	card.name="RoleBadgeCard"
	var box:=BoxMesh.new()
	box.size=Vector3(Fit.SIZE.x,Fit.SIZE.y,.002)
	card.mesh=box
	var backing:=StandardMaterial3D.new()
	backing.albedo_color=Color("d3d5d2")
	backing.roughness=.76
	card.material_override=backing
	card.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	attachment.add_child(card)
	card.global_transform=frame*Transform3D(Basis.IDENTITY,Vector3(center.x,center.y,back+.001))
	var face:=MeshInstance3D.new()
	face.name="RoleBadgePrint"
	var quad:=QuadMesh.new()
	quad.size=Fit.SIZE
	face.mesh=quad
	var print_material:=StandardMaterial3D.new()
	print_material.albedo_texture=texture
	print_material.roughness=.76
	face.material_override=print_material
	face.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
	card.add_child(face)
	face.position.z=.0011
	return attachment
func _review()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus":
		_fail("Require native Forward+ and one fresh external evidence directory")
		return
	var out:=args[0].simplify_path()
	if not out.is_absolute_path() or out.begins_with(ProjectSettings.globalize_path("res://").simplify_path()) or DirAccess.dir_exists_absolute(out) or DirAccess.make_dir_recursive_absolute(out)!=OK:
		_fail("Require fresh external evidence directory")
		return
	var office:=Office.new()
	office.position=Office.ORIGIN
	root.add_child(office)
	office.begin_prologue()
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	camera.fov=43
	await process_frame
	var staff:Dictionary=office.get("_staff")
	var report:Dictionary={}
	for id in Staff.STAFF_MODELS:
		var model_path:=Staff.pilot_model_path(id)
		var digest:=FileAccess.get_sha256(model_path)
		if digest!=MODEL_PINS.get(id,""):
			_fail("Model changed since retained motion survey "+id)
			return
		var actor:=staff.get(id) as Node3D
		if actor==null or not actor.call("imported_staff_ready"):
			_fail("Missing exact imported staff "+id)
			return
		office.call("_select_floor",office.call("staff_floor",id))
		var rig:=actor.get_node("ImportedStaffVisual") as Node3D
		rig.set_process(false)
		var skeletons:=rig.find_children("*","Skeleton3D",true,false)
		var players:=rig.find_children("*","AnimationPlayer",true,false)
		if skeletons.size()!=1 or players.size()!=1:
			_fail("Ambiguous rig "+id)
			return
		var skeleton:=skeletons[0] as Skeleton3D
		var player:=players[0] as AnimationPlayer
		var index:=skeleton.find_bone("Spine2")
		if index<0:
			_fail("Measured spine socket missing "+id)
			return
		var candidates:=Fit.candidates()
		var samples:Array=[]
		for center in candidates:
			samples.append([])
		for clip in ["Idle","Walk"]:
			var animation:=player.get_animation(clip)
			if animation==null:
				_fail("Required animation missing "+id)
				return
			player.play(clip,0.0)
			for phase in PHASES:
				player.seek(animation.length*float(phase),true)
				skeleton.force_update_all_bone_transforms()
				var frame:=_frame(skeleton,index)
				camera.global_position=frame.origin+frame.basis.z*1.4+Vector3.UP*.14
				camera.look_at(frame.origin)
				await RenderingServer.frame_post_draw
				var triangles:=_triangles(rig,skeleton,frame)
				if triangles.is_empty():
					_fail("No usable animated surface triangles "+id)
					return
				for j in candidates.size():
					var hits:Array=[]
					for point in Fit.points(candidates[j]):
						hits.append(Fit.depth_at(point,triangles))
					samples[j].append(hits)
		var best:Dictionary={}
		var selected:=Vector2.ZERO
		for j in candidates.size():
			var fit:=Fit.fit(samples[j])
			if not fit.is_empty() and (best.is_empty() or fit["max_gap"]<best["max_gap"]):
				best=fit
				selected=candidates[j]
		var texture:Texture2D=Staff.ROLE_BADGES[id]
		var row:Dictionary={"model":model_path,"sha256":digest,"texture":texture.resource_path,"bone":"Spine2","sampled_candidates":candidates.size(),"status":"blocked-no-clearance-fit" if best.is_empty() else "mounted-review-only","fit":best}
		if not best.is_empty():
			row["center_m"]=[selected.x,selected.y]
			player.play("Idle",0.0)
			player.seek(0.0,true)
			skeleton.force_update_all_bone_transforms()
			await RenderingServer.frame_post_draw
			var mounted:=_mount(skeleton,index,selected,float(best["back_z"]),texture)
			for clip in ["Idle","Walk"]:
				player.play(clip,0.0)
				for phase in PHASES:
					player.seek(player.get_animation(clip).length*float(phase),true)
					skeleton.force_update_all_bone_transforms()
					var frame:=_frame(skeleton,index)
					camera.global_position=frame.origin+frame.basis.z*1.4+Vector3.UP*.14
					camera.look_at(frame.origin)
					await RenderingServer.frame_post_draw
					var card:=mounted.get_node("RoleBadgeCard") as Node3D
					var relative:=frame.affine_inverse()*card.global_transform
					if relative.origin.distance_to(Vector3(selected.x,selected.y,float(best["back_z"])+.001))>.003 or not relative.basis.is_equal_approx(Basis.IDENTITY):
						_fail("Bone attachment drift or scale "+id)
						return
					if root.get_texture().get_image().save_png(out.path_join(id+"-"+clip.to_lower()+"-"+str(phase)+".png"))!=OK:
						_fail("Could not retain native screenshot")
						return
			mounted.free()
		report[id]=row
		player.play("Idle",0.0)
		rig.set_process(true)
	var f:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	if f==null:
		_fail("Unable to write report")
		return
	f.store_string(JSON.stringify({"schema":1,"promotion_approved":false,"adapter":RenderingServer.get_video_adapter_name(),"actors":report},"\t"))
	f.close()
	office.finish_prologue()
	office.queue_free()
	camera.queue_free()
	await process_frame
	print("SYNAXIS_BADGE_REVIEW PASS: four measured rigs; review only, blocked fits remain unmounted")
	quit(0)
