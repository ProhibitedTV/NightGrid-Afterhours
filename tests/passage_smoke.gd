extends SceneTree
## Live campaign geometry, streaming and two-voice routing. No acoustic claim.
const Row = preload("res://scripts/shop_row.gd")
const Plan = preload("res://scripts/world_plan.gd")
const Mix = preload("res://scripts/audio_mix.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(condition:bool,why:String) -> void:
	if not condition:
		push_error(why)
		failures += 1

func _run() -> void:
	root.get_node("GameSession").set("boot_menu_shown",true)
	var world = preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.game_menu.hide_for_game()
	await process_frame
	world.set_process(false)
	world.set_physics_process(false)
	var city = world.city_details
	city.set_process(false)
	var audio = world.world_audio
	var sites = audio.get_node("StreetDetailVoices")
	audio.set_process(false)
	sites.set_process(false)
	_check(sites.weather_clock == world.day_night and is_instance_valid(sites.weather_clock),"missing weather link")
	var space:PhysicsDirectSpaceState3D = city.get_world_3d().direct_space_state
	var checked := 0
	var shared_paving:ShaderMaterial
	var shared_metal:ShaderMaterial
	var shared_lining:ShaderMaterial
	for block in Row.LANES:
		var spec:Array = Row.LANES[block]
		var center := Vector3(block.x+.5,0,block.y+.5)*Plan.BLOCK_SIZE
		city.set_focus(center)
		await physics_frame
		await physics_frame
		var chunk:Node3D = city._loaded[block]
		var view := chunk.get_node_or_null(spec[0]) as MeshInstance3D
		_check(view!=null,"missing assembly "+spec[0])
		if view==null: continue
		var bounds := view.mesh.get_aabb()
		var left := -10.5+.5*float(Plan.lot_profile(block.x,block.y,0).width)
		var right := 10.5-.5*float(Plan.lot_profile(block.x,block.y,1).width)
		_check(absf(bounds.position.x-left)<.17 and absf(bounds.end.x-right)<.17,"wall anchors")
		_check(view.mesh.get_surface_count()<=13 and view.visibility_range_end==86.,"submission budget")
		var metal_count := 0
		var found_field := false
		var ceramics := false
		for i in view.mesh.get_surface_count():
			var mat := view.mesh.surface_get_material(i)
			if mat is StandardMaterial3D and mat.resource_name=="Tile":
				ceramics = mat.ao_enabled and mat.normal_enabled and mat.roughness_texture!=null
			if not mat is ShaderMaterial: continue
			if mat.shader == Row.Metalwork:
				metal_count += 1
				if shared_metal==null: shared_metal=mat
				_check(mat==shared_metal and mat.get_shader_parameter("paint")!=null,"metal reuse")
				_check((view.mesh.surface_get_format(i)&Mesh.ARRAY_FORMAT_COLOR)!=0,"lost AO attributes")
			if mat.shader == Row.Paving:
				if shared_paving==null: shared_paving=mat
				var field:Texture2D = mat.get_shader_parameter("field")
				found_field = field!=null and field.get_size()==Vector2(512,400) and mat==shared_paving
		_check(metal_count==1 and found_field,"missing receiver or metal split")
		_check(ceramics==(spec[0]=="Supper"),"case finish")
		var lining := view.get_node_or_null("Lining") as MeshInstance3D
		var flags := OS.get_cmdline_user_args()
		var fitted:bool = spec[0] in ["Supper","Matinee"] or (spec[0]=="Tide" and "--lining-quay" in flags)
		_check((lining != null) == (fitted and "--lining-reference" not in flags),"unexpected wall treatment")
		if lining:
			_check(lining.mesh.get_surface_count()==1 and lining.visibility_range_end==view.visibility_range_end,"lining draw budget")
			_check(lining.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"redundant shadow caster")
			var coat := lining.mesh.surface_get_material(0) as ShaderMaterial
			if shared_lining == null: shared_lining = coat
			_check(coat!=null and coat==shared_lining and coat.shader==Row.RenderCoat,"wall material reuse")
			if coat:
				for slot in ["mineral","arm","relief","prints"]:
					_check(coat.get_shader_parameter(slot) is Texture2D,"missing wall map "+slot)
			var data := lining.mesh.surface_get_arrays(0)
			var points:PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var baked:PackedColorArray = data[Mesh.ARRAY_COLOR]
			_check(points.size()==baked.size() and not points.is_empty(),"missing contact masks")
			_check(data[Mesh.ARRAY_TANGENT]!=null and data[Mesh.ARRAY_TANGENT].size()==points.size()*4,"missing wall tangents")
			var outside := 0
			var lit := false
			for v in points:
				var depth := v.x-left if v.x<0 else right-v.x
				if depth < .001 or depth > .045 or v.y<.15 or v.y>3.68 or absf(v.z)>14.85:
					outside += 1
				if spec[0]=="Tide" and v.x>0: outside += 1
			for sample in baked:
				if sample.g>.08: lit=true
			_check(outside==0 and lit,"lining clearance, maritime brick or fixture bake "+spec[0])
		var rig := chunk.get_node_or_null("MarketPendants") as MultiMeshInstance3D
		if spec[0] in ["Supper","Tide"]:
			_check(rig!=null and rig.multimesh.instance_count==2 and rig.get_child_count()==2,"missing stall fixtures")
			if rig:
				for light in rig.get_children():
					_check(light is SpotLight3D and not light.shadow_enabled and light.distance_fade_enabled and
						light.distance_fade_begin+light.distance_fade_length<=19.,"unbounded stall light")
		else:
			_check(rig==null,"orphan stall rig")
		_check(view.get_instance_shader_parameter("shelter")==spec[1] or DisplayServer.get_name()=="headless","roof mask")
		var bin := chunk.get_node("StreetPropCollision/AlleyDumpster")
		_check(bin.has_node("Reclaim") and bin.find_children("*","CollisionShape3D",false,false).size()==2,"lost bin collision")
		for x in [-.85,0.,.85]:
			for h in [.46,1.68]:
				var ray := PhysicsRayQueryParameters3D.create(center+Vector3(x,h,-14.),center+Vector3(x,h,5.),1)
				_check(space.intersect_ray(ray).is_empty(),"blocked lane "+spec[0])
		var roof:Vector4 = spec[1]
		var at := center+Vector3(0,.49,(roof.z+roof.w)*.5)
		var toward := -1. if roof.x < -1. else 1.
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at,at+Vector3(toward*4,0,0),1))
		_check(not hit.is_empty() and absf(hit.position.x-center.x) < absf(roof.x if toward<0 else roof.y)-.42,"missing edge support")
		world.day_night.set_weather("clear")
		sites.set_context(at,21. if block.y==2 else 12.,false,false,false)
		for i in 5: sites._process(.25)
		var count := 0
		for slot in sites._owners.size():
			var owner:int = sites._owners[slot]
			if owner<0: continue
			count += 1
			_check(sites._voices[slot].bus==Mix.PASSAGE and sites.SITES[owner].sound!="WATER","dry passage bus")
		_check(count==2 and sites._voices.size()==2,"two local sources")
		# Step beyond the corner of the condenser wall. The ray from the
		# sidewalk should hit masonry before it reaches the fan.
		sites.set_context(center+Vector3(-toward*5.,1.15,-16.6),12.,false,false,false)
		sites._update_sites()
		_check(sites._occluded>=1,"missing corner occlusion "+spec[0])
		var fan_found := false
		for slot in sites._selected.size():
			var owner:int = sites._selected[slot]
			if owner>=0 and sites.SITES[owner].sound=="VENT":
				fan_found = true
				_check(is_equal_approx(sites._targets[slot],sites.SITES[owner].db-15.),"fan occlusion gain")
		_check(fan_found,"no service fan")
		world.day_night.set_weather("rain")
		for item in sites.SITES:
			if item.get("rain",false) and item.at.distance_to(at)<15.:
				sites.set_context(item.at,12.,false,false,false)
				sites._update_sites()
				_check(sites.SITES.find(item) in sites._selected,"missing runoff")
				checked += 1
		sites.set_context(at,12.,true,false,false)
		for i in 5: sites._process(.25)
		_check(sites._owners==[-1,-1],"indoor cutoff")
		city.set_focus(Vector3(-201 if center.x>0 else 201,0,-201 if center.z>0 else 201))
		await process_frame
		await process_frame
		_check(not city._loaded.has(block),"stale assembly")
	_check(checked==4,"rain outlet count")
	for level in [1.,0.]:
		city.set_night_factor(level)
		_check(shared_paving!=null and is_equal_approx(shared_paving.get_shader_parameter("night"),level),"bake clock")
		if "--lining-reference" not in OS.get_cmdline_user_args():
			_check(shared_lining!=null and is_equal_approx(shared_lining.get_shader_parameter("night"),level),"wall clock")
	var library = preload("res://scripts/material_library.gd")
	var path:StandardMaterial3D = library.surface("GARDEN_PATH",Color("dbd8c9"))
	_check(path.detail_enabled and path.detail_albedo!=null and path.detail_normal!=null and path.ao_enabled,"missing garden aggregate or joints")
	print("PASSAGES rain=",checked," failures=",failures)
	if not await preload("res://tests/retire_fixture.gd").release(self, world):
		quit(1)
		return
	quit(int(failures>0))
