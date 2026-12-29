extends SceneTree
## Test driver only. After grid setup all motion comes from the car controller.
const Trial = preload("res://scripts/driving_trial.gd")
const Finish = preload("res://tests/retire_fixture.gd")
var world
var car
var output:=OS.get_environment("NIGHTGRID_LAP_CAPTURE")
var errors:=0
var measuring:=false
var prior:=0
var frames:Array[float]=[]
var trace:=PackedStringArray(["lap,tick,x,z,speed,condition,gate,rival_x,rival_z,rival_speed"])
var frame_log:=PackedStringArray(["lap,frame,ms"])
var lap_name:=""
var visited:Dictionary={}
var pictures:=OS.get_environment("NIGHTGRID_LAP_STILLS")=="1"

func _initialize()->void:
	call_deferred("_run")

func _process(_delta:float)->bool:
	if measuring and not output.is_empty():
		var now:=Time.get_ticks_usec()
		if prior:
			frames.append((now-prior)/1000.0)
		prior=now
	return false

func _run()->void:
	if not output.is_empty():
		if not output.is_absolute_path() or DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(output)!=OK:
			quit(1)
			return
		root.borderless=true
		root.size=Vector2i(1280,720) if OS.get_environment("NIGHTGRID_LAP_720")=="1" else Vector2i(1920,1080)
	print("LAP CAPTURE stills=",pictures," size=",root.size)
	root.get_node("GameSession").boot_menu_shown=true
	world=preload("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	world.game_menu.hide_for_game()
	world.day_night.paused=true
	world.day_night.set_hour(13.0)
	car=world.cars[0]
	car.set_meta("claimed",true)
	await physics_frame
	for name in ["south","brick","south","brick"]:
		await lap(name)
	if not output.is_empty():
		for item in [["drive.csv",trace],["frames.csv",frame_log]]:
			var f:=FileAccess.open(output.path_join(item[0]),FileAccess.WRITE)
			f.store_string("\n".join(item[1]))
			f.close()
	if not await Finish.release(self,world):
		errors+=1
	print("CIRCUIT DRIVE errors=",errors)
	quit(0 if errors==0 else 1)

func lap(label:String)->void:
	var trial=world._driving_trial
	var rival=world._circuit_rival
	var start:=Trial.START if label=="south" else Trial.BRICK_START
	var warm:=visited.has(label)
	lap_name=label+("-repeat" if warm else "-first")
	visited[label]=true
	car.global_position=Vector3(start.x,1.0,start.y)
	car.rotation.y=-PI/2
	car.speed=0.0
	car.velocity=Vector3.ZERO
	world.city_details.set_focus(car.global_position)
	if world.current_car==null:
		world.player.global_position=car.to_global(Vector3(-2.1,-.65,-.18))
		world._toggle_car()
	world.yaw=-PI/2
	world._snap_camera()
	for i in 65:
		await physics_frame
	var before:int=world.cash
	var original_condition:float=car.condition
	var repeat:bool=world.progression.has_receipt(Trial.BRICK_RECEIPT if label=="brick" else Trial.RECEIPT)
	world._toggle_driving_trial()
	var gates:Array=trial.gates()
	if not trial.active or car!=world.current_car:
		print("FAILED START ",lap_name," car ",world.current_car," heat ",world.heat," xyz ",car.global_position)
		errors+=1
		return
	var peak:=0.0
	var peak_rival:=0.0
	var stopped:=0
	var missed:=false
	var prior_rival:Vector2=rival.position
	var last_gate:=0
	prior=0
	frames.clear()
	measuring=true
	for tick in 4300:
		if not trial.active:
			break
		var at:=Vector2(car.global_position.x,car.global_position.z)
		var i:int=trial.index
		var gate:Vector2=gates[i]
		var origin:Vector2=gates[i-1] if i>0 else start
		var direction:=origin.direction_to(gate)
		var next:Vector2=gate.direction_to(gates[i+1]) if i+1<gates.size() else direction
		var remain:float=(gate-at).dot(direction)
		var heading:=Vector2(-car.global_basis.z.x,-car.global_basis.z.z)
		var target:=direction
		var corner:=direction.dot(next)<0.99
		var turn:=corner and remain<8.15
		var goal:float=30.0
		if corner:
			goal=minf(goal,sqrt(13.0*13.0+2.0*51.0*maxf(0.0,remain-9.0)))
		if turn:
			target=next
		elif heading.dot(direction)>.98:
			target=at.direction_to(gate-direction*(remain-8.0))
		if heading.dot(direction)<.97 or turn:
			goal=13.0
		var steer:=clampf(heading.angle_to(target)*5.0,-1,1)
		input("move_left",-steer)
		input("move_right",steer)
		input("drive_accelerate",1.0 if car.speed<goal else 0.0)
		input("drive_brake",1.0 if car.speed>goal+0.65 else 0.0)
		if not output.is_empty():
			trace.append("%s,%d,%.3f,%.3f,%.3f,%.1f,%d,%.3f,%.3f,%.3f"%[lap_name,tick,at.x,at.y,car.speed,car.condition,i,rival.position.x,rival.position.y,rival.speed])
		peak=maxf(peak,car.speed)
		peak_rival=maxf(peak_rival,rival.speed)
		if not rival.position.is_finite() or rival.speed>15.501 or i>last_gate+1 or prior_rival.distance_to(rival.position)>0.261:
			missed=true
		prior_rival=rival.position
		if i!=last_gate:
			last_gate=i
			if pictures and warm and not output.is_empty() and i in [1,4,6]:
				capture(lap_name+"-gate"+str(i))
		stopped=stopped+1 if absf(car.speed)<1.0 else 0
		if stopped>150:
			print("STALL ",at," gate ",i," heading ",heading)
			break
		await physics_frame
	measuring=false
	for action in ["move_left","move_right","drive_accelerate","drive_brake"]:
		Input.action_release(action)
	if trial.active:
		world._toggle_driving_trial()
	var pay:int=world.cash-before
	print("LAP ",lap_name," ",trial.result," gates=",trial.index," speed=",peak," rival=",peak_rival," at=",car.global_position," condition=",car.condition," seconds=",trial.elapsed," pay=",pay)
	if trial.result!="COMPLETE" or trial.index!=gates.size() or pay!=(0 if repeat else trial.reward()) or car.condition<original_condition or missed or peak<20.0 or peak_rival<1.0:
		errors+=1
	if not output.is_empty() and frames.size()>1:
		for i in frames.size():
			frame_log.append("%s,%d,%.3f"%[lap_name,i,frames[i]])
		frames.sort()
		print("TIMING ",lap_name," n=",frames.size()," p50=",frames[frames.size()/2]," p95=",frames[int(frames.size()*.95)]," p99=",frames[int(frames.size()*.99)]," max=",frames[-1])

func input(action:String,amount:float)->void:
	if amount>0.0:
		Input.action_press(action,amount)
	else:
		Input.action_release(action)

func capture(tag:String)->void:
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(output.path_join(tag+".png"))!=OK:
		errors+=1
