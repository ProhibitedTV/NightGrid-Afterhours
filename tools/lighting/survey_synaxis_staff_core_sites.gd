extends SceneTree
## Survey actual runtime furniture and lift collision before reserving an
## enclosed stair annex. No geometry changes, no claim of city clearance.
const Office=preload("res://scripts/synaxis_office.gd")
const Core=preload("res://scripts/synaxis_connected_staff_core.gd")
const Deck=preload("res://scripts/synaxis_workfloor.gd")
const SITES={
	"rear_center":{"approach":AABB(Vector3(-.9,.05,5.85),Vector3(1.8,2.15,3.90)),"portal":Vector3(0,0,10),"rotation":0.0},
	"west_cross_aisle":{"approach":AABB(Vector3(-8.25,.05,-3.65),Vector3(1.65,2.15,2.0)),"portal":Vector3(-8.5,0,-2.65),"rotation":-PI*.5},
	"east_cross_aisle":{"approach":AABB(Vector3(6.60,.05,-3.65),Vector3(1.65,2.15,2.0)),"portal":Vector3(8.5,0,-2.65),"rotation":PI*.5},
	"north_center":{"approach":AABB(Vector3(-.9,.05,-9.75),Vector3(1.8,2.15,2.65)),"portal":Vector3(0,0,-10),"rotation":PI}
}

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason:String) -> void:
	push_error("STAFF_SITE_SURVEY FAIL: "+reason)
	quit(1)

func _run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or FileAccess.file_exists(args[0]):
		_fail("Provide fresh absolute survey JSON output")
		return
	var out:=args[0].simplify_path()
	var checkout:=ProjectSettings.globalize_path("res://").simplify_path().trim_suffix("/")
	if out==checkout or out.begins_with(checkout+"/"):
		_fail("Survey output must be outside checkout")
		return
	var office:=Office.new()
	root.add_child(office)
	# Production creates occupied department content lazily at prologue start.
	# Use the same builder without altering mission progression in this survey.
	office.call("_ensure_workfloors")
	var floors: Array=office.get("_workfloors")
	if floors.size()!=Deck.FLOOR_COUNT:
		_fail("Actual authored workfloor inventory changed")
		return
	var results: Dictionary={}
	for key:String in SITES:
		var site:Dictionary=SITES[key]
		var rows:Array=[]
		var clear:=true
		for floor:Node3D in floors:
			var blocked:Array[String]=[]
			var unclassified:Array[String]=[]
			var count:=0
			var direct_count:=0
			var disabled_count:=0
			var stats:Dictionary=floor.call("get_floor_stats")
			var expected:int=int(stats.get("colliders",0))
			for child in floor.find_children("*","CollisionShape3D",true,false):
				var collider:=child as CollisionShape3D
				if not collider.get_parent() is StaticBody3D:
					continue
				if collider.get_parent().get_parent()==floor:
					direct_count+=1
				if collider.disabled:
					disabled_count+=1
					continue
				count+=1
				var id:=str(floor.get_path_to(collider))
				if not collider.shape is BoxShape3D:
					unclassified.append(id)
					continue
				var shape:=collider.shape as BoxShape3D
				var pose:=floor.global_transform.affine_inverse()*collider.global_transform
				var local_bounds:=pose*AABB(-shape.size*.5,shape.size)
				if local_bounds.intersects(site["approach"]):
					blocked.append(id)
			# Each bench row has one continuous collider, not 28 individual desks.
			# Match the real builder's direct-collider accounting and separately
			# inventory the nested services, lift and lab bodies.
			if int(stats.get("desks",0))!=28 or expected<6 or direct_count!=expected or count<expected or not floor.has_node("LiftFrontage"):
				_fail("Incomplete collision survey floor %d: direct=%d authored=%d enabled=%d disabled=%d"%[int(floor.get("level")),direct_count,expected,count,disabled_count])
				return
			blocked.sort()
			unclassified.sort()
			if not blocked.is_empty() or not unclassified.is_empty():
				clear=false
			rows.append({"floor":int(floor.get("level")),"static_shapes":count,"authored_direct_shapes":expected,"disabled_shapes":disabled_count,"blocking":blocked,"unclassified_shapes":unclassified})
		var portal:Vector3=site["portal"]
		var orientation:float=site["rotation"]
		var offset:=Basis(Vector3.UP,orientation)*Vector3(1.95,0,Core.FOOTPRINT.position.y)
		var origin:=portal-offset
		results[key]={"approach_clear_of_classified_static_collision":clear,"portal_center_m":[portal.x,portal.y,portal.z],"core_origin_m":[origin.x,origin.y,origin.z],"yaw_rad":orientation,"floors":rows}
	if bool(results["rear_center"]["approach_clear_of_classified_static_collision"]):
		_fail("Rear centre must not be assumed clear through the actual lift core")
		return
	var report:Dictionary={"status":"survey-only","scope":"authored employee floor static collisions; exterior facade, city, moving actors, fire doors and gameplay recovery not approved","source_hashes":{"office":FileAccess.get_sha256("res://scripts/synaxis_office.gd"),"workfloor":FileAccess.get_sha256("res://scripts/synaxis_workfloor.gd"),"core":FileAccess.get_sha256("res://scripts/synaxis_connected_staff_core.gd")},"sites":results}
	var file:=FileAccess.open(out,FileAccess.WRITE)
	if file==null:
		_fail("Cannot write site survey")
		return
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	office.free()
	print("STAFF_SITE_SURVEY PASS: four real department approaches, no structural activation")
	quit(0)
