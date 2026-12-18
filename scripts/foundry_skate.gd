extends Node3D
## Own only the campaign skate state. The courier capsule stays authoritative.
const Kit = preload("res://assets/models/nightgrid/foundry/switchback.glb")
const Plan = preload("res://scripts/world_plan.gd")
const Street = preload("res://scripts/high_street.gd")
const Mix = preload("res://scripts/audio_mix.gd")
const AuthoredAudio = preload("res://scripts/synaxis_generated_audio.gd")
const WHEEL_CONCRETE = "res://assets/audio/foundry/foundry_wheel_concrete.wav"
const WHEEL_ASPHALT = "res://assets/audio/foundry/foundry_wheel_asphalt.wav"
const START = Vector3(-14,.305,0)
const COURSES = ["Carve & stop","Double ollie","Foundry line"]
const INK = Color("55efda")
const GOLD = Color("ffc55e")
var world
var rider: CharacterBody3D
var board: MeshInstance3D
var gates: Array[Node3D]=[]
var wheels: AudioStreamPlayer3D
var concrete_roll: AudioStreamWAV
var asphalt_roll: AudioStreamWAV
var park_deck_audio := true
var stance: SkeletonModifier3D
var stage := 0
var equipped := false
var riding := false
var loan := false
var retry := false
var gate := 0
var elapsed := 0.
var speed := 0.
var heading := 0.
var lean := 0.
var airtime := 0.
var pushed := false
var braking := false
var pop := false
var pending := false
var last_good := Vector3.ZERO
var last_position := Vector3.ZERO
var jump_ready := false
var pushing := false

func setup(game) -> void:
	world=game
	rider=game.player
	position=Plan.landmark_center("FOUNDRY COMMONS")+Vector3.BACK*7
	name="FoundrySkate"
	game.add_child(self)
	var models:=Kit.instantiate()
	board=MeshInstance3D.new()
	board.name="Switchback"
	board.mesh=models.get_node("Switchback").mesh
	board.hide()
	rider.add_child(board)
	stance=preload("res://scripts/skate_stance.gd").new()
	stance.active=false
	rider.visual.skeleton.add_child(stance)
	var strip: Mesh=models.get_node("PumpStrip").mesh
	_fit(strip,Vector3.ZERO,0)
	for s in [-1,1]:
		_fit(models.get_node("Bank").mesh,Vector3(10*s,0,-11),PI if s<0 else 0.)
	models.free()
	# Paint the start and braking boxes on the level part of the deck.
	for x in [-14.,12.5]:
		var marker:=_paint(5.0 if x>0 else 2.0,3.8,GOLD if x>0 else INK)
		marker.position=Vector3(x,.316,0)
		add_child(marker)
	_words("FOUNDRY   /   SKATE     >>",START+Vector3.UP*.017,1.4)
	_words("BRAKE",Vector3(12.5,.322,0),2.1)
	for i in 2:
		var band:=_paint(.6,2.34,INK)
		var pop_line:=_paint(.21,1.98,GOLD)
		pop_line.name="PopLine"
		pop_line.position.x=-1.52
		band.add_child(pop_line)
		add_child(band)
		gates.append(band)
	_update_course()
	wheels=AudioStreamPlayer3D.new()
	wheels.name="BoardWheels"
	wheels.bus=Mix.EFFECTS
	wheels.max_distance=16
	wheels.unit_size=4
	concrete_roll=AuthoredAudio.stream_from_path(WHEEL_CONCRETE,true)
	asphalt_roll=AuthoredAudio.stream_from_path(WHEEL_ASPHALT,true)
	wheels.stream=concrete_roll
	board.add_child(wheels)

func _fit(source: Mesh,at: Vector3,yaw: float) -> void:
	var body:=StaticBody3D.new()
	body.position=at
	body.rotation.y=yaw
	add_child(body)
	var view:=MeshInstance3D.new()
	view.mesh=source
	view.visibility_range_end=110.
	view.visibility_range_end_margin=12
	for i in source.get_surface_count():
		view.set_surface_override_material(i,Street._finish(source.surface_get_material(i),1))
	body.add_child(view)
	var collision:=CollisionShape3D.new()
	# Decal faces must never catch a wheel or the courier capsule.
	var solid:=ArrayMesh.new()
	for i in source.get_surface_count():
		var finish: String=source.surface_get_material(i).resource_name
		if finish in ["Plaster","Gunmetal"] or (finish=="Awning" and source.get_aabb().size.x<20.):
			solid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(i))
	collision.shape=solid.create_trimesh_shape()
	body.add_child(collision)

func _paint(length: float,width: float,tint: Color) -> MeshInstance3D:
	var lines:=SurfaceTool.new()
	lines.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half:=Vector3(length,0,width)*.5
	var edges: Array[Vector3]=[-half,Vector3(half.x,0,-half.z),half,Vector3(-half.x,0,half.z)]
	for i in 4:
		var a:=edges[i]
		var b:=edges[(i+1)%4]
		var inset:=(b-a).normalized().cross(Vector3.UP)*.105
		for p in [a,b,b+inset,a,b+inset,a+inset]:
			lines.set_normal(Vector3.UP)
			lines.add_vertex(p)
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=tint
	mat.emission_enabled=true
	mat.emission=tint
	mat.emission_energy_multiplier=.42
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var view:=MeshInstance3D.new()
	view.mesh=lines.commit()
	view.material_override=mat
	view.visibility_range_end=60
	view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return view

func _words(text: String,at: Vector3,size_m: float) -> void:
	var label:=Label3D.new()
	label.text=text
	label.pixel_size=size_m/(48.*text.length()*.60)
	label.font_size=48
	label.position=at
	label.rotation=Vector3(-PI*.5,-PI*.5,0)
	label.visibility_range_end=43
	add_child(label)

func _update_course() -> void:
	for i in gates.size():
		gates[i].position=Vector3(-6 if i==0 else (3.0 if stage==2 else 5.0),.319,0 if stage==1 else (-1.58 if i==0 else (.74 if stage==2 else 1.48)))
		gates[i].visible=stage<3 and i>=gate
		gates[i].get_node("PopLine").visible=stage>0

func snapshot() -> Dictionary:
	return {"cleared":stage,"equipped":equipped}

func restore(data: Dictionary) -> void:
	stop()
	stage=int(data.get("cleared",0))
	equipped=stage==3 and data.get("equipped",false)
	retry=false
	_update_course()

func inventory() -> String:
	if stage==3:
		return "Switchback skateboard  •  "+("Equipped" if equipped else "In pack")+"  •  K / D-pad Right to ride"
	return "Foundry Skate   %d/3   •   %s   •   Earn the Switchback"%[stage,COURSES[stage]]

func can_start() -> bool:
	if stage>=3 or riding or rider.driving or rider.input_blocked:
		return false
	var p:=to_local(rider.global_position)
	return absf(p.y-1.255)<.65 and ((retry and absf(p.x)<20 and absf(p.z)<5.8) or Vector2(p.x-START.x,p.z).length()<3.1)

func prompt(pad: bool) -> String:
	var key:="D-pad Right" if pad else "K"
	if loan:
		var trick:="Carve through" if stage==0 else "Pop at yellow, clear"
		var task:=trick+" cyan %d/2"%gate if gate<2 else "Brake inside gold"
		if pending:
			task="Land straight"
		return "LOAN %d/3  %s   %ds   •   %s   •   %s cancel"%[stage+1,task,ceili(18-elapsed),"LS ride / A jump" if pad else "WASD / Space jump",key]
	if riding:
		return "SWITCHBACK   %d km/h   •   %s   •   %s step off"%[roundi(speed*3.6),"LS push / carve / brake   A ollie" if pad else "W push   A/D carve   S brake   Space ollie",key]
	if can_start():
		return "%s  %s loan board  •  %d/3  %s"%["X" if pad else "G","Ride again" if retry else "Start",stage+1,COURSES[stage]]
	return ""

func begin() -> void:
	if not can_start() or not rider.is_on_floor():
		return
	# A deliberate retry returns only to the marked, unobstructed start.
	var target:=to_global(START)+Vector3.UP*.965
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=rider.get_node("CollisionShape3D").shape
	query.transform=Transform3D(Basis.IDENTITY,target)
	query.exclude=[rider.get_rid()]
	if not rider.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		world._notify("Clear the start box before trying again.")
		return
	rider.global_position=target
	rider.reset_physics_interpolation()
	world.yaw=-PI*.5
	world.pitch=.38
	world._snap_camera()
	loan=true
	retry=false
	heading=world.yaw
	_mount()
	world._notify(COURSES[stage]+"  /  Loan board. "+("Pop at yellow, land past cyan. Brake in gold." if stage>0 else "Turn through both stripes, then hold back in gold."))

func toggle() -> void:
	if riding:
		stop()
		world._notify("Loan returned. Progress kept." if stage<3 else "Board stowed.")
		return
	if not equipped or stage!=3:
		world._notify("Player & inventory  /  "+inventory())
		return
	var lot=world.city_details.nearby_walk_in(rider.global_position)
	var repair=world._repair_storefront()
	if rider.input_blocked or rider.driving or not rider.is_on_floor() or world.interiors.is_inside() or (lot!=null and lot.contains(rider.global_position)) or (repair!=null and repair.contains(rider.global_position)):
		world._notify("Step outside onto firm pavement first.")
		return
	heading=world.yaw
	_mount()

func _mount() -> void:
	riding=true
	gate=0
	_update_course()
	elapsed=0.
	pushed=false
	braking=false
	jump_ready=false
	rider.velocity=Vector3.ZERO
	world.weapons.holster()
	rider.visual.reset_terrain()
	rider.visual.update_posture(Vector3.ZERO,0.,.016)
	stance.active=true
	stance.set("push_phase",0.)
	pushing=false
	last_position=rider.global_position
	last_good=last_position
	board.show()
	_pose(Vector3.UP,0.)

func stop() -> void:
	if not riding:
		return
	retry=loan
	riding=false
	loan=false
	gate=0
	speed=0.
	lean=0.
	airtime=0.
	pending=false
	pop=false
	board.hide()
	wheels.stop()
	stance.active=false
	rider.visual.position=Vector3.DOWN*.95
	rider.visual.rotation=Vector3(0,heading+PI,0)
	rider.velocity=Vector3(0,minf(rider.velocity.y,0.),0)
	_update_course()

func _fail(reason: String) -> void:
	stop()
	world._notify(reason+"   •   G / X retry on strip")

func _finish() -> void:
	if not loan or gate!=2 or stage>=3:
		return
	stop()
	stage+=1
	_update_course()
	if stage==3:
		world.progression.settle_street_activity("skate_session",1)
		world._notify("Switchback earned! Equip in Player & inventory. Save at Lantern Court.")
	else:
		world._notify("Cleared! G / X for "+COURSES[stage]+".")

func _course(before: Vector3,after: Vector3,landed: bool,impact: float) -> void:
	if elapsed>18 or absf(after.z)>3.65 or after.x>15.2 or after.x< -15.5:
		_fail("Line missed")
		return
	if gate<2:
		var mark:=gates[gate].position
		if before.x<mark.x and after.x>=mark.x:
			if absf(after.z-mark.z)>1.17 or speed<2.1 or not pushed:
				_fail("Aim between the cyan corners")
				return
			if stage==0:
				if not rider.is_on_floor():
					_fail("Keep both trucks down")
					return
				gate+=1
				_update_course()
			elif pop and airtime>.06 and after.y>1.39:
				pending=true
			else:
				_fail("Jump a board length earlier")
				return
		if landed and pending:
			if impact>5.7 or speed<2. or absf(lean)>.67 or after.x<=mark.x+.2 or absf(after.z-mark.z)>1.6:
				_fail("Land straight, release the turn")
				return
			pending=false
			gate+=1
			_update_course()
	if gate==2 and braking and rider.is_on_floor() and speed<.32:
		if after.x>=10 and after.x<=15 and absf(after.z)<1.9:
			_finish()
		elif after.x>=10:
			_fail("Stop between the gold lines")

func _pose(up: Vector3,dt: float) -> void:
	var direction:=Vector3.FORWARD.rotated(Vector3.UP,heading)
	var axle:=direction.cross(up).normalized()
	var frame:=Basis(axle,up,axle.cross(up))
	var pitch:=sin(minf(1.,airtime/.38)*TAU)*.16 if pop else 0.
	board.transform=Transform3D(frame*Basis(Vector3.RIGHT,pitch),Vector3.DOWN*.95)
	rider.visual.transform=Transform3D(board.basis*Basis(Vector3.UP,PI*.5),board.position+board.basis.y*.111)
	rider.visual.update_motion(Vector3.ZERO,true,false,false,false,dt)
	var phase: float=stance.get("push_phase")
	if not rider.is_on_floor() or braking:
		phase=0.
	elif pushing or phase>0.:
		phase+=dt*1.38
		if phase>=1.:
			phase=0.
	stance.set("push_phase",phase)
	stance.set("turn",lean)
	stance.set("tuck",.18+.34*sin(minf(1.,airtime/.4)*PI)+.14*absf(lean))
	var at:=to_local(rider.global_position)
	# Foundry deck footprint, with a one-metre deadband at the edge.
	var margin:=.5 if park_deck_audio else -.5
	park_deck_audio=absf(at.x)<18.+margin and absf(at.z)<14.+margin
	var rolling:=concrete_roll if park_deck_audio else asphalt_roll
	if wheels.stream!=rolling:
		wheels.stop()
		wheels.stream=rolling
	if wheels.stream!=null and speed>.65 and rider.is_on_floor():
		wheels.volume_db=lerpf(-26.,-11.,speed/13.)
		wheels.pitch_scale=.62+speed*.082
		if not wheels.playing:
			wheels.play()
	elif wheels.playing:
		wheels.stop()

func step(dt: float) -> void:
	if last_position.distance_squared_to(rider.global_position)>2.25:
		stop()
		return
	var before:=to_local(rider.global_position)
	var axis:=Input.get_vector("move_left","move_right","move_forward","move_backward")
	var ground:=rider.is_on_floor()
	elapsed+=dt
	if not Input.is_action_pressed("jump"):
		jump_ready=true
	lean=lerpf(lean,axis.x,1.-exp(-10.*dt))
	heading-=lean*(2.72-.102*speed)*dt*(1. if ground else .19)
	var dir:=Vector3.FORWARD.rotated(Vector3.UP,heading)
	if ground:
		var slope:=rider.get_floor_normal().dot(dir)
		var thrust:=maxf(0,-axis.y)
		pushing=thrust>.2 and speed<6.8
		pushed=pushed or thrust>.2
		braking=axis.y>.25
		var acceleration:=thrust*(7.9-speed*.34)-maxf(0,axis.y)*14.8-.55-.009*speed*speed+10.*slope
		speed=clampf(speed+acceleration*dt,0.,7.1 if loan else 13.)
		if rider.get_floor_normal().y>.91:
			last_good=rider.global_position
		if jump_ready and Input.is_action_just_pressed("jump"):
			jump_ready=false
			pop=true
			rider.velocity.y=4.85
		else:
			rider.velocity.y=0.
	else:
		rider.velocity.y-=24.*dt
	rider.velocity.x=dir.x*speed
	rider.velocity.z=dir.z*speed
	var impact:=-rider.velocity.y
	rider.move_and_slide()
	last_position=rider.global_position
	var landed:=not ground and rider.is_on_floor()
	if rider.is_on_wall():
		speed*=.36
		if loan:
			_fail("Contact broke the line")
			return
	if not rider.is_on_floor():
		airtime+=dt
		if rider.global_position.y<last_good.y-4.:
			# Recheck streamed support and body clearance before recovering.
			var space:=rider.get_world_3d().direct_space_state
			var q:=PhysicsShapeQueryParameters3D.new()
			q.exclude=[rider.get_rid()]
			q.shape=rider.get_node("CollisionShape3D").shape
			q.transform=Transform3D(Basis.IDENTITY,last_good+Vector3.UP*.08)
			if space.intersect_shape(q,1).is_empty() and not space.intersect_ray(PhysicsRayQueryParameters3D.create(last_good,last_good-Vector3.UP*1.16,1,q.exclude)).is_empty():
				rider.global_position=last_good
				rider.velocity=Vector3.ZERO
				rider.reset_physics_interpolation()
			stop()
			return
	if loan:
		_course(before,to_local(rider.global_position),landed,impact)
	if not riding:
		return
	if landed:
		if impact>7.:
			speed*=.46
		pop=false
		airtime=0.
	_pose(rider.get_floor_normal() if rider.is_on_floor() else Vector3.UP,dt)
	if speed>1. and Input.get_vector("look_left","look_right","look_up","look_down").length()<.1:
		world.yaw=lerp_angle(world.yaw,heading,1.-exp(-3.4*dt))
