extends SceneTree
## Player and actor fixtures use the supported game owners and call the
## same witness and collision boundaries as live play.
const Game = preload("res://scenes/main.tscn")
const Retire = preload("res://tests/retire_fixture.gd")
const Anchor = Vector3(-18.5, 1.18, -37.0)
var faults := 0
var game: Node3D
var player: CharacterBody3D
var camera: Camera3D
var director: Node3D
var pool: Node3D
var destination := ""

func _initialize() -> void:
	create_timer(180.0, true, false, true).timeout.connect(func() -> void: quit(1))
	call_deferred("_verify")

func check(ok: bool, msg: String) -> void:
	if not ok:
		faults += 1
		push_error("STREET RESPONSE " + msg)

func shot(label: String) -> void:
	if destination.is_empty():
		return
	for n in 3:
		await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(destination.path_join(label+".png")) == OK, "frame output")

func _verify() -> void:
	destination = OS.get_environment("NIGHTGRID_RESPONSE_CAPTURE")
	if not destination.is_empty():
		if DisplayServer.get_name()=="headless" or not destination.is_absolute_path():
			quit(1)
			return
		root.borderless = true
		root.size = Vector2i(1920,1080)
	game = Game.instantiate()
	root.add_child(game)
	await process_frame
	game.get_node("GameMenus").call("hide_for_game")
	game.get_node("HUD").hide()
	player = game.get("player")
	camera = game.get("camera")
	director = game.get("pedestrians")
	pool = director.get("_pool")
	game.set_process(false)
	game.set_process_input(false)
	game.get("day_night").set("paused", true)
	game.get("day_night").call("set_hour", 12.0)
	player.global_position = Anchor
	game.get("city_details").call("set_focus", Anchor)
	camera.global_position = Anchor + Vector3(0, 1.6, 0)
	camera.look_at(camera.global_position + Vector3.FORWARD * 30.0)
	for i in 245:
		await physics_frame
	var active: Dictionary = director.call("active_positions")
	check(not active.is_empty() and active.size()<=12, "bounded active pool")
	if not active.is_empty():
		await exercise(active)
		await capacity_check()
	if not await Retire.release(self,game):
		faults += 1
	if not faults:
		print("STREET RESPONSE PASS")
	quit(1 if faults else 0)

func exercise(active: Dictionary) -> void:
	# Hold the director's lease set and advance the actual pool once per
	# physics tick. No camera respawns or background encounters in this test.
	game.set_physics_process(false)
	player.set_physics_process(false)
	var id: String = "0,0:0" if active.has("0,0:0") else active.keys()[0]
	var at: Vector3 = active[id]
	var lease: Dictionary = pool.get("_leases")[id]
	var actor: CharacterBody3D = pool.get("_slots")[lease["slot"]]
	var identity := actor.get_instance_id()
	player.global_position = at + Vector3(1.6,1.1,0)
	camera.global_position = at + Vector3(-1.4,2.45,-5.8)
	camera.look_at(at + Vector3(-1.4,1.0,0))
	camera.make_current()
	game.set("police_cooldown", 100.0)
	var weapons = game.get("weapons")
	weapons.cycle()
	await physics_frame
	var sight: Dictionary = game.call("_witness_at",player.global_position+Vector3.UP*0.55,player)
	check(sight["any"],"actual visible witness")
	game.call("_update_wanted",0.21)
	weapons.holster()
	game.call("_update_wanted",0.21)
	check(game.get("heat")==0.0 and lease["alert"]==0.0,"brief draw cleared before report")
	await shot("01-clear")
	weapons.cycle()
	for n in 4:
		game.call("_update_wanted",0.21)
	check(game.get("heat")>0 and lease["alert"]>0.0 and lease["retreat"]==0.0,"sustained exposure turns the witness")
	for n in 10:
		await physics_frame
		pool.call("step",1.0/60.0)
	check(lease["state"]=="ALERT","looks toward report")
	await shot("02-alert")
	game.set("weapon_aiming",true)
	check(game.call("_fire_weapon"),"valid shot")
	check(lease["retreat"]>0.0,"shot escalates through ordinary cooldown")
	weapons.holster()
	var last := actor.global_position
	for n in 320:
		await physics_frame
		pool.call("step",1.0/60.0)
		check(last.distance_to(actor.global_position)<0.18,"no visible teleport")
		last = actor.global_position
		if n==65:
			check(lease["state"]=="RETREAT","same-strip retreat")
			await shot("03-retreat")
	check(lease["retreat"]==0 and lease["alert"]==0 and actor.get_instance_id()==identity,"returned to routine")
	await shot("04-recovered")
	var car: CharacterBody3D = game.get("cars")[0]
	car.set_physics_process(false)
	car.global_position = actor.global_position+Vector3(3.5,1.0,0.0)
	var heat: float = game.get("heat")
	car.emit_signal("hard_impact")
	check(lease["alert"]==0.0,"unattended vehicle cannot startle this witness")
	game.set("current_car",car)
	car.emit_signal("hard_impact")
	check(lease["retreat"]>0.0 and game.get("heat")==heat,"local crash, no invented report")
	game.set("current_car",null)
	var saved: Dictionary = director.call("snapshot")
	check(director.call("restore_world",saved) and director.call("active_positions").is_empty(),"restore drains active bodies")
	check(director.call("snapshot")==saved and pool.call("live_body_rid_snapshot").is_empty(),"exact phases and no leaked leases")
	print("STREET RESPONSE active=",active.size()," witness=",id," heat=",heat," faults=",faults)

# Isolated test lanes for all twelve real rigs. No change to production
# spawn selection, and the city's director keeps no leases during this probe.
class TestLanes:
	func sample(id: String) -> Dictionary:
		var i := int(id)
		var centre := Vector3((i%6-2.5)*2.6,100.0,-5 if i<6 else 5)
		return {"position":centre,"heading":Vector3.BACK,"start":centre+Vector3.FORWARD*4,
			"end":centre+Vector3.BACK*4,"style":i%6,"speed":1.1}

func capacity_check() -> void:
	var floor_body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(24,0.2,25)
	collider.shape=floor_shape
	floor_body.add_child(collider)
	game.add_child(floor_body)
	floor_body.global_position=Vector3(0,99.9,0)
	camera.global_position=Vector3(0,104,16)
	camera.look_at(Vector3(0,101,0))
	var lanes := TestLanes.new()
	var allowed := func(_sample:Dictionary)->bool: return true
	var ignore: Array[RID] = []
	var intervals: Array[float] = []
	var previous := 0
	for cycle in 3:
		await physics_frame
		for i in 12:
			check(pool.call("activate",lanes,str(i),100.0,allowed),"capacity lease")
		var live: Array = pool.call("live_body_rid_snapshot")
		check(live.size()==12,"all slots leased")
		for rid in live:
			check(live.count(rid)==1,"unique leases")
		check(not pool.call("activate",lanes,"12",100.0,allowed),"strict cap")
		for i in 90:
			await physics_frame
			if i%15==0:
				director.call("react_to_incident",Vector3(0,101.5,0),22.0,ignore,true)
			pool.call("step",1.0/60.0)
			if i==60:
				var states:Dictionary=pool.call("movement_states")
				check("RETREAT" in states.values(),"full pool reacts")
			if not destination.is_empty():
				await RenderingServer.frame_post_draw
				var now:=Time.get_ticks_usec()
				if previous:
					intervals.append((now-previous)/1000.0)
				previous=now
		pool.call("disable_all")
		check(pool.call("live_body_rid_snapshot").is_empty(),"all slots released")
	if not intervals.is_empty():
		intervals.sort()
		print("STREET RESPONSE viewport=",root.get_texture().get_size()," frames=",intervals.size(),
			" p50=",intervals[134]," p95=",intervals[255]," p99=",intervals[266]," max=",intervals[-1])
