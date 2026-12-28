extends SceneTree
## Run in the disposable Foundry profile. Stage approaches only, then ride
## using the same inputs, capsule, imported meshes and HUD as the campaign.
var game
var skate
var rider: CharacterBody3D
var failures := 0
var frames: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool, why: String) -> void:
	if not ok:
		push_error("FOUNDRY LINES FAIL "+why)
		failures += 1

func ticks(n: int) -> void:
	for i in n:
		await physics_frame

func capture_frame(label: String) -> void:
	if DisplayServer.get_name()=="headless" or label in frames:
		return
	frames.append(label)
	await RenderingServer.frame_post_draw
	var path := ProjectSettings.globalize_path("res://").path_join("qa-output/foundry-skate/"+label+".png")
	check(root.get_texture().get_image().save_png(path)==OK,"save "+label)

func start(at: Vector3, yaw := -PI*.5) -> void:
	skate.stop()
	for input in ["move_forward","jump","skate_slide","skate_left","skate_right","skate_spin_left","sprint","look_down","look_left","look_up"]:
		Input.action_release(input)
	rider.global_position=skate.to_global(at)
	rider.velocity=Vector3.ZERO
	game.yaw=yaw
	await ticks(16)
	check(rider.is_on_floor(),"approach on concrete")
	skate.heading=yaw
	skate._mount()
	await ticks(3)

func ride_rail(which: int, sideways: bool, pop_out: bool, reverse := false) -> void:
	var a: Vector3=skate.rail_starts[which]
	var b: Vector3=skate.rail_ends[which]
	if reverse:
		await start(Vector3(4.63,1.36,a.z),PI*.5)
	elif which==1:
		await start(Vector3(-12,2.,a.z))
	else:
		await start(Vector3(-11,1.36,a.z))
	var locked := 0
	var popped := false
	var released := false
	var sign_x := -1. if reverse else 1.
	var target := b if reverse else a
	var peak := 0
	Input.action_press("move_forward")
	if sideways:
		Input.action_press("skate_slide")
	for i in 200:
		var p: Vector3=skate.to_local(rider.global_position)
		var gap := (target.x-p.x)*sign_x
		if not popped and gap<skate.speed*(.258 if which==1 else .19):
			popped=true
			Input.action_press("jump")
			Input.action_release("move_forward")
		elif pop_out and locked==11 and not released:
			released=true
			Input.action_press("skate_right")
		else:
			Input.action_release("jump")
			Input.action_release("skate_right")
		if skate.rail>=0:
			locked+=1
			if locked==9:
				capture_frame("slide" if sideways else ("down-rail" if which==1 else "grind"))
			check(skate.rail==which and skate.slide==sideways,"rail and stance")
			check(skate.line.total==0 and not skate.wheels.playing,"no score or roll loop on steel")
			var h := lerpf(a.y,b.y,(p.x-a.x)/(b.x-a.x))
			check(absf(p.y-h-.975)<.012 and absf(p.z-a.z)<.02,"stay on authored bar")
			peak=maxi(peak,skate.line.pending)
		if popped and gap< -.1 and rider.is_on_floor() and not skate.pop and skate.rail<0:
			break
		await physics_frame
	print("Rail ",which," slide ",sideways," reverse ",reverse," locked ",locked," peak ",peak," end ",skate.to_local(rider.global_position)," ",skate.line.readout())
	check(locked>=4 and peak>60 and skate.rail<0 and skate.line.total>=peak,"grind to rollaway")
	if pop_out:
		check(released and skate.line.total>=peak+190,"heelflip off rail")
		check(absf(skate.to_local(rider.global_position).y-1.255)<.02,"both trucks on concrete")

func _run() -> void:
	if not OS.get_user_data_dir().replace("\\","/").to_lower().contains("/qa-output/foundry-skate/"):
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game=current_scene
	game.game_menu.hide_for_game()
	skate=game.skate
	rider=game.player
	game.city_details.set_focus(skate.position)
	game.day_night.paused=true
	game.day_night.set_hour(17.)
	rider.global_position=skate.to_global(Vector3(-14,1.35,0))
	await ticks(30)
	skate.toggle()
	await ticks(4)
	check(skate.practice and not skate.loan and skate.stage==0 and not skate.gates[0].visible,"practice before unlock")
	skate.toggle()
	check(not skate.equipped and is_equal_approx(rider.floor_snap_length,.35),"no practice unlock or snap leak")
	await ticks(200) # Let the return notice expire before the staged approaches.
	await ride_rail(0,false,false)
	await ride_rail(0,true,true)
	await ride_rail(0,false,false,true)
	await ride_rail(1,false,false)
	await start(Vector3(-13,1.36,0))
	Input.action_press("move_forward")
	await ticks(34)
	Input.action_release("move_forward")
	var pitch: float=game.pitch
	Input.action_press("look_down")
	await ticks(22)
	Input.action_release("look_down")
	await ticks(2)
	Input.action_press("look_left",.8)
	Input.action_press("look_up",.9)
	await ticks(8)
	capture_frame("flip")
	check(skate.line.trick==1 and skate.line.power>.92 and absf(game.pitch-pitch)<.01,"charged diagonal flick without camera tilt")
	check(skate.board.basis.y.dot(rider.visual.basis.y)<-.65 and skate.line.total==0,"independent flip and no midair cash")
	Input.action_release("look_left")
	Input.action_release("look_up")
	await ticks(29)
	check(skate.line.total==180,"kickflip rollaway")
	Input.action_press("sprint")
	Input.action_press("skate_left")
	Input.action_press("skate_spin_left")
	await ticks(23)
	Input.action_release("sprint")
	Input.action_release("skate_left")
	Input.action_release("skate_spin_left")
	await ticks(7)
	check(skate.line.multiplier==2 and skate.line.total==690 and skate.line.switch_stance,"shove-it 180 linked")
	capture_frame("linked")
	Input.action_press("jump")
	Input.action_press("skate_spin_left")
	await ticks(12)
	Input.action_release("skate_spin_left")
	Input.action_release("jump")
	await ticks(20)
	check(skate.line.multiplier==0 and skate.line.total==690 and skate.line.label.contains("Bail"),"sideways bail")
	Input.action_press("look_down",.9)
	Input.action_press("look_left",.9)
	await ticks(10)
	Input.action_release("look_down")
	Input.action_release("look_left")
	Input.action_press("look_up",.9)
	Input.action_press("look_right",.9)
	await ticks(4)
	check(skate.line.trick==5,"opposed scoop to 360 flip")
	Input.action_release("look_up")
	Input.action_release("look_right")
	await ticks(32)
	check(skate.line.trick<0,"360 caught")
	await start(Vector3(2.12,1.35,-6.))
	Input.action_press("move_forward")
	await ticks(42)
	Input.action_press("jump")
	await ticks(4)
	Input.action_release("jump")
	Input.action_press("skate_manual")
	await ticks(33)
	var pad: Vector3=skate.to_local(rider.global_position)
	print("manual pad ",pad," ",skate.line.readout())
	check(skate.line.manual and skate.line.total==0 and absf(pad.y-1.455)<.015 and skate.line.pending>60,"ollie onto manual pad")
	Input.action_release("skate_manual")
	await ticks(3)
	check(not skate.line.manual and skate.line.total>60,"bank manual on release")
	await start(Vector3(-10.,1.36,-6.))
	Input.action_press("move_forward")
	await ticks(110)
	check(skate.rail<0 and skate.line.total==0 and skate.to_local(rider.global_position).x< -4.5,"riding into steel cannot lock")
	skate.stop()
	Input.action_release("move_forward")
	if DisplayServer.get_name()!="headless":
		check(frames.size()==5,"five live test views")
	check(skate.line.best_line>=690 and game.progression.street_activity_runs("skate_session")==0,"best and no cred farming")
	if failures==0:
		print("FOUNDRY LINES PASS")
	await preload("res://tests/retire_fixture.gd").finish(self, game, 1 if failures else 0)
