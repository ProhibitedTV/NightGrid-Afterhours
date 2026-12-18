extends Node3D
## Model-space driver controls. Parent is the sprung body, never the collider.
const Cars = preload("res://scripts/road_car_catalog.gd")
const Glazing = preload("res://shaders/vehicle_glazing.gdshader")
const Instruments = preload("res://shaders/driver_instruments.gdshader")
const Faces = preload("res://assets/models/nightgrid/driver/instruments.png")
const Deck = preload("res://assets/models/nightgrid/driver/deck.png")
const Grain = preload("res://assets/models/nightgrid/driver/grain.png")
const Models = {
	Cars.KITE:[preload("res://assets/models/nightgrid/driver/kite_rs.glb"),0,"ffad41",180],
	Cars.V2:[preload("res://assets/models/nightgrid/driver/vesper_v2.glb"),1,"f3ae68",240],
	Cars.R9:[preload("res://assets/models/nightgrid/driver/cinder_r9.glb"),2,"ff4840",300],
	Cars.LX:[preload("res://assets/models/nightgrid/driver/regent_lx.glb"),3,"d9bd8e",240],
	Cars.S6:[preload("res://assets/models/nightgrid/driver/kestrel_s6.glb"),4,"50e4ca",180],
	Cars.TOR:[preload("res://assets/models/nightgrid/driver/tor_t4.glb"),5,"ff8853",200],
	Cars.RELAY:[preload("res://assets/models/nightgrid/driver/relay_c8.glb"),6,"88cef4",160],
}
static var _finishes := {}
var eye: Node3D
var wheel: Node3D
var fascia: MeshInstance3D
var motor: RefCounted
var _glass: Array[ShaderMaterial] = []
var _blades: Array[Node3D] = []
var _blade_basis: Basis
var _limit := 0.0
var _phase := 0.0
var _wheel_angle := 0.0
var _powered := false
var _elapsed := 0.0
var _clock: Node
var _model: String
var _knuckles: Array[Node3D]
var readout := Vector4.ZERO
var sweep := 0.0
var first_person := false
var _car: CharacterBody3D
var _rail: MeshInstance3D
var _optic := -1
var _lit: Material
var _unlit: Material
var stop_active := false

func fit_stop(panel: MeshInstance3D,index: int,on: Material,off: Material) -> void:
	_rail = panel
	_optic = index
	_lit = on
	_unlit = off

func fit(rig: Node3D, id: String) -> void:
	_model = id
	var body: Node3D = rig.get_node("Coachwork")
	name = "DriverStation"
	body.add_child(self)
	var source: Array = Models[id]
	var kit := (source[0] as PackedScene).instantiate() as Node3D
	add_child(kit)
	eye = kit.get_node("Eye")
	wheel = kit.get_node("Handwheel")
	fascia = kit.get_node("Fascia")
	var foot: Vector3 = kit.get_node("ScreenFoot").position
	var head: Vector3 = kit.get_node("Header").position
	var up := Vector3(0,head.y-foot.y,head.z-foot.z)
	var depth := up.length()
	up /= depth
	_blade_basis = Basis(Vector3.RIGHT,up,Vector3.RIGHT.cross(up))
	var first := kit.get_node("Blade") as Node3D
	var second := first.duplicate() as Node3D
	kit.add_child(second)
	_blades.assign([first,second])
	var standoff := .063 if id==Cars.R9 else (.018 if id==Cars.V2 else .044)
	for i in 2:
		var pivot := Vector3(foot.x*(-.85 if i==0 else -.045),foot.y,foot.z)
		_blades[i].position = pivot+up*.026-_blade_basis.z*standoff
		_blades[i].basis = _blade_basis
	# Limit the tip to the available glass height without shortening the
	# parked blades on the narrow roadster.
	var sweep_limit := asin(clampf((depth-.103)/minf(.69,foot.x*.79),.45,.984))
	_limit=sweep_limit
	if id==Cars.R9:
		motor = rig.get("_drivetrain")
		_knuckles.assign(rig.get("_steering"))
		for key in ["LiveInstrumentCluster","SteeringWheel"]:
			if body.has_node(key):
				body.get_node(key).hide()
	else:
		motor = rig.get("_motor")
		_knuckles.assign(rig.get("_steering"))
		if id==Cars.V2:
			for part in body.get_children():
				if str(part.name).begins_with("Dashboard") or str(part.name).begins_with("Steering") \
						or str(part.name).begins_with("DigitalCluster") or str(part.name).begins_with("WindshieldWiper"):
					part.hide()
	var actor := rig.get_parent()
	if actor is CharacterBody3D:
		_car = actor
		_clock = actor.get_parent().get("day_night")
		actor.set("driver_station",self)
	var variants := {}
	for part: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
		if part.mesh==null:
			continue
		for i in part.mesh.get_surface_count():
			var original := part.get_active_material(i)
			if not original:
				continue
			if original is ShaderMaterial and original.shader==Glazing:
				if not variants.has(original):
					var glass := original.duplicate() as ShaderMaterial
					glass.set_shader_parameter("sweep_base",foot)
					glass.set_shader_parameter("sweep_up",up)
					glass.set_shader_parameter("sweep_limit",sweep_limit)
					_glass.append(glass)
					variants[original] = glass
				part.set_surface_override_material(i,variants[original])
			elif kit.is_ancestor_of(part):
				var key := id+":"+original.resource_name
				if not _finishes.has(key):
					_finishes[key]=_finish(original,source)
				part.set_surface_override_material(i,_finishes[key])
		if part.name in [&"MirrorL",&"MirrorR"]:
			var lens := StandardMaterial3D.new()
			lens.albedo_color=Color("8d9fa8")
			lens.metallic=.92
			lens.roughness=.102
			for i in part.mesh.get_surface_count():
				if part.mesh.surface_get_material(i).resource_name=="Bolster":
					part.set_surface_override_material(i,lens)
					if part.name==&"MirrorL":
						_mirror=part
						_mirror_slot=i
						_lens=lens
						_mirror_offset=part.get_aabb().get_center()
			var side := 0 if part.name==&"MirrorL" else 1
			var door: Dictionary=rig.get("_doors")[side]
			part.reparent(door.get("hinge",door.get("part")),true)
		if kit.is_ancestor_of(part):
			part.visibility_range_end = 42.0
			part.visibility_range_end_margin = 6.0

func _finish(original: Material, spec: Array) -> Material:
	var label := original.resource_name
	var hue := Color(spec[2])
	if label=="Instruments":
		var tft := ShaderMaterial.new()
		tft.shader = Instruments
		for pair in [["dials",Faces],["stack",Deck],["row",spec[1]],["scale_kph",float(spec[3])],["accent",hue]]:
			tft.set_shader_parameter(pair[0],pair[1])
		return tft
	var mat := original.duplicate() as StandardMaterial3D
	if label in ["Accent","RunningStrip"]:
		mat.albedo_color=hue
	if label=="RunningStrip":
		mat.emission_enabled=true
		mat.emission=hue
		mat.emission_energy_multiplier=.45
	if label in ["Grain","Overmould","Liner","Bolster"]:
		if label=="Bolster":
			mat.albedo_color=Color("753c26") if _model in [Cars.V2,Cars.LX] else Color("272831")
		mat.normal_enabled=true
		mat.normal_texture=Grain
		mat.normal_scale=.32 if label=="Grain" else .52
		mat.uv1_scale=Vector3(39,39,1)
		mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat

# A single active feed in driver view. It shares the scene and uses its
# own short frustum. Never read pixels back to the CPU.
var _mirror: MeshInstance3D
var _lens: StandardMaterial3D
var _feed: SubViewport
var _rear: Camera3D
var _mirror_timer := 0.0
var _mirror_offset: Vector3
var _mirror_slot := -1
var mirror_frames := 0

func _start_feed() -> void:
	if DisplayServer.get_name()=="headless" or not _mirror or _feed:
		return
	_feed=SubViewport.new()
	_feed.size=Vector2i(320,164)
	_feed.render_target_update_mode=SubViewport.UPDATE_DISABLED
	_feed.positional_shadow_atlas_size=0
	_feed.mesh_lod_threshold=2.5
	_feed.gui_disable_input=true
	add_child(_feed)
	_rear=Camera3D.new()
	_rear.fov=35.0
	_rear.near=.18
	_rear.far=126.0
	_feed.add_child(_rear)
	_rear.make_current()
	var image := StandardMaterial3D.new()
	image.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	image.albedo_texture=_feed.get_texture()
	image.albedo_color=Color(.83,.9,.95)
	_mirror.set_surface_override_material(_mirror_slot,image)
	_mirror_timer=0.0
	_refresh_feed(.0)

func _refresh_feed(delta: float) -> void:
	if not _feed:
		return
	_mirror_timer-=delta
	if _mirror_timer>0.0:
		return
	_mirror_timer=1.0/15.0
	var origin := _mirror.to_global(_mirror_offset)
	var main := get_viewport().get_camera_3d()
	if mirror_frames>0 and main and not main.is_position_in_frustum(origin+global_basis.x*.115):
		return
	_rear.global_position=origin+global_basis.z*.095
	var back := (global_basis.z-global_basis.x*.31-global_basis.y*.087).normalized()
	_rear.look_at(_rear.global_position+back,global_basis.y)
	_feed.render_target_update_mode=SubViewport.UPDATE_ONCE
	mirror_frames+=1

func _stop_feed() -> void:
	if not _feed:
		return
	_mirror.set_surface_override_material(_mirror_slot,_lens)
	_feed.queue_free()
	_feed=null
	_rear=null
	mirror_frames=0

func camera_mode(inside: bool) -> void:
	if first_person==inside:
		return
	first_person=inside
	if inside:
		_start_feed()
	else:
		_stop_feed()
	for material in _glass:
		material.set_shader_parameter("inside_car",inside)

func tick(speed: float, brake: bool, occupied: bool, night: bool, film: float, dt: float) -> void:
	if not occupied and not _powered:
		return
	if first_person:
		_refresh_feed(dt)
	var damage: Vector4 = _car.get("damage_zones")
	var lit := occupied and brake and damage.y < .75
	if lit != stop_active and _optic >= 0:
		stop_active = lit
		_rail.set_surface_override_material(_optic,_lit if lit else _unlit)
	var change := occupied!=_powered
	_powered=occupied
	if not occupied:
		camera_mode(false)
		_phase=0.0
		_wheel_angle=0.0
	else:
		var average := (_knuckles[0].rotation.y+_knuckles[1].rotation.y)*.5
		_wheel_angle=move_toward(_wheel_angle,clampf(average*11.7,-TAU,TAU),dt*17.0)
	wheel.basis=Basis(Vector3.RIGHT,-.214)*Basis(Vector3.BACK,_wheel_angle)
	var previous := sweep
	if occupied and (film>.16 or _phase>0.0):
		var next := _phase+dt*lerpf(.48,1.05,film)
		_phase=0.0 if film<=.16 and next>=1.0 else fposmod(next,1.0)
	sweep=_limit*(.5-.5*cos(TAU*_phase))
	if sweep!=previous:
		for blade in _blades:
			blade.basis=_blade_basis*Basis(Vector3.BACK,sweep)
		if first_person:
			for material in _glass:
				material.set_shader_parameter("sweep_angle",sweep)
	_elapsed+=dt
	if not change and _elapsed<.032 and not brake:
		return
	_elapsed=0
	var gear := 10 if speed<-.18 else (11 if absf(speed)<.18 else int(motor.call("drive_gear")))
	var minute := floori(_clock.get("hour")*60.0)%1440
	readout=Vector4(clampf(roundf(absf(speed)*3.6),0,999),roundf(motor.call("engine_rpm")),gear,minute)
	fascia.set_instance_shader_parameter("data",readout)
	fascia.set_instance_shader_parameter("status",Vector4(float(occupied),float(brake),float(night),float(film>.16)))
