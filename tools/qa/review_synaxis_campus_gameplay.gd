extends SceneTree
## Exercise the actual game world under the explicit campus preview flag.
const HQ = preload("res://scripts/synaxis_office.gd")
const Review = preload("res://scripts/synaxis_campus_review.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _fail(message: String) -> void:
	push_error("CAMPUS_GAMEPLAY FAIL: "+message)
	quit(1)

func _verify() -> void:
	if not "--synaxis-campus-preview" in OS.get_cmdline_user_args():
		_fail("Explicit preview flag required")
		return
	var session := root.get_node("GameSession")
	session.set("boot_menu_shown",true)
	session.call("start_new_game")
	var world := (load("res://scenes/main.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(world)
	if not session.get("campus_preview_active"):
		_fail("Preview save isolation not active")
		return
	var office := world.get("_opening_office") as Node3D
	if office==null or office.get_node_or_null("RetainedCampusReview")==null or not office.call("arrival_active"):
		_fail("Actual opening did not start with installed campus")
		return
	var actor := world.get("player") as CharacterBody3D
	var camera := world.get("camera") as Camera3D
	world.set_process(false)
	world.set_physics_process(false)
	actor.set_physics_process(false)
	office.call("finish_arrival",actor,camera)
	var at := office.to_global(Review.breakroom_point(HQ.BREAKROOM_POINT))
	if not office.call("breakroom_reachable",at) or office.call("needs_recovery",at) or office.call("acoustic_room",at)!="SYNAXIS_FACILITIES":
		_fail("Relocated encounter is not integrated in playable world")
		return
	if world.call("save_availability")["allowed"] or not (session.call("read_snapshot") as Dictionary).is_empty() or session.call("prepare_load") or session.call("save_snapshot",{}):
		_fail("Preview leaked into canonical save flow")
		return
	if not world.get("flora").get("synaxis_campus_preview"):
		_fail("Campus landscaping relocation was not configured")
		return
	var lights := office.get_node("RetainedCampusReview/CampusLighting")
	var fixtures := lights.get_node("Diffuser") as MultiMeshInstance3D
	var baked := "--synaxis-campus-baked" in OS.get_cmdline_user_args()
	if baked:
		var envelope := office.get_node_or_null("GroundEnvelope") as Node3D
		if fixtures!=null or office.has_node("BreakroomArt/AuthoredRoom") or envelope==null or not office.has_meta("baked_campus_review_sha256") or not Review.Baked._valid_root(envelope):
			_fail("Baked receiver hierarchy or duplicate visuals")
			return
	elif fixtures==null or fixtures.multimesh.instance_count!=15:
		_fail("Annex fixture inventory")
		return
	var direct := lights.find_children("*","SpotLight3D",false,false)
	if direct.size()!=17:
		_fail("Annex direct light budget")
		return
	for light: SpotLight3D in direct:
		if not light.visible or light.shadow_enabled or light.light_bake_mode!=Light3D.BAKE_DISABLED or not is_equal_approx(light.spot_range,4.4):
			_fail("Annex light ownership/budget: "+str(light.get_path())+" visible="+str(light.visible)+" shadow="+str(light.shadow_enabled)+" bake="+str(light.light_bake_mode)+" range="+str(light.spot_range))
			return
	office.call("_select_floor",1)
	for light: SpotLight3D in direct:
		if light.visible:
			_fail("Annex lights active on unrelated floor")
			return
	office.call("_select_floor",0)
	await physics_frame
	await physics_frame
	var query := PhysicsShapeQueryParameters3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius=.45
	capsule.height=1.9
	query.shape=capsule
	query.exclude=[actor.get_rid()]
	var space := office.get_world_3d().direct_space_state
	# Keep the established signal mast at HQ-local (30,24.38). The east
	# sidewalk is 2.45 m wide; the inside lane at x=29.25 clears both
	# the annex wall and the 0.44 m signal footing at full capsule size.
	for leg in [[Vector3(9.35,1,-9.75),Vector3(29.25,1,-9.75)],[Vector3(29.25,1,-9.75),Vector3(29.25,1,24.2)],[Vector3(29.25,1,24.2),Vector3(15.5,1,24.2)]]:
		var a := office.to_global(leg[0])
		var b := office.to_global(leg[1])
		var steps := maxi(1,ceili(a.distance_to(b)/.25))
		for i in range(steps+1):
			query.transform=Transform3D(Basis.IDENTITY,a.lerp(b,float(i)/float(steps)))
			var hits := space.intersect_shape(query,8)
			if not hits.is_empty():
				var names: PackedStringArray = []
				for hit in hits:
					var node := hit.get("collider") as Node
					if node!=null:
						names.append(str(node.get_path()))
				_fail("Live world exterior obstruction "+str(query.transform.origin)+" "+str(names))
				return
	print("CAMPUS_GAMEPLAY PASS: actual arrival, relocated encounter, acoustic zone, save isolation and exterior clearance")
	quit(0)
