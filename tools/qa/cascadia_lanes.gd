extends SceneTree
## Static carriageway qualification. Each lane is an independent fixture.
## Keep every collider from the starting world but hold traffic and other
## scripts still. Only the live release replay measures the full gameplay loop.
const Graph = preload("res://scripts/cascadia_graph.gd")
var car: CharacterBody3D
var passes := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if DisplayServer.get_name() != "headless" or not "--cascadia-assembly" in OS.get_cmdline_user_args() or not OS.get_user_data_dir().replace("\\","/").contains("/qa-output/cascadia/lanes"):
		push_error("Requires a private lanes profile and the Assembly source switch")
		quit(1)
		return
	var world := load("res://scenes/main.tscn").instantiate() as Node3D
	root.add_child(world)
	for i in 20:
		await physics_frame
	car = world.get("current_car")
	var graph: Graph = world.get_node("MorrowBayPerimeter/Cascadia").graph
	for node: Node in root.find_children("*","Node",true,false):
		node.set_process(false)
		node.set_physics_process(false)
	for edge in graph.roads:
		var lane: PackedVector3Array = edge.line.duplicate()
		await _test(lane,edge.a,edge.b)
		lane.reverse()
		await _test(lane,edge.b,edge.a)
	print("LANES ",passes,"/16")
	quit(0 if passes==16 else 1)

func _test(line: PackedVector3Array,a: String,b: String) -> void:
	var start := Graph.right(line,0)
	var forward := Vector3.UP.cross(start)
	var end := Graph.right(line,line.size()-1)
	var finish := Vector3.UP.cross(end)
	car.position = line[0]-forward*7+start*2.25+Vector3.UP*1.0
	car.rotation.y = atan2(-forward.x,-forward.z)
	car.velocity = Vector3.ZERO
	car.speed = 0.0
	car.condition = 100.0
	car.damage_zones = Vector4.ZERO
	var airborne := 0
	var offset := 0.0
	var i := 0
	var done := false
	var stopped := 0
	var steps := 0
	var step := 1.0/60.0
	# move_and_slide uses the engine's fixed physics delta. Group the
	# controller calls between tree updates for this static-only probe.
	for tick in 14500:
		if tick%32 == 0:
			await physics_frame
		var p := car.position
		steps = tick
		if (p-line[-1]).dot(finish)>6:
			done = true
			break
		while i+1 < line.size() and (p-line[i+1]).dot(line[i+1]-line[i]) >= 0:
			i += 1
		var target := mini(i+3,line.size()-1)
		var goal := line[target]+Graph.right(line,target)*2.25
		if target == line.size()-1:
			goal += finish*22
		var direction := goal-p
		var error := wrapf(atan2(-direction.x,-direction.z)-car.rotation.y,-PI,PI)
		var turn := clampf(error*3.6,-1.0,1.0)
		Input.action_press("drive_accelerate")
		if turn>0:
			Input.action_release("move_right")
			Input.action_press("move_left",turn)
		else:
			Input.action_release("move_left")
			Input.action_press("move_right",-turn)
		var before: float = car.condition
		car.call("_physics_process",step)
		if car.condition < before:
			for j in car.get_slide_collision_count():
				var hit := car.get_slide_collision(j)
				if absf(hit.get_normal().y)<.5:
					print("CONTACT ",hit.get_position()," normal=",hit.get_normal()," ",hit.get_collider().get_path()," shape=",hit.get_collider_shape().get_parent().name)
		if tick>30 and not car.is_on_floor():
			airborne += 1
		offset = maxf(offset,absf((p-line[i]).dot(Graph.right(line,i))-2.25))
		stopped = stopped+1 if car.position.distance_to(p)<.004 else 0
		if stopped>20:
			print("STUCK ",car.position," speed=",car.speed)
			break
		if offset>2.0 or (tick>150 and car.speed < .3):
			break
	for action in ["drive_accelerate","move_left","move_right"]:
		Input.action_release(action)
	var ok: bool = done and airborne==0 and offset<1.4 and car.condition>99.9
	print("PASS " if ok else "FAIL ",a," -> ",b," steps=",steps," off_floor=",airborne," lateral=",offset," condition=",car.condition," end=",car.position)
	if ok:
		passes += 1
