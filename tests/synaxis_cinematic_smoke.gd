extends SceneTree
const Office = preload("res://scripts/synaxis_office.gd")
const Arrival = preload("res://scripts/synaxis_arrival.gd")
const Exec = preload("res://scripts/synaxis_executive_floor.gd")

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	if not _verify_gait() or not _verify_gate_clock():
		return
	var arrival := Arrival.new()
	var surveillance_count := 0
	for shot in Arrival.SHOTS:
		var sample := arrival.sample()
		if sample["surveillance"]:
			surveillance_count += 1
			if sample["fov"] <= 60.0 or not sample["gate_open"] or shot.has("camera_end") or shot.has("look_end"):
				_fail("Surveillance insert must be fixed, wide and cover ingress")
				return
		elif sample["fov"] != 60.0:
			_fail("Conventional arrival lens must remain unchanged")
			return
		arrival.advance(float(shot["duration"]))
	if surveillance_count != 1 or not arrival.sample().is_empty():
		_fail("Arrival must have one surveillance insert and terminate normally")
		return
	# The establishing lens retains independent easing; only the final
	# desk shot fades.
	var easing := Arrival.new()
	easing.advance(float(Arrival.SHOTS[0]["duration"]) * .25)
	var first_quarter := easing.sample()
	var start: Vector3 = Arrival.SHOTS[0]["camera"]
	var end: Vector3 = Arrival.SHOTS[0]["camera_end"]
	if start.z>-17.0 or end.z>-16.0 or start.y<3.2 or end.y<3.0:
		_fail("Establish the headquarters frontage rather than starting inside the entrance portal")
		return
	if not (first_quarter["camera"] as Vector3).is_equal_approx(start.lerp(end, .15625)) or first_quarter["handoff"] != 0.0:
		_fail("Establishing dolly easing or premature fade")
		return
	var finish := Arrival.new()
	for i in range(Arrival.SHOTS.size()-1):
		finish.advance(float(Arrival.SHOTS[i]["duration"]))
	finish.advance(float(Arrival.SHOTS[-1]["duration"])-Arrival.HANDOFF_FADE_SECONDS*.5)
	var final_shot := finish.sample()
	if absf(float(final_shot["handoff"])-.5)>.001 or final_shot["motion"] != Vector3.ZERO:
		_fail("Final desk fade must occur while actor is stationary")
		return
	var office := Office.new()
	office.position = Office.ORIGIN
	root.add_child(office)
	if not _verify_roof(office):
		return
	office.begin_prologue()
	# The closed gate is two actual leaves, not a mesh visibility toggle.
	var left := office.get_node("SecurityGate/LeftLeaf") as Node3D
	var right := office.get_node("SecurityGate/RightLeaf") as Node3D
	var gate_collider := office.get_node("SecurityGateCollision").get_child(0) as CollisionShape3D
	for pivot in [left,right]:
		var body := pivot.get_node("LeafBody") as MeshInstance3D
		if not pivot.visible or not is_equal_approx((body.mesh as BoxMesh).size.x,1.29) or not is_equal_approx(absf(body.position.x),.65):
			_fail("Gate leaf body must preserve split doorway width")
			return
		var glass := body.material_override as StandardMaterial3D
		var prefix := "gateleft" if pivot==left else "gateright"
		var frame := pivot.get_node_or_null(prefix+"_steel_box") as MultiMeshInstance3D
		if glass==null or glass.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA or glass.albedo_color.a>.35 or (body.mesh as BoxMesh).size.z>.04 or frame==null or frame.multimesh.instance_count!=5:
			_fail("Gate must use a real transparent pane with five structural frame members")
			return
		if pivot.get_node_or_null(prefix+"_glass_box")!=null or pivot.get_node_or_null(prefix+"_black_box")!=null:
			_fail("Opaque faux window overlays must not obscure gate glazing")
			return
	var readers := office.get_children()
	var indicators: Array[MeshInstance3D] = []
	for part in readers:
		var view := part as MeshInstance3D
		if view != null and view.material_override == office.get("_badge_reader_material"):
			indicators.append(view)
			var dimensions := (view.mesh as BoxMesh).size
			if dimensions.z > .015 or dimensions.y > .005 or view.position.y < 1.19:
				_fail("Badge status must be a small physical window on terminal face")
				return
	if indicators.size() != 2:
		_fail("Exactly two reader indicator windows must share access state")
		return
	office.call("_set_gate_open",true,true)
	if (indicators[0].material_override as StandardMaterial3D).emission != Office.BADGE_GRANTED:
		_fail("Reader status must reflect authorization")
		return
	await create_timer(Office.GATE_TRAVEL_SECONDS + .12).timeout
	if not is_equal_approx(left.position.x,-Office.GATE_TRAVEL) or not is_equal_approx(right.position.x,Office.GATE_TRAVEL) or not gate_collider.disabled:
		_fail("Gate must retract into both pockets and release collision")
		return
	office.call("_set_gate_open",false,true)
	if (indicators[0].material_override as StandardMaterial3D).emission != Office.BADGE_LOCKED:
		_fail("Reader status must return to locked")
		return
	# Simulate an interrupted arrival/skip while closing.
	office.call("_set_gate_open",false)
	await physics_frame
	await process_frame
	if not is_zero_approx(left.position.x) or not is_zero_approx(right.position.x) or gate_collider.disabled:
		_fail("Gate interruption must restore closed position and collision")
		return
	# Public-side visitor program is spatially distinct from offboarding.
	var counter := office.get_node_or_null("PublicSecurityCounterCollision") as StaticBody3D
	var bench := office.get_node_or_null("PublicVisitorBenchCollision") as StaticBody3D
	if counter==null or bench==null:
		_fail("Public reception and waiting furniture must be collision-backed")
		return
	for fixture in [counter,bench]:
		var box := fixture.get_child(0) as CollisionShape3D
		var dimensions := (box.shape as BoxShape3D).size
		if absf(fixture.position.x)-dimensions.x*.5 < 1.3 or fixture.position.z-dimensions.z*.5 < -10.0 or fixture.position.z+dimensions.z*.5 > -7.65:
			_fail("Public furniture must stay out of employee lane and within vestibule")
			return
	for id in ["PublicSecuritySign","PublicVisitorDirectory","PublicVisitorWaiting","PublicEmployeeDirectory","PublicFloorDirectory","SecureCirculationDirectory"]:
		var sign := office.get_node_or_null(id) as Node3D
		if sign==null or sign.get_node_or_null("Inscription")==null:
			_fail("Missing physically mounted directory: "+id)
			return
	office.call("_select_floor",Exec.FLOOR)
	if not Exec.blocks_staff_sight(Vector2(4,-1.5),Vector2(4,.5)) or Exec.blocks_staff_sight(Vector2(0,-1.5),Vector2(0,.5)):
		_fail("Executive wall blocks attention while doorway stays open")
		return
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.fov = 68.0
	await physics_frame
	var glazing := office.find_children("ExecutiveGlazing*", "Node3D", true, false)
	if glazing.size() != Exec.WALL_EDGES.size():
		_fail("Each executive partition must have the dimensioned glazing assembly")
		return
	var space := office.get_world_3d().direct_space_state
	for x in [0.0,4.0]:
		var from := office.to_global(Vector3(x,Exec.BASE+1.15,.3))
		var to := office.to_global(Vector3(x,Exec.BASE+1.15,-1.4))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from,to))
		if hit.is_empty() != is_zero_approx(x):
			_fail("Partition fit-out must preserve collision at glazing and clearance at the main opening")
			return
	var story_staff: Dictionary=office.get("_staff")
	var dev:Node3D=story_staff["dev"]
	dev.call("attend",dev.global_position+Vector3.FORWARD,true)
	office.update_staff_attention(2,Vector3.INF)
	if dev.call("get_staff_state")["attention"]:
		_fail("Invalid target must clear previously held attention")
		return
	office.dialogue_camera(camera,2,0)
	var first := camera.global_position
	var ceo: Node3D = office.get("_ceo")
	var hr: Node3D = office.get("_hr")
	if camera.fov>=68.0 or not ceo.call("get_staff_state")["attention"] or office.get("_intro_canvas").visible:
		_fail("Opening shot or HUD state")
		return
	paused = true
	await create_timer(.8,true).timeout
	if absf(camera.fov-58.0)>.1:
		_fail("Lens transition must run while menu pauses world")
		return
	office.dialogue_camera(camera,2,1)
	if camera.global_position.distance_to(first)<.5 or ceo.call("get_staff_state")["attention"]:
		_fail("Assistant cut or founder reaction")
		return
	office.dialogue_camera(camera,2,2)
	var decision := camera.global_position
	office.dialogue_camera(camera,3,2)
	if camera.global_position.distance_to(decision)>.01 or camera.fov>=53.0:
		_fail("Reporting outcome should remain in the room")
		return
	office.dialogue_camera(camera,4,2)
	if not hr.call("get_staff_state")["attention"] or ceo.call("get_staff_state")["attention"]:
		_fail("Offboarding attention")
		return
	office.end_dialogue()
	if camera.fov!=68.0 or not office.get("_intro_canvas").visible or hr.call("get_staff_state")["attention"]:
		_fail("Gameplay lens, HUD and actor restoration")
		return
	paused=false
	office.queue_free()
	camera.queue_free()
	await process_frame
	print("SYNAXIS_CINEMATIC PASS: distinct coverage, paused lens, reactions and cleanup")
	quit(0)

func _verify_gait() -> bool:
	var previous_speed := 0.0
	var previous_direction := Vector3.ZERO
	for i in Arrival.SHOTS.size():
		var shot: Dictionary = Arrival.SHOTS[i]
		var displacement: Vector3 = shot["to"] - shot["from"]
		var duration := float(shot["duration"])
		var distance := displacement.length()
		var begin := Arrival.walk_sample(i, 0.0)
		var end := Arrival.walk_sample(i, 1.0)
		var direction := displacement.normalized()
		if not (previous_direction * previous_speed).is_equal_approx(direction * begin.y):
			_fail("Velocity discontinuity at arrival cut %d" % i)
			return false
		if absf(begin.x) > .0001 or absf(end.x - (1.0 if distance > 0.0 else 0.0)) > .0001:
			_fail("Arrival must preserve exact segment endpoints")
			return false
		var last := begin.x
		for j in range(1, 100):
			var t := float(j) / 100.0
			var gait := Arrival.walk_sample(i, t)
			var a := Arrival.walk_sample(i, t - .001)
			var b := Arrival.walk_sample(i, t + .001)
			var derivative := (b.x - a.x) * distance / (.002 * duration)
			if gait.x < last or gait.y < 0.0 or gait.y > 1.9 or absf(derivative - gait.y) > .01:
				_fail("Arrival gait reverses, exceeds walking speed, or disagrees with animation")
				return false
			last = gait.x
		previous_speed = end.y
		previous_direction = direction
	if previous_speed != 0.0:
		_fail("Arrival must come to rest before gameplay")
		return false
	return true

func _fail(reason: String) -> void:
	push_error("SYNAXIS_CINEMATIC "+reason)
	quit(1)

func _verify_gate_clock() -> bool:
	var timeline := Arrival.new()
	var start := float(Arrival.SHOTS[0]["duration"]) + float(Arrival.SHOTS[1]["duration"])
	var crossing := float(Arrival.SHOTS[2]["duration"])
	var half := Arrival.GATE_TRAVEL_SECONDS * .5
	for sample in [[start,0.0],[start+half,.5],[start+2.0*half,1.0],[start+crossing,1.0],[start+crossing+half,.5],[start+crossing+2.0*half,0.0]]:
		timeline = Arrival.new()
		timeline.advance(float(sample[0])+.000001)
		if absf(float(timeline.sample()["gate_fraction"])-float(sample[1]))>.0001:
			_fail("Gate fraction must follow absolute cinematic time after a direct seek")
			return false
	# Opening must finish before the actor capsule reaches the gate plane.
	var approach := Arrival.walk_sample(2,Arrival.GATE_TRAVEL_SECONDS/crossing)
	var from: Vector3 = Arrival.SHOTS[2]["from"]
	var to: Vector3 = Arrival.SHOTS[2]["to"]
	if from.lerp(to,approach.x).z > -8.20:
		_fail("Gate opening must precede the actor reaching the barrier")
		return false
	return true

func _verify_roof(office: Node3D) -> bool:
	var ceiling := office.get_node("CrownSuiteCeiling") as MeshInstance3D
	var membrane := office.get_node_or_null("RoofMembrane") as MeshInstance3D
	var top := ceiling.position.y+(ceiling.mesh as BoxMesh).size.y*.5
	if membrane==null or not is_equal_approx(top,Office.ROOF_DATUM) or not is_equal_approx(membrane.position.y-(membrane.mesh as BoxMesh).size.y*.5,top):
		_fail("Roof weathering layer must sit above the actual crown ceiling")
		return false
	if office.get_node_or_null("Crown")!=null:
		_fail("Obsolete intersecting solid crown remains")
		return false
	var parapets := 0
	var coping := 0
	for child in office.get_children():
		var name := str(child.name)
		if not name.begins_with("RoofParapet") and not name.begins_with("RoofCoping"):
			continue
		var mesh := child as MeshInstance3D
		if mesh==null or mesh.position.y-(mesh.mesh as BoxMesh).size.y*.5 < top-.001:
			_fail("Roof assembly crosses occupied ceiling")
			return false
		if name.begins_with("RoofParapet"):
			parapets+=1
			if not is_equal_approx(mesh.position.y-(mesh.mesh as BoxMesh).size.y*.5,top+Office.ROOF_MEMBRANE_THICKNESS):
				_fail("Parapet must contact roof membrane")
				return false
		else:
			coping+=1
			if not is_equal_approx(mesh.position.y-(mesh.mesh as BoxMesh).size.y*.5,top+Office.ROOF_MEMBRANE_THICKNESS+Office.ROOF_PARAPET_HEIGHT):
				_fail("Roof coping must contact parapet")
				return false
	if parapets!=4 or coping!=4:
		_fail("Complete roof perimeter and coping required")
		return false
	return true
