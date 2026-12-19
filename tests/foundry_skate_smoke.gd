extends SceneTree
## Run in a disposable profile. The game checks a real hotel save and a
## second OS process restores it. No step sets skate progress or ownership.
const Home=preload("res://scripts/starter_home.gd")
var world
var player: CharacterBody3D
var skate
var session
func _initialize() -> void:
	call_deferred("_run")

func check(value: bool,why: String) -> bool:
	if not value:
		push_error("FOUNDRY FAIL "+why)
		quit(1)
	return value

func wait_ticks(ticks: int) -> void:
	for tick in ticks:
		await physics_frame

func press(key: Key,pad: int=-1) -> void:
	for down in [true,false]:
		if pad<0:
			var event:=InputEventKey.new()
			event.keycode=key
			event.physical_keycode=key
			event.pressed=down
			Input.parse_input_event(event)
		else:
			var joy:=InputEventJoypadButton.new()
			joy.button_index=pad as JoyButton
			joy.pressed=down
			Input.parse_input_event(joy)
		await process_frame
		await process_frame

func axis(action: String,amount: float) -> void:
	if amount>.01:
		Input.action_press(action,amount)
	else:
		Input.action_release(action)

func course(miss:=false) -> void:
	for tick in 700:
		if not skate.loan:
			break
		var p: Vector3=skate.to_local(player.global_position)
		var gate: int=skate.gate
		var target: Vector3=skate.gates[gate].position if gate<2 else Vector3(11.,0,0)
		var goal:=target-p
		if gate==2:
			goal.x=maxf(2.8,goal.x)
		var wanted:=atan2(-goal.x,-goal.z)
		var steer:=clampf(angle_difference(wanted,skate.heading)*3.,-1.,1.) if not miss else 0.
		if goal.x<1.9 or skate.pending:
			steer=0.
		axis("move_left",-steer)
		axis("move_right",steer)
		axis("move_forward",1 if p.x<11 else 0)
		axis("move_backward",1 if p.x>=11 else 0)
		axis("jump",1 if not miss and skate.stage>0 and gate<2 and goal.x<1.59 and goal.x>1.06 else 0)
		if tick%45==0:
			print("line ",skate.stage," ",gate," at ",p," speed ",skate.speed," lean ",skate.lean)
		await physics_frame
	for action in ["move_forward","move_backward","move_left","move_right","jump"]:
		Input.action_release(action)
	await wait_ticks(5)
	print("outcome ",skate.snapshot()," ",player.global_position," ",world.notification)

func _inventory() -> void:
	world.game_menu.open_pause()
	await process_frame
	world.game_menu.get_buttons().inventory.pressed.emit()
	await process_frame

func _approach(at: Vector3,direction: float) -> void:
	world.city_details.set_focus(at)
	player.global_position=at
	player.velocity=Vector3.ZERO
	world.yaw=direction
	await wait_ticks(20)
	await press(KEY_K)
	print("mount ",player.global_position," ",skate.riding)

func _outside() -> bool:
	# These are independent outdoor approaches in the restored campaign.
	# Only the positioning between fixtures is staged.
	await _approach(Vector3(-101,1.15,0),-PI*.5)
	if not check(skate.riding,"street mount"):
		return false
	var loads: int=world.city_details.get_streaming_stats().loads
	var grounded:=0
	var worst:=0.
	var previous:=player.global_position
	Input.action_press("move_forward")
	for i in 510:
		await physics_frame
		grounded+=int(player.is_on_floor())
		worst=maxf(worst,player.global_position.distance_to(previous))
		previous=player.global_position
	Input.action_release("move_forward")
	print("street ",player.global_position," grounded ",grounded," step ",worst," loads ",world.city_details.get_streaming_stats().loads-loads)
	if not check(skate.riding and grounded>475 and worst<.38 and player.global_position.x> -34 and world.city_details.get_streaming_stats().loads>loads,"street streaming"):
		return false
	await press(KEY_K)
	await _approach(skate.position+Vector3(-6,1.4,3.34),-PI*.5)
	Input.action_press("move_forward")
	var high:=player.global_position.y
	var low:=high
	for tick in 117:
		await physics_frame
		high=maxf(high,player.global_position.y)
		low=minf(low,player.global_position.y)
	Input.action_release("move_forward")
	print("roller ",skate.to_local(player.global_position)," rise ",high-low)
	if not check(skate.riding and high-low>.25 and player.global_position.x>skate.global_position.x+.5,"pump bank"):
		return false
	await press(KEY_K)
	await _approach(skate.position+Vector3(0,1.1,-7),0.)
	Input.action_press("move_forward")
	await wait_ticks(90)
	Input.action_release("move_forward")
	print("monument ",skate.to_local(player.global_position)," speed ",skate.speed)
	if not check(skate.riding and skate.speed<1. and skate.to_local(player.global_position).z> -11.,"solid monument"):
		return false
	await press(KEY_K)
	await _approach(world.cars[0].global_position+Vector3(-2,.4,0),0.)
	if not check(skate.riding,"vehicle approach"):
		return false
	await press(KEY_E,JOY_BUTTON_Y)
	if not check(world.current_car==world.cars[0] and not skate.riding and not skate.board.visible,"vehicle stow"):
		return false
	await wait_ticks(45)
	await press(KEY_E)
	await wait_ticks(16)
	if not check(world.current_car==null and not skate.riding and skate.equipped,"vehicle exit"):
		return false
	var venue: Vector3=world.get_node("SocialVenues").venue_position("static_room")
	await _approach(venue,0.)
	if not check(skate.riding,"venue approach"):
		return false
	await press(KEY_H)
	await press(KEY_K)
	if not check(world.interiors.is_inside() and not skate.riding and skate.equipped,"no indoor mount"):
		return false
	player.global_position=world.interiors.get_entry_point()
	await press(KEY_H,JOY_BUTTON_LEFT_SHOULDER)
	if not check(not world.interiors.is_inside() and not skate.riding,"venue exit"):
		return false
	print("FOUNDRY STREET PASS")
	return true

func _run() -> void:
	if not check(OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/foundry-skate/"),"isolated APPDATA required"):
		return
	session=root.get_node("GameSession")
	var restore: bool="--reload" in OS.get_cmdline_user_args()
	if restore:
		session.prepare_load()
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	while current_scene==null or not current_scene.has_node("GameMenus"):
		await process_frame
	world=current_scene
	player=world.player
	skate=world.skate
	if world.game_menu.is_open():
		world.game_menu.hide_for_game()
	await wait_ticks(40)
	if restore:
		print("reloaded ",player.global_position," ",skate.snapshot())
		if not check(skate.stage==3 and skate.equipped and skate.line.best_line>0 and not skate.riding and world.progression.street_activity_runs("skate_session")==1 and player.global_position.distance_to(Home.entry())<2,"restart"):
			return
		await press(KEY_K,JOY_BUTTON_DPAD_RIGHT)
		if not check(skate.riding,"pad remount"):
			return
		var initial:=player.global_position
		Input.action_press("move_forward")
		await wait_ticks(36)
		print("saved ride distance ",player.global_position.distance_to(initial))
		Input.action_release("move_forward")
		await press(KEY_K)
		if not check(not skate.riding and skate.stage==3 and player.global_position.distance_to(initial)>.4,"continued ride"):
			return
		if not await _outside():
			return
		print("FOUNDRY RESTORE PASS")
		quit()
		return
	var legacy: Dictionary=session.make_snapshot(world._capture_snapshot())
	legacy.erase("skate")
	if not check(session.is_valid_snapshot(legacy) and skate.stage==0 and not skate.equipped,"legacy defaults"):
		return
	legacy.skate={"equipped":false,"cleared":0}
	if not check(session.is_valid_snapshot(legacy),"legacy board record"):
		return
	for bad in [-1,1.5,10000000,"100"]:
		legacy.skate.best_line=bad
		if not check(not session.is_valid_snapshot(legacy),"invalid line score"):
			return
	legacy.skate={"equipped":true,"cleared":3}
	if not check(not session.is_valid_snapshot(legacy),"unearned item"):
		return
	await _inventory()
	world.game_menu.get_buttons().skate_route.pressed.emit()
	await process_frame
	if not check(world.navigation_waypoint==Vector2(-101,36) and not paused,"route"):
		return
	# Start on the city side of the west bevel. Walk up with normal inputs.
	world.city_details.set_focus(skate.position)
	player.global_position=skate.position+Vector3(-21,1.15,0)
	world.yaw=-PI*.5
	await wait_ticks(40)
	Input.action_press("move_forward")
	await wait_ticks(55)
	Input.action_release("move_forward")
	await wait_ticks(8)
	print("walk-in ",skate.to_local(player.global_position))
	await press(KEY_G)
	if not check(skate.loan and not skate.equipped and skate.board.visible,"loan"):
		return
	await wait_ticks(10)
	var loan_pose := player.global_transform
	world._open_daylight()
	if not check(paused and is_instance_valid(world._daylight) and world._daylight.subject == player, "photo ride"):
		return
	world._daylight.finish()
	if not check(not paused and skate.riding and skate.loan and player.global_transform == loan_pose, "restore ride"):
		return
	print("stance ",skate.stance.samples," residual ",skate.stance.contact_error)
	if not check(skate.stance.samples>0 and skate.stance.contact_error<.035,"deck ankle targets"):
		return
	await press(KEY_K)
	if not check(not skate.riding and skate.stage==0,"cancel"):
		return
	await press(KEY_G,JOY_BUTTON_X)
	await course(true)
	if not check(skate.retry and skate.stage==0 and not skate.equipped,"miss"):
		return
	for i in 3:
		await press(KEY_G,JOY_BUTTON_X if i==1 else -1)
		if not check(skate.loan and skate.stage==i,"start %d"%i):
			return
		if i==1:
			await course(true)
			if not check(skate.stage==1 and not skate.loan and not skate.equipped,"skipped ollie rejected"):
				return
			await press(KEY_G,JOY_BUTTON_X)
		await course()
		if not check(skate.stage==i+1 and not skate.riding and not skate.equipped,"clear %d"%i):
			return
	skate.begin()
	if not check(not skate.loan and world.progression.street_activity_runs("skate_session")==1,"unique reward"):
		return
	for expected in [true,false,true]:
		await _inventory()
		world.game_menu.get_buttons().skate_equip.pressed.emit()
		await process_frame
		if not check(skate.equipped==expected,"inventory equip"):
			return
		world.game_menu.hide_for_game()
		await wait_ticks(4)
	world.yaw=-PI*.5
	await press(KEY_K)
	if not check(skate.riding and not skate.loan,"free ride"):
		return
	Input.action_press("move_forward")
	await wait_ticks(118)
	Input.action_release("move_forward")
	print("outside ",player.global_position," ",skate.speed)
	if not check(skate.riding and player.global_position.x> -65 and player.is_on_floor(),"roll off strip"):
		return
	await press(KEY_K,JOY_BUTTON_DPAD_RIGHT)
	if not check(not skate.riding and not skate.board.visible,"dismount"):
		return
	world.city_details.set_focus(Home.entry())
	player.global_position=Home.entry()
	player.velocity=Vector3.ZERO
	await wait_ticks(10)
	if not check(world._save_game(),"legitimate hotel save "+str(world.save_availability())):
		return
	print("FOUNDRY CAMPAIGN PASS")
	quit()
