extends SceneTree
## Structural regression for #31. Audits actual visible hatch triangles, not
## just component counts; Windows camera orbit is still required for art QA.
func _initialize() -> void:
	call_deferred("_verify")

func _fail(message: String) -> void:
	push_error("KESTREL_REAR_CLOSURE_SMOKE: " + message)
	quit(1)

func _verify_hatch(hero: Node3D) -> bool:
	var view := hero.get_node("KestrelMonocoque") as MeshInstance3D
	var mesh := view.mesh as ArrayMesh
	if mesh != hero.Stock.get_meta(hero.Cars.S6).body:
		_fail("Original slot is missing the production fleet body")
		return false
	# The utility model has a continuous painted shell rather than a
	# separate hatch. Trace through the tail and the roof over the load bay.
	var faces := mesh.get_faces()
	for x: float in [-.45,0,.45]:
		for ray in [[Vector3(x,-.19,2.8),Vector3(x,-.19,1.8)], [Vector3(x,1.4,1.1),Vector3(x,.1,1.1)]]:
			var hit := false
			for i in range(0,faces.size(),3):
				if Geometry3D.segment_intersects_triangle(ray[0],ray[1],faces[i],faces[i+1],faces[i+2]) != null:
					hit = true
					break
			if not hit:
				_fail("Open cargo compartment at "+str(ray))
				return false
	hero.call("update_motion", -4.0, 0.0, true, false, false, 0.0)
	if not hero._reversing or not hero._brake_active:
		_fail("Reverse and braking state missing")
		return false
	hero.call("update_motion", 0.0, 0.0, false, false, false, 0.0)
	if hero._reversing or hero._brake_active:
		_fail("Stopped S6 kept active optics")
		return false
	return true

func _verify() -> void:
	var scene := load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		_fail("No playable game scene")
		return
	var world := scene.instantiate() as Node3D
	root.add_child(world)
	await process_frame
	var fleet: Array = world.get("cars")
	if fleet.is_empty():
		_fail("No drivable Kestrel fleet")
		return
	var car: CharacterBody3D = fleet[0]
	var hero := car.get_node_or_null("KestrelS6HeroVisual") as Node3D
	if hero == null or not _verify_hatch(hero):
		return
	var stats: Dictionary = hero.call("get_visual_stats")
	if int(stats["body_panels"]) < 2 or int(stats["hero_components"]) > 220:
		_fail("Rear deck was omitted or component budget exceeded: " + str(stats))
		return
	var before: Dictionary = world.call("_capture_snapshot")
	world.call("_apply_snapshot", before)
	if car.get_node_or_null("KestrelS6HeroVisual/KestrelMonocoque") == null:
		_fail("Car lost closed hatch after save restore")
		return
	var police: CharacterBody3D = world.call("_create_car",
		Vector3(25.0, 1.0, 20.0), Color("78939d"), true)
	var pursuit := police.get_node_or_null("KestrelS6HeroVisual") as Node3D
	if pursuit == null or not _verify_hatch(pursuit):
		return
	police.queue_free()
	print("KESTREL_REAR_CLOSURE_SMOKE PASS: closed fleet tail, roof, brake and reverse states, saves and police variant")
	await preload("res://tests/retire_fixture.gd").finish(self, world)
