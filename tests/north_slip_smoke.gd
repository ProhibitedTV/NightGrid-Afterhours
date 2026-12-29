extends SceneTree
const Bay=preload("res://scripts/slip_basin.gd")
const Home=preload("res://scripts/starter_home.gd")
var world
var player: CharacterBody3D
var slip
var session
var failed:=false

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,reason: String) -> bool:
	if not ok:
		failed=true
		push_error("SLIP FAIL "+reason)
		quit(1)
	return ok

func ticks(count: int) -> void:
	for i in count:
		await physics_frame

func press(key: Key,pad: int=-1) -> void:
	for down in [true,false]:
		if pad<0:
			var k:=InputEventKey.new()
			k.physical_keycode=key
			k.keycode=key
			k.pressed=down
			Input.parse_input_event(k)
		else:
			var b:=InputEventJoypadButton.new()
			b.button_index=pad as JoyButton
			b.pressed=down
			Input.parse_input_event(b)
		await process_frame
		await process_frame

func approach(at: Vector3,yaw:=0.) -> void:
	world.city_details.set_focus(at)
	player.global_position=at
	player.velocity=Vector3.ZERO
	world.yaw=yaw
	await ticks(16)

func go(action: String,n: int) -> void:
	Input.action_press(action)
	await ticks(n)
	Input.action_release(action)
	await ticks(3)

func _run() -> void:
	if not check(OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/north-slip/"),"use a QA profile"):
		return
	if "--wave-field" in OS.get_cmdline_user_args():
		preload("res://tests/slip_field_smoke.gd").verify()
		print("NORTH SLIP FIELD PASS")
		quit()
		return
	session=root.get_node("GameSession")
	var reload: bool="--reload" in OS.get_cmdline_user_args()
	if reload:
		session.prepare_load()
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	while current_scene==null or not current_scene.has_node("GameMenus"):
		await process_frame
	world=current_scene
	player=world.player
	slip=world.harbor
	if world.game_menu.is_open():
		world.game_menu.hide_for_game()
	await ticks(30)
	if not check(slip!=null and slip.boats.size()==4 and not world.assembly,"campaign"):
		return
	var dock=world.city_perimeter.get_node("NorthSlip")
	if not check(dock.get_node("Ladder").multimesh.instance_count==4 and dock.lanterns.size()==5 and dock.get_node("OuterArmour").multimesh.instance_count==16,"working quay kit"):
		return
	if not check(slip.boats.skiff.hull.has_node("Outboard") and slip.boats.cruiser.hull.has_node("Twins") and slip.water.get_shader_parameter("wind_sea")!=null,"equipment"):
		return
	if reload:
		await restored()
		return
	if "--barriers" in OS.get_cmdline_user_args():
		await barriers()
		return
	if "--water-fleet" in OS.get_cmdline_user_args():
		await fleet()
		return
	world.game_menu.open_pause()
	await process_frame
	world.game_menu.get_buttons().slip_route.pressed.emit()
	await process_frame
	if not check(world.navigation_waypoint==Vector2(41,-232) and not paused,"map"):
		return
	await approach(Vector3(41,1.1,-232))
	Input.action_press("move_forward")
	var top:=0.
	for i in 275:
		await physics_frame
		top=maxf(top,player.position.y)
		if player.position.z<= -261.9:
			break
	Input.action_release("move_forward")
	await ticks(6)
	print("bridge ",player.position," summit ",top)
	if not check(top>3.5 and absf(player.position.z+262)<1. and player.is_on_floor(),"access"):
		return
	Input.action_press("move_right")
	var wade:=0
	for i in 340:
		await physics_frame
		wade+=int(slip.wet and not slip.swimming)
		if player.position.x>58:
			break
	Input.action_release("move_right")
	print("swim ",player.position," wade ",wade)
	if not check(slip.swimming and wade>10,"walk wade swim"):
		return
	if not check(slip._wash.playing and slip._surge.playing and slip.emitted>0 and slip._stroke.active,"swim cues"):
		return
	Input.action_press("move_left")
	for i in 350:
		await physics_frame
		if player.position.x<45.5:
			break
	Input.action_release("move_left")
	await ticks(6)
	print("shore ",player.position)
	if not check(player.is_on_floor() and player.position.x<46. and not slip.wet,"shore return"):
		return
	await approach(Vector3(45,1.2,-283))
	await go("move_right",43)
	await go("move_backward",30)
	print("ladder ",player.position," ",slip.ladder())
	await press(KEY_G,JOY_BUTTON_X)
	await ticks(10)
	if not check(not slip.active() and player.is_on_floor() and player.position.x<46,"ladder exit"):
		return
	if "--quay-access" in OS.get_cmdline_user_args():
		print("NORTH_SLIP_ACCESS PASS")
		await preload("res://tests/retire_fixture.gd").finish(self,world,0)
		return
	await surf()

func surf() -> void:
	await approach(Vector3(45,1.22,-273))
	await press(KEY_E)
	if not check(slip.craft==slip.boats.surf,"borrow surf"):
		return
	# Try too early in the lee. Both successful runs must then use this
	# board and the same continuous clock without staging a second start.
	await press(KEY_SPACE)
	if not check(not slip.craft.riding and not slip.catchable(),"sheltered miss"):
		return
	var first: Vector3
	for leg in 2:
		var target:=Vector3(76.,0.,-322.) if leg==0 else Vector3(114.,0.,-340.)
		Input.action_press("move_forward")
		var turn_in:=false
		for i in 1800:
			await physics_frame
			var board=slip.craft
			if not check(board!=null,"paddle"):
				return
			var toward: Vector3=target-board.position
			toward.y=0.
			turn_in=turn_in or toward.length()<3.
			var yaw:=PI if turn_in else atan2(-toward.x,-toward.z)
			var steer:=clampf(angle_difference(yaw,board.rotation.y)*2.5,-1.,1.)
			Input.action_release("move_left")
			Input.action_release("move_right")
			if absf(steer)>.04:
				Input.action_press("move_right" if steer>0. else "move_left",absf(steer))
			if turn_in and slip.catchable():
				break
		Input.action_release("move_left")
		Input.action_release("move_right")
		print("takeoff ",leg," ",slip.craft.position," t=",slip.basin.time," phase=",slip.craft.face.phase)
		if not check(slip.catchable() and slip.water.get_shader_parameter("pilot"),"visible face"):
			return
		var start: Vector3=slip.craft.position
		if leg==0:
			first=start
		elif not check(absf(start.x-first.x)>24.,"independent location"):
			return
		await press(KEY_SPACE,JOY_BUTTON_A)
		Input.action_release("move_forward")
		await ticks(30)
		if not check(slip.craft!=null and slip.craft.riding,"stand"):
			return
		await go("move_left",48)
		await ticks(60)
		print("carve ",player.position)
		if not check(slip.craft!=null and slip.craft.riding and player.position.z>start.z+6. and player.position.x>start.x+1.,"ride face"):
			return
		if leg==0:
			await press(KEY_SPACE)
		else:
			Input.action_press("move_backward")
			var release_tick:=0
			while release_tick<140 and slip.craft!=null:
				await physics_frame
				release_tick+=1
			Input.action_release("move_backward")
			print("stall released after ",release_tick," ticks")
			if not check(release_tick>2 and release_tick<140 and slip.craft==null,"sustained reverse stall"):
				return
		await ticks(6)
		if not check(slip.swimming and slip.craft==null,"bail or stall"):
			return
		if leg==0:
			await press(KEY_E)
			if not check(slip.craft==slip.boats.surf,"recover same board"):
				return
	await press(KEY_H)
	await ticks(9)
	if not check(not slip.active() and player.is_on_floor(),"rescue"):
		return
	print("NORTH SLIP SURF PASS")
	quit()

func barriers() -> void:
	# Staged headings isolate the swept contacts from the driving course.
	# The same player actions and production collision shapes drive each run.
	var boat=slip.boats.jet
	for z in [-262.,-249.,-336.,-374.]:
		var at:=Vector3(62.,Bay.SEA,z)
		var yaw:=PI*.5 if z> -370. else 0.
		boat.park(at,yaw)
		await approach(at+boat.global_basis.x*1.41)
		await press(KEY_E)
		if not check(slip.craft==boat,"staged boarding "+str(z)):
			return
		var contacts:int=boat.contacts
		var shoals:int=boat.shoals
		await go("drive_accelerate",170)
		print("boundary ",z," at ",boat.position," collisions ",boat.contacts-contacts," draft ",boat.shoals-shoals)
		if z== -262.:
			if not check(boat.shoals>shoals and boat.position.x>50. and boat.position.x<56.,"shallow ramp stop"):
				return
		elif z== -249.:
			if not check(boat.contacts>contacts and boat.position.x>43. and boat.position.x<45.,"gangway pile"):
				return
		elif z== -336.:
			if not check(boat.position.x>48. and boat.position.x<49.,"pier"):
				return
		elif not check(boat.position.z> -379. and boat.contacts>contacts,"boom"):
			return
		await press(KEY_H)
		await ticks(12)
		if not check(player.is_on_floor() and not slip.active(),"clear recovery"):
			return
	print("NORTH SLIP BOUNDARIES PASS")
	quit()

func fleet() -> void:
	var legacy: Dictionary=session.make_snapshot(world._capture_snapshot())
	legacy.erase("north_slip")
	if not check(session.is_valid_snapshot(legacy),"legacy save"):
		return
	legacy.north_slip={"cruiser":[0.,0.,0.]}
	if not check(not session.is_valid_snapshot(legacy),"reject inland mooring"):
		return
	var last_speed:=99.
	var last_turn:=99.
	for id in ["jet","skiff","cruiser"]:
		var boat=slip.boats[id]
		await approach(Vector3(45.,1.2,boat.position.z))
		await press(KEY_E,JOY_BUTTON_Y)
		if not check(slip.craft==boat and player.visual.get_parent()==boat,"mounted "+id):
			return
		await press(KEY_E)
		await ticks(8)
		if not check(slip.craft==null and player.is_on_floor() and player.visual.get_parent()==player,"pier exit "+id):
			return
		await press(KEY_E)
		var count: int=slip.emitted
		Input.action_press("drive_accelerate")
		Input.action_press("move_right")
		await ticks(53)
		var turn:=absf(boat.rotation.y)
		Input.action_release("move_right")
		await ticks(29)
		Input.action_release("drive_accelerate")
		var peak: float=boat.speed
		var at: Vector3=boat.position
		print("helm ",id," v ",peak," yaw ",turn," wake ",slip.emitted-count," hull ",at)
		if not check(peak>1. and peak<last_speed and turn>.08 and turn<last_turn and slip.emitted>count and slip.foam.size()==24,"handling "+id):
			return
		if not check(slip._sound.playing and slip._wash.playing and slip.basin.wake_strength>0. and slip.water.get_shader_parameter("transom").w>0.,"motor cues "+id):
			return
		if not check(absf(boat.hull.rotation.x)<=.35 and absf(boat.hull.rotation.z)<=.41 and absf(boat.heave)<4.,"bounded trim "+id):
			return
		last_speed=peak
		last_turn=turn
		await press(KEY_E)
		if not check(slip.craft==boat,"moving exit "+id):
			return
		await go("drive_brake",96)
		print("stop ",id," distance ",at.distance_to(boat.position)," at ",boat.position," contacts ",boat.contacts)
		if not check(absf(boat.speed)<.12,"stop "+id):
			return
		await press(KEY_E)
		await ticks(12)
		if not check(slip.craft==null,"dismount "+id):
			return
		await press(KEY_E)
		if not check(slip.craft==boat,"reboard "+id):
			return
		await press(KEY_H)
		await ticks(9)
		if not check(not slip._sound.playing and not slip._wash.playing and not slip._spray.emitting,"release motor cues "+id):
			return
		if not check(player.is_on_floor() and not slip.active(),"recover "+id):
			return
	# Reuse the campaign checkpoint, with one independently asserted
	# mooring per model. Keep the car and skate fields intact.
	await approach(Home.entry())
	if not check(world._save_game(),"hotel save "+str(world.save_availability())):
		return
	var saved: Dictionary=session.read_snapshot()
	print("parked ",saved.north_slip)
	if not check(saved.north_slip.size()==3 and saved.has("skate") and saved.has("city_fleet"),"save fields"):
		return
	print("NORTH SLIP FLEET PASS")
	quit()

func restored() -> void:
	var saved: Dictionary=session.read_snapshot()
	if not check(saved.has("north_slip") and saved.north_slip.size()==3,"checkpoint"):
		return
	for id in saved.north_slip:
		var pose: Array=saved.north_slip[id]
		var at:=Vector3(pose[0],Bay.SEA,pose[1])
		var boat=slip.boats[id]
		print("restore ",id," ",boat.position," expected ",at)
		# The vertical pose is sampled locally when the fleet is in range.
		at.y=boat.position.y
		if not check(boat.position.distance_to(at)<.01 and absf(angle_difference(boat.rotation.y,pose[2]))<.001,"moor "+id):
			return
		var side: Vector3=boat.global_basis.x*(boat.spec.size.x*.5+.8)
		await approach(at+side)
		await press(KEY_E,JOY_BUTTON_Y)
		if not check(slip.craft==boat,"restored boarding "+id):
			return
		await press(KEY_H,JOY_BUTTON_LEFT_SHOULDER)
		await ticks(9)
	await approach(Vector3(45,1.2,Bay.berth("jet").z))
	await press(KEY_G,JOY_BUTTON_X)
	var home:=Bay.berth("jet")
	home.y+=slip.basin.lift(home)
	if not check(slip.boats.jet.position.distance_to(home)<.02,"empty berth recall"):
		return
	await press(KEY_E)
	if not check(slip.craft==slip.boats.jet,"borrow after recall"):
		return
	await press(KEY_H)
	print("NORTH SLIP RESTORE PASS")
	quit()
