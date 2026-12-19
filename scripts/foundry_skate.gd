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
var practice := false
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
const Line = preload("res://scripts/skate_line.gd")
const Mats = preload("res://scripts/material_library.gd")
const FOOT = .95
var line := Line.new()
var rail_starts: Array[Vector3] = []
var rail_ends: Array[Vector3] = []
var rail := -1
var slide := false
var rail_sign := 1.
var departed_rail := -1
var exit_drift := 0.
var push_clock := 0.
var compression := 0.
var saved_snap := 0.
var concrete: ShaderMaterial
var teal: ShaderMaterial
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
	concrete = _concrete(Color("a8aaad"))
	teal = _concrete(Color("356b73"))
	for part in ["PumpStrip","Returns","Street","MillBar","FourRail","Inlays"]:
		_fit(models.get_node(part).mesh, part)
	for id in ["MillBar","FourRail"]:
		rail_starts.append(models.get_node(id+"Start").position)
		rail_ends.append(models.get_node(id+"End").position)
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

func _concrete(tint: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	var source := Mats.surface("PHOTO_SIDEWALK",Color.WHITE)
	material.shader = preload("res://shaders/foundry_concrete.gdshader")
	material.set_shader_parameter("base_map",source.albedo_texture)
	material.set_shader_parameter("normal_map",source.normal_texture)
	material.set_shader_parameter("arm_map",source.roughness_texture)
	material.set_shader_parameter("tint",tint)
	return material

func _fit(source: Mesh, part: String) -> void:
	var view := MeshInstance3D.new()
	view.name = part
	view.mesh = source
	view.visibility_range_end = 110.
	view.visibility_range_end_margin = 12
	for i in source.get_surface_count():
		var mat := source.surface_get_material(i) as StandardMaterial3D
		var finish: Material
		match mat.resource_name:
			"Plaster":
				finish = concrete
			"Awning":
				finish = teal
			_:
				finish = Street._finish(mat,1)
		view.set_surface_override_material(i,finish)
	add_child(view)
	if part=="Inlays":
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	collision.shape = source.create_trimesh_shape()
	body.add_child(collision)
	view.add_child(body)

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
		gates[i].visible=not practice and stage<3 and i>=gate
		gates[i].get_node("PopLine").visible=stage>0

func snapshot() -> Dictionary:
	return {"cleared":stage,"equipped":equipped,"best_line":line.best_line}

func restore(data: Dictionary) -> void:
	stop()
	line.reset()
	line.best_line=int(data.get("best_line",0))
	stage=int(data.get("cleared",0))
	equipped=stage==3 and data.get("equipped",false)
	retry=false
	_update_course()

func inventory() -> String:
	if stage==3:
		return "Switchback skateboard  •  "+("Equipped" if equipped else "In pack")+"  •  K / D-pad Right to ride  •  Best line %d"%line.best_line
	return "Foundry Skate   %d/3   •   %s   •   Best line %d"%[stage,COURSES[stage],line.best_line]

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
		var help := "RS ↓ flick • A pop • B slide • R3 manual • Triggers spin" if pad else "Space pop • ← / → flip • Ctrl slide • C manual • Z / X spin"
		if speed<.5:
			help = "LS push, carve, brake • RS down then flick • A ollie" if pad else "W push • A / D carve • S brake • Space pop • ← / → flip"
		var mode := "Practice  •  " if practice else ""
		return "%s%s  •  %d km/h  •  %s step off\n%s" % [mode,line.readout(),roundi(speed*3.6),key,help]
	if can_start():
		return "%s  %s   •   %d/3  %s   •   %s  Free practice"%["X" if pad else "G","Retry" if retry else "Start",stage+1,COURSES[stage],key]
	return ""

func begin(free_ride := false) -> void:
	if not can_start() or not rider.is_on_floor():
		return
	# A deliberate retry returns only to the marked, unobstructed start.
	var target:=to_global(Vector3(-11.,.305,-6.) if free_ride else START)+Vector3.UP*.965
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
	practice=free_ride
	loan=not practice
	retry=false
	heading=world.yaw
	_mount()
	world._snap_camera()
	if practice:
		world._notify("Practice  /  Push forward. Pop at the curved stripe to grind. Stay in the plaza.")
		return
	world._notify(COURSES[stage]+"  /  Loan board. "+("Pop at yellow, land past cyan. Brake in gold." if stage>0 else "Turn through both stripes, then hold back in gold."))

func toggle() -> void:
	if riding:
		stop()
		world._notify("Loan returned. Progress kept." if stage<3 else "Board stowed.")
		return
	if not equipped or stage!=3:
		if can_start():
			begin(true)
			return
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
	line.reset()
	push_clock=0.
	compression=0.
	departed_rail=-1
	exit_drift=0.
	saved_snap=rider.floor_snap_length
	rider.floor_snap_length=.12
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
	retry=loan or practice
	riding=false
	loan=false
	practice=false
	gate=0
	speed=0.
	lean=0.
	airtime=0.
	pending=false
	pop=false
	rail=-1
	slide=false
	rider.floor_snap_length=saved_snap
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
			if impact>6.5 or speed<2. or absf(lean)>.67 or after.x<=mark.x+.2 or absf(after.z-mark.z)>1.6:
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
	var t := clampf(airtime/Line.CATCH_TIME,0.,1.) if pop else 0.
	var angle := smoothstep(.04,.97,t)
	var lift := sin(t*PI) if pop else 0.
	var pitch := lift*.27 - .095*compression
	if line.manual:
		pitch=.20 if not line.switch_stance else -.20
	var spin := line.spin + (PI if line.switch_stance else 0.)
	if rail>=0 and slide:
		spin += PI*.5
	var stance_basis := frame*Basis(Vector3.UP,spin)
	var deck := stance_basis*Basis(Vector3.RIGHT,pitch)
	match line.trick:
		1,2:
			deck *= Basis(Vector3.FORWARD,TAU*angle*(1 if line.trick==1 else -1))
		3,4:
			deck *= Basis(Vector3.UP,PI*angle*(1 if line.trick==3 else -1))
		5:
			deck *= Basis(Vector3.UP,TAU*angle)*Basis(Vector3.FORWARD,TAU*angle)
	var feet := Vector3.DOWN*FOOT
	if line.manual:
		feet+=up*.05
	if rail>=0:
		# The capsule clears the bar, but the trucks (or underside) rest on it.
		feet -= up*(.115 if slide else .047)
	var pivot := Vector3.UP*.105
	# Rotate the deck around its concave center, independently of the torso.
	board.transform=Transform3D(deck,feet+stance_basis*pivot-deck*pivot)
	rider.visual.transform=Transform3D(stance_basis*Basis(Vector3.UP,PI*.5),feet+stance_basis.y*.111)
	stance.set("catch_lift",lift)
	rider.visual.update_motion(Vector3.ZERO,true,false,false,false,dt)
	var phase: float=stance.get("push_phase")
	if not rider.is_on_floor() or braking or rail>=0 or line.manual:
		phase=0.
	elif pushing or phase>0.:
		phase+=dt*1.38
		if phase>=1.:
			phase=0.
	stance.set("push_phase",phase)
	stance.set("turn",lean)
	stance.set("tuck",.18+.42*lift+.14*absf(lean)+.42*line.charge+.29*compression)
	var at:=to_local(rider.global_position)
	# Foundry deck footprint, with a one-metre deadband at the edge.
	var margin:=.5 if park_deck_audio else -.5
	park_deck_audio=absf(at.x)<19.+margin and at.z> -16.-margin and at.z<7.+margin
	var rolling:=concrete_roll if park_deck_audio else asphalt_roll
	if wheels.stream!=rolling:
		wheels.stop()
		wheels.stream=rolling
	if wheels.stream!=null and speed>.65 and rider.is_on_floor() and rail<0:
		wheels.volume_db=lerpf(-26.,-11.,speed/13.)
		wheels.pitch_scale=.62+speed*.082
		if not wheels.playing:
			wheels.play()
	elif wheels.playing:
		wheels.stop()

func _try_rail(before: Vector3, dir: Vector3, dt: float) -> bool:
	if not pop or loan or speed<2. or rider.velocity.y>=0. or not line.aligned():
		return false
	var next := before+rider.velocity*dt
	for i in rail_starts.size():
		if i==departed_rail:
			continue
		var span := rail_ends[i]-rail_starts[i]
		var along := Vector3(span.x,0.,span.z).normalized()
		if absf(dir.dot(along))<.90:
			continue
		var fraction := (next-rail_starts[i]).dot(along)/span.dot(along)
		if fraction<0. or fraction>1.:
			continue
		var top := rail_starts[i]+span*fraction
		var diff := next-top
		if absf(diff.dot(along.cross(Vector3.UP)))>.26 or diff.y>FOOT+.065 or diff.y<FOOT-.13:
			continue
		if airtime<Line.CATCH_TIME-.055:
			return false
		var target := top+Vector3.UP*(FOOT+.025)
		if rider.test_move(rider.global_transform,target-before):
			return false
		rider.move_and_collide(target-before)
		rail=i
		slide=Input.is_action_pressed("skate_slide")
		rail_sign=signf(dir.dot(along))
		speed*=absf(dir.dot(along))*.96
		heading=atan2(-along.x*rail_sign,-along.z*rail_sign)
		line.lock_rail(slide)
		pop=false
		airtime=0.
		return true
	return false

func _grind(dt: float, brake: float) -> void:
	var span := rail_ends[rail]-rail_starts[rail]
	var dir := span.normalized()*rail_sign
	speed=maxf(0.,speed-dt*(1.35+9.8*dir.y+brake*10.))
	var before := to_local(rider.global_position)
	var distance := clampf((before-Vector3.UP*(FOOT+.025)-rail_starts[rail]).dot(dir),-span.length(),span.length())
	var left := span.length()-distance if rail_sign>0 else -distance
	var travel := minf(speed*dt,maxf(0.,left))
	rider.velocity=dir*speed
	if rider.move_and_collide(dir*travel)!=null:
		_bail()
		return
	line.grind(travel,slide)
	if left<=travel+.001 or speed<1.:
		rail=-1
		slide=false
		rider.velocity.y=1.2
	last_position=rider.global_position
	_pose(Vector3.UP.slide(dir).normalized(),dt)
	_follow(dt)

func _bail() -> void:
	line.bail()
	rail=-1
	slide=false
	pop=false
	speed*=.28
	compression=1.
	airtime=0.
	last_position=rider.global_position

func _follow(dt: float) -> void:
	if speed>1.:
		world.yaw=lerp_angle(world.yaw,heading,1.-exp(-3.4*dt))

func step(dt: float) -> void:
	if last_position.distance_squared_to(rider.global_position)>2.25:
		stop()
		return
	var before:=to_local(rider.global_position)
	if practice and (absf(before.x)>20. or before.z< -17. or before.z>8.):
		stop()
		world._notify("Practice board returned. Start again at the west box.")
		return
	var axis:=Input.get_vector("move_left","move_right","move_forward","move_backward")
	var ground:=rider.is_on_floor() and rail<0
	elapsed+=dt
	if ground:
		departed_rail=-1
		exit_drift=0.
	compression=move_toward(compression,0.,dt*4.5)
	line.tick(dt,ground and not line.manual)
	var launch := line.sample(dt,ground or rail>=0)
	lean=lerpf(lean,axis.x,1.-exp(-10.*dt))
	if rail>=0:
		if not launch:
			_grind(dt,maxf(0.,axis.y))
			return
		departed_rail=rail
		# Pop to the chosen side. A neutral pop leaves the rail on the
		# open plaza side, keeping both trucks clear of the pipe.
		exit_drift=1.85*(signf(axis.x) if absf(axis.x)>.2 else rail_sign)
		rail=-1
		slide=false
	heading-=lean*(2.72-.102*speed)*dt*(1. if ground else .19)
	var dir:=Vector3.FORWARD.rotated(Vector3.UP,heading)
	if ground:
		var slope:=rider.get_floor_normal().dot(dir)
		var thrust:=maxf(0,-axis.y)
		pushing=thrust>.2 and speed< (6.8 if loan else 12.8)
		pushed=pushed or thrust>.2
		braking=axis.y>.25
		# Push impulses taper within each stride. Retain the marked lesson pace.
		var drive := thrust*(7.9-speed*.34)
		if not loan:
			if pushing:
				push_clock=fposmod(push_clock+dt*1.38,1.)
				drive*=1.+.68*sin(TAU*push_clock)
			else:
				push_clock=0.
		var acceleration:=drive-maxf(0,axis.y)*14.8-.55-.009*speed*speed+10.*slope
		speed=clampf(speed+acceleration*dt,0.,7.1 if loan else 13.)
		if rider.get_floor_normal().y>.91:
			last_good=rider.global_position
		rider.velocity.y=0.
	if launch:
		line.manual=false
		pop=true
		airtime=0.
		rider.velocity.y=4.85+line.power*1.28
	elif not ground:
		rider.velocity.y-=24.*dt
		if pop:
			line.rotate_air(dt)
	rider.velocity.x=dir.x*speed
	rider.velocity.z=dir.z*speed
	if exit_drift!=0.:
		rider.velocity+=dir.cross(Vector3.UP)*exit_drift
	var impact:=-rider.velocity.y
	if not ground and _try_rail(before,dir,dt):
		_grind(0.,0.)
		return
	rider.move_and_slide()
	last_position=rider.global_position
	var landed:=not ground and rider.is_on_floor()
	if rider.is_on_wall():
		if loan:
			_fail("Contact broke the line")
			return
		if pop or line.pending>0 or line.multiplier>0 or line.manual:
			_bail()
		else:
			speed*=.36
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
	var manual := not loan and rider.is_on_floor() and not rider.is_on_wall() and speed>=1.8 and absf(lean)<.75 and Input.is_action_pressed("skate_manual")
	if landed:
		if impact>9. or not line.aligned() or (pop and line.trick>0 and airtime<Line.CATCH_TIME-.04):
			manual=false
			if loan:
				_fail("Bail. Square up the board")
				return
			_bail()
		else:
			compression=clampf(impact/7.,0.,1.)
			if impact>7.:
				speed*=.65
			if manual:
				line.catch_trick()
			else:
				line.manual=false
				line.land(speed)
		pop=false
		airtime=0.
	if manual and speed>=1.8:
		line.roll_manual(before.distance_to(to_local(last_position)))
	elif line.manual and rider.is_on_floor():
		line.manual=false
		line.land(speed)
	_pose(rider.get_floor_normal() if rider.is_on_floor() else Vector3.UP,dt)
	_follow(dt)
