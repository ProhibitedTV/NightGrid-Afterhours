extends SceneTree
## Native stationary department review of the actual Chapter One world.
## Uses actual lift transfer, occupied-floor lighting, humanoids and HUD.
## Camera staging is QA-only, not a proof of traversable player routes.
const HQ=preload("res://scripts/synaxis_office.gd")
const SIZE=Vector2i(1920,1080)
const VIEWS=[
	[0,"ground-cubicle",Vector3(3.4,1.65,3.3),Vector3(4.05,1.0,1.93)],
	[-1,"basement",Vector3(0,1.65,-.5),Vector3(0,1.3,-7.7)],
	[1,"engineering-lab",Vector3(4.9,1.65,4.3),Vector3(4.9,1.35,7.65)],
	[2,"product-workstations",Vector3(-7.2,1.65,-.4),Vector3(0,1.1,-5.6)],
	[3,"quality-meeting",Vector3(6.95,1.65,4.65),Vector3(4.7,1.2,7.55)],
	[4,"operations",Vector3(-7.2,1.65,-.4),Vector3(0,1.1,-5.6)],
	[13,"executive",Vector3(0,1.65,-2.0),Vector3(0,1.2,-6.0)]
]
var failed:=false

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason:String) -> void:
	failed=true
	push_error("HQ_DEPARTMENT_REVIEW FAIL: "+reason)
	quit(1)

func _run() -> void:
	var out:=OS.get_environment("NIGHTGRID_HQ_CAPTURE_DIR")
	var revision:=OS.get_environment("NIGHTGRID_SOURCE_REVISION")
	var adapter:=RenderingServer.get_video_adapter_name()
	var regex:=RegEx.new()
	regex.compile("^[0-9a-f]{40}$")
	if DisplayServer.get_name()=="headless" or RenderingServer.get_current_rendering_method()!="forward_plus" or RenderingServer.get_current_rendering_driver_name()!="vulkan" or not adapter.contains("3060") or not "--synaxis-campus-preview" in OS.get_cmdline_user_args():
		_fail("Require native RTX 3060 Vulkan and save-isolated campus preview")
		return
	out=out.simplify_path()
	var checkout:=ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	if regex.search(revision)==null or not out.is_absolute_path() or out==checkout or out.begins_with(checkout+"/") or DirAccess.dir_exists_absolute(out) or DirAccess.make_dir_recursive_absolute(out)!=OK:
		_fail("Use exact source revision and fresh absolute output")
		return
	create_timer(900.0,true,false,true).timeout.connect(func()->void: _fail("Review timeout"))
	var session:=root.get_node("GameSession")
	session.set("boot_menu_shown",true)
	session.call("start_new_game")
	var world:Node3D=(load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(world)
	var office:Node3D=world.get("_opening_office")
	var actor:CharacterBody3D=world.get("player")
	var camera:Camera3D=world.get("camera")
	if office==null or not office.call("arrival_active") or world.call("save_availability")["allowed"]:
		_fail("Missing real opening or review save isolation")
		return
	if actor==null or camera==null or root.get_texture().get_size()!=Vector2(SIZE):
		_fail("Require actual player, camera and 1920x1080 framebuffer")
		return
	world.set_process(false)
	world.set_physics_process(false)
	actor.set_physics_process(false)
	office.call("finish_arrival",actor,camera)
	world.get("day_night").set("paused",true)
	camera.make_current()
	var records:Array=[]
	for row:Array in VIEWS:
		var level:int=row[0]
		var floor_now:int=office.get("_active_floor")
		if floor_now!=level:
			actor.global_position=office.to_global(Vector3(-.9 if level>floor_now else .9,floor_now*3.65+1.15,5))
			if not office.call("try_lift_to",actor,level,-2):
				_fail("Actual elevator refused authored floor "+str(level))
				return
			for tick in 360:
				if not office.call("lift_active"):
					break
				office.call("tick_lift",1.0/30.0,actor)
				await process_frame
				if failed:
					return
			if office.call("lift_active") or int(office.get("_active_floor"))!=level:
				_fail("Actual lift transfer failed")
				return
		var at:Vector3=row[2]+Vector3.UP*level*3.65
		var target:Vector3=row[3]+Vector3.UP*level*3.65
		camera.global_position=office.to_global(at)
		camera.look_at(office.to_global(target))
		if not camera.global_position.is_equal_approx(office.to_global(at)) or not camera.is_current():
			_fail("Review camera datum changed")
			return
		office.call("update_prompt",int(office.call("objective_stage",0)),actor.global_position,false,Vector3.FORWARD)
		for frame in 90:
			await RenderingServer.frame_post_draw
			if failed:
				return
		var samples:Array[float]=[]
		var last:=Time.get_ticks_usec()
		for frame in 180:
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			samples.append(float(now-last)/1000.0)
			last=now
			if failed:
				return
		samples.sort()
		var img:=root.get_texture().get_image()
		var name:String=str(row[1])+".png"
		var file:=out.path_join(name)
		if img.get_size()!=SIZE or img.save_png(file)!=OK:
			_fail("Cannot save native framebuffer")
			return
		records.append({"floor":level,"file":name,"sha256":FileAccess.get_sha256(file),"camera_local":[at.x,at.y,at.z],"target_local":[target.x,target.y,target.z],"frames":samples.size(),"wall_frame_ms_p50":samples[89],"wall_frame_ms_p95":samples[170],"wall_frame_ms_max":samples[-1],"samples_ms_sorted":samples})
	var report:=FileAccess.open(out.path_join("review.json"),FileAccess.WRITE)
	if report==null:
		_fail("Cannot write review manifest")
		return
	report.store_string(JSON.stringify({"revision":revision,"adapter":adapter,"driver":"vulkan","renderer":"forward_plus","engine":Engine.get_version_info().string,"resolution":[1920,1080],"mode":"stationary native actual world; world movement processing disabled; not representative full gameplay benchmark","baked_review":office.get_meta("baked_campus_review_sha256",""),"views":records},"\t"))
	report.close()
	print("HQ_DEPARTMENT_REVIEW PASS: ",records.size()," native views")
	quit(0)
