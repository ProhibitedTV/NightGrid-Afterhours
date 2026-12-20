extends Node3D
## Permanent authored headquarters ground floor, streamed by its city parcel.
## Only the introductory cast and mission UI are transient.
const StreamProfile = preload("res://scripts/streaming_profile.gd")
const BLOCK = Vector2i(1,-1)
const LOT = 0
const ORIGIN = Vector3(76.5,.15,-33.88)
const ENTRY = Vector3(76.5,1.30,-46.2)
const ID = "synaxis_hq"
const NAME = "SYNAXIS OMNISYSTEMS"
var _intro_canvas: CanvasLayer
var _cast: Node3D
const LOBBY_CHECKPOINT = Vector3(0,1.15,-9.0)
const STAFF_EXIT=Vector3(-8.5,1.15,4.5)
var _staff_exit_open:=false
var _lobby_light: OmniLight3D
var _lobby_active := false
var _prologue_active := false
const CreatorCast = preload("res://scripts/synaxis_creator_cast.gd")
const Staff = preload("res://scripts/synaxis_staff.gd")
const Interviews = preload("res://scripts/synaxis_interviews.gd")
const Cast = preload("res://scripts/synaxis_cast.gd")
var _staff: Dictionary = {}
var _near_staff := ""
var _staff_remark := ""
var _staff_phase := -1
const Assistant = preload("res://scripts/synaxis_assistant.gd")
const Propaganda = preload("res://scripts/synaxis_propaganda.gd")
const Brand = preload("res://scripts/synaxis_brand.gd")
const Finish = preload("res://scripts/synaxis_office_finish.gd")
const StaffSite=preload("res://scripts/synaxis_staff_core_site.gd")
const ConnectedCore=preload("res://scripts/synaxis_connected_staff_core.gd")
var _staff_core:Node3D
const FounderParking=preload("res://scripts/synaxis_founder_parking.gd")
const Radar = preload("res://scripts/hud_radar.gd")
const Arrival = preload("res://scripts/synaxis_arrival.gd")
const Restrooms = preload("res://scripts/synaxis_restrooms.gd")
const Architecture = preload("res://scripts/synaxis_architecture.gd")
const LIFT_DIRECTION_SIGN = preload("res://assets/models/nightgrid/synaxis_architecture/lift_direction_sign.glb")
const GROUND_ENVELOPE = preload("res://scenes/synaxis/ground_envelope.tscn")
const Workfloor = preload("res://scripts/synaxis_workfloor.gd")
const ExecutiveFloor = preload("res://scripts/synaxis_executive_floor.gd")
const ROOF_DATUM = ExecutiveFloor.BASE+3.65
const ROOF_MEMBRANE_THICKNESS = .075
const ROOF_PARAPET_HEIGHT = .90
const ROOF_PARAPET_THICKNESS = .24
const Basement = preload("res://scripts/synaxis_basement.gd")
var _basement:Node3D
var _executive_floor: Node3D
var _workfloors: Array[Node3D]=[]
var _active_floor:=0
const GeneratedAudio=preload("res://scripts/synaxis_generated_audio.gd")
var _ground_ambience:AudioStreamPlayer3D
var _lift_audio:AudioStreamPlayer3D
const LiftTransition=preload("res://scripts/synaxis_lift_transition.gd")
const LiftFrontage=preload("res://scripts/synaxis_lift_frontage.gd")
const LIFT_NEUTRAL_HALF_WIDTH = .12
const GroundLayout=preload("res://scripts/synaxis_ground_layout.gd")
const BreakroomArt = preload("res://scripts/synaxis_breakroom.gd")
const CampusReview = preload("res://scripts/synaxis_campus_review.gd")
const Equipment = preload("res://scripts/synaxis_equipment.gd")
var _lift_transition:CanvasLayer
var _lift_target:=0
var _restrooms: Node3D
const CUBICLE_POINT = Vector3(4.5,1.15,2.95)
var _arrival: RefCounted
var _arrival_canvas: CanvasLayer
var _arrival_caption: Label
var _arrival_skip: Label
var _arrival_surveillance: Control
var _arrival_walk_speed := 0.0
var _arrival_fade: ColorRect
var _handoff_fade: ColorRect
var _handoff_tween: Tween
var _radar: Control
var _folder: Node3D
var _folder_hand: BoneAttachment3D
var _folder_desk: Node3D
var _errand_phase := 0
var _arrival_fov := 68.0
var _gate_open := false
const GATE_TRAVEL = 1.30
const GATE_TRAVEL_SECONDS = Arrival.GATE_TRAVEL_SECONDS
var _gate_fraction := 0.0
var _gate_left: Node3D
var _gate_right: Node3D
var _gate_tween: Tween
var _badge_reader_material: StandardMaterial3D
var _gate_audio: AudioStreamPlayer3D
var _arrival_guard_tracking := false
const BADGE_LOCKED = Color("be5155")
const BADGE_GRANTED = Color("72c9a0")
var _desk_beat_played := false
var _exit_phase:=0
var _returned_kit:Node3D
var _personal_bag:Node3D
var _assistant: Node3D
var _ceo: Node3D
var _hr: Node3D
const START = Vector3(0,1.15,4.9)
const BREAKROOM_POINT = Vector3(-4.2,1.15,6.85)
var _breakroom_seen := false
const POINTS = {-2:CUBICLE_POINT,-1:Vector3(-5,1.15-Workfloor.FLOOR_HEIGHT,4),0:Vector3(-5,1.15-Workfloor.FLOOR_HEIGHT,4),2:ExecutiveFloor.CEO_GOAL+Vector3.UP*ExecutiveFloor.BASE,4:ExecutiveFloor.HR_GOAL+Vector3.UP*ExecutiveFloor.BASE,5:Vector3(5,1.15,5),6:Vector3(5,1.15,5),7:CUBICLE_POINT,8:Vector3(0,1.15,-12.32)}
const TITLES = {-2:"CORPORATE IP SECURITY / COLLECT THE FOLDER",-1:"B1 IT DEPARTMENT / DROP OFF THE FOLDER",0:"B1 IT DESK / REVIEW THE ALERT",2:"EXECUTIVE OFFICE / ATTEND BRIEFING",4:"PEOPLE EXPERIENCE / EXIT INTERVIEW",5:"RECEPTION / COLLECT FINAL NOTICE",6:"RECEPTION / RETURN LAPTOP AND BADGE",7:"DESK 04 / COLLECT PERSONAL BELONGINGS",8:"EXIT / LEAVE SYNAXIS"}
var _hint: Label
var _quest_goal: Label
var _quest_route: Label
const QuestUi = preload("res://scripts/ui_style.gd")
var _mat: Dictionary = {}

# Offline receiver collection uses exactly the public reception builder,
# without constructing the tower or loading active mission state.
var survey_public_reception_only:=false
var public_reception_sources:Array[Dictionary]=[]

func _ready() -> void:
	if survey_public_reception_only:
		_build_public_arrival()
		return
	var flags:=OS.get_cmdline_user_args()
	if has_meta("retained_campus_review") and "--synaxis-campus-preview" in flags and "--synaxis-staff-core" in flags and not "--synaxis-campus-baked" in flags:
		set_meta("staff_core_preview",true)
	var floor_mat := _material("floor",Color("b4ada1"))
	_configure_stone(floor_mat)
	var wall := Architecture.surface("Drywall")
	var desk := _material("desk",Color("242e36"))
	var accent := _material("accent",Color("b9cbd0"))
	var screen := _material("screen",Color("508f8d"),true)
	var envelope := GROUND_ENVELOPE.instantiate()
	var practicals := envelope.get_node("Shell/Practicals") as MeshInstance3D
	var diffuser := envelope.get_node("ReceptionLuminaire/Diffuser") as MeshInstance3D
	# Keep the visible lamp face within the existing bloom range. The editor's
	# higher source radiance has already been integrated into the indirect atlas.
	var lens := practicals.material_override.duplicate() as StandardMaterial3D
	lens.emission_energy_multiplier = .85
	practicals.material_override = lens
	diffuser.material_override = lens
	# Native storyboard showed the outdoor aggregate repeating across
	# the office. Reuse the existing photo-sourced architectural stone.
	# Keep receiver mesh, UV2, atlas, and baked source scene unchanged.
	var ground_floor := envelope.get_node("Shell/Floor") as MeshInstance3D
	var stone_finish := Architecture.surface("Stone").duplicate() as StandardMaterial3D
	stone_finish.albedo_color = Color("bfc2bd")
	stone_finish.normal_scale = .075
	stone_finish.uv1_triplanar = true
	stone_finish.uv1_scale = Vector3(.65,.65,.65)
	ground_floor.material_override = stone_finish
	add_child(envelope)
	_collision("Floor",Vector3(0,-.15,0),Vector3(17,.3,20))
	_collision("Ceiling",Vector3(0,3.5,0),Vector3(17,.3,20))
	for side in [-1.0,1.0]:
		_collision("FrontWall",Vector3(side*4.9,1.75,-10),Vector3(7.2,3.5,.25))
	_collision("EntranceHeader",Vector3(0,3.15,-10),Vector3(2.6,.7,.25))
	_collision("EntranceCanopy",Finish.ENTRY_CANOPY_CENTER,Finish.ENTRY_CANOPY_SIZE)
	# Street vestibule is public; a full-width security barrier separates it from the offices.
	for side in [-1.0,1.0]:
		_collision("SecurityFlank",Vector3(side*4.9,1.75,-7.65),Vector3(7.2,3.5,.24))
	_collision("SecurityGate",Vector3(0,1.4,-7.65),Vector3(2.6,2.8,.25))
	_collision("SecurityHeader",Vector3(0,3.15,-7.65),Vector3(2.6,.7,.25))
	_plaque("BADGE ACCESS",Vector3(0,3.02,-7.793),PI,Vector2(1.40,.25))
	Architecture.brand_wall(self,"EntranceBrand",Vector3(0,2.94,-10.12),.62)
	# Fixed upper-floor shell, not a second generic building intersecting the office.
	_solid("TowerCore",Vector3(0,32.85,0),Vector3(17,29.2,20),_material("glass",Color("354c60")))
	var span_started := StreamProfile.begin()
	_opaque_shell_batch = "--glassline-hq-shell-batches" in OS.get_cmdline_user_args() and not has_meta("staff_core_preview")
	_build_workfloor_shell(wall,floor_mat)
	StreamProfile.end(span_started, "synaxis_hq_workfloor_shell")
	if has_meta("staff_core_preview"):
		_staff_core=ConnectedCore.new()
		_staff_core.name="EastStaffCore"
		_staff_core.set("levels",StaffSite.LAST-StaffSite.FIRST)
		_staff_core.set("enclose_roof",true)
		_staff_core.position=StaffSite.ORIGIN
		_staff_core.rotation.y=StaffSite.YAW
		add_child(_staff_core)
	var parking:=FounderParking.new()
	parking.name="FounderParking"
	add_child(parking)
	# The curtain-wall batch owns all exterior spandrels at the slab datum.
	span_started = StreamProfile.begin()
	_build_roof_envelope()
	_flush_opaque_shell()
	_opaque_shell_batch = false
	StreamProfile.end(span_started, "synaxis_hq_roof_envelope")
	Brand.wall_logo(self,"TowerBrandFront",Vector3(0,48.2,-10.24),PI,11.8)
	Brand.wall_logo(self,"TowerBrandRear",Vector3(0,48.2,10.24),0.0,11.8)
	_collision("SouthWall",Vector3(0,1.75,10),Vector3(17,3.5,.25))
	_collision("WestWallNorth",Vector3(-8.5,1.75,-3.25),Vector3(.25,3.5,13.5))
	_collision("WestWallSouth",Vector3(-8.5,1.75,7.75),Vector3(.25,3.5,4.5))
	_collision("StaffExitHeader",Vector3(-8.5,3.05,4.5),Vector3(.25,.90,2.0))
	_solid("StaffExitDoor",Vector3(-8.5,1.30,4.5),Vector3(.16,2.60,2.0),desk)
	_visual("StaffExitFrameNorth",Vector3(-8.5,1.30,3.48),Vector3(.29,2.60,.10),accent)
	_visual("StaffExitFrameSouth",Vector3(-8.5,1.30,5.52),Vector3(.29,2.60,.10),accent)
	_plaque("STAFF EXIT / PARKING",Vector3(-8.357,2.85,4.5),PI/2,Vector2(1.72,.24))
	_plaque("STAFF ACCESS",Vector3(-8.643,2.85,4.5),-PI/2,Vector2(1.25,.24))
	_visual("StaffExitReader",Vector3(-8.66,1.18,3.25),Vector3(.065,.18,.12),screen)
	_collision("EastWall",Vector3(8.5,1.75,0),Vector3(.25,3.5,20))
	# Leave a physical turning vestibule behind the security gate.
	var partition_length: float=Arrival.PARTITION_FAR_Z-Arrival.PARTITION_NEAR_Z
	_collision("ExecutivePartition",Vector3(0,1.5,Arrival.PARTITION_NEAR_Z+partition_length*.5),Vector3(.18,3.0,partition_length))
	_build_lobby(accent)
	span_started = StreamProfile.begin()
	_build_public_arrival()
	StreamProfile.end(span_started, "synaxis_hq_public_arrival")
	span_started = StreamProfile.begin()
	_build_office_details(desk,accent,screen)
	StreamProfile.end(span_started, "synaxis_hq_office_details")
	span_started = StreamProfile.begin()
	_build_breakroom()
	StreamProfile.end(span_started, "synaxis_hq_breakroom")
	span_started = StreamProfile.begin()
	_build_ground_wayfinding(wall,accent)
	StreamProfile.end(span_started, "synaxis_hq_ground_wayfinding")
	span_started = StreamProfile.begin()
	_build_corporate_relics(desk,accent,screen)
	StreamProfile.end(span_started, "synaxis_hq_relics")
	_restrooms=Restrooms.new()
	_restrooms.name="Restrooms"
	_restrooms.position=Restrooms.OFFSET
	add_child(_restrooms)
	var propaganda := Propaganda.new()
	propaganda.name="CorporatePropaganda"
	add_child(propaganda)
	_collision("Workstation",GroundLayout.RECORDS_CENTER+Vector3.UP*GroundLayout.RECORDS_DESK.y*.5,GroundLayout.RECORDS_DESK)
	_collision("ExecutiveDesk",Vector3(5,.54,-5.4),Vector3(3.8,1.08,1.0))
	_collision("HRDesk",Vector3(-5,.54,-5.4),Vector3(2.7,1.08,1.0))
	_collision("ReceptionDesk",Vector3(5,.54,6.5),Vector3(3,1.08,.9))
	var finish := Finish.new()
	finish.name = "ArchitecturalFinish"
	add_child(finish)
	_build_gate_leaves(finish)
	_collision("EmployeeCubicle",GroundLayout.DESK_04_CENTER+Vector3.UP*GroundLayout.DESK_04.y*.5,GroundLayout.DESK_04)
	for i in GroundLayout.ANALYST_CENTERS.size():
		var at: Vector3 = GroundLayout.ANALYST_CENTERS[i]
		_collision("AnalystDesk%d"%i,at+Vector3.UP*GroundLayout.ANALYST_DESK.y*.5,GroundLayout.ANALYST_DESK)
		_collision("AnalystChair%d"%i,at+GroundLayout.ANALYST_CHAIR_OFFSET+Vector3.UP*.47,Vector3(.60,.94,.60))
	_solid("AnalystDivider",GroundLayout.ANALYST_DIVIDER_CENTER,GroundLayout.ANALYST_DIVIDER_SIZE,Architecture.surface("Fabric"))

	_solid("CubicleDivider",Vector3(5.33,.65,1.7),Vector3(.065,1.30,.90),_material("cubicle_fabric",Color("606d71")))
	_plaque("IP SECURITY / 04",Vector3(5.285,1.12,1.7),-.5*PI,Vector2(.78,.18))
	_folder_desk = _make_folder()
	_folder_desk.position = Vector3(4.05,GroundLayout.DESK_04.y+.006,1.93)
	add_child(_folder_desk)
	_folder_desk.hide()
	_build_exit_props(desk,accent,screen)
	_visual("ExitBox",Vector3(5,1.25,6.5),Vector3(.42,.34,.4),_material("cardboard",Color("a88a63")))
	# Local pools of light instead of four overlapping omnidirectional washes.
	for z in [-7.5,-2.5,2.5,7.5]:
		for x in [-3.7,3.7]:
			if x > 0 and z > 5:
				_build_reception_light(Vector3(x,3.294,z))
				continue
			var light:=SpotLight3D.new()
			light.name="OfficeDownlight"
			light.position=Vector3(x,3.14,z)
			light.rotation.x=-PI/2
			light.spot_range=7.0
			light.spot_angle=58.0
			light.spot_attenuation=1.1
			light.light_color=Color("fff0da")
			light.light_energy=.85
			light.light_specular=.30
			light.light_bake_mode=Light3D.BAKE_DISABLED
			# Bound shadow passes to four, irrespective of decorative fixtures.
			light.shadow_enabled=(x<0.0)==(z<0.0)
			add_child(light)
	Architecture.brand_wall(self,"ReceptionBrand",Vector3(5.2,2.40,9.825))
	Architecture.nameplate(self,"VisitorDirectory","VISITOR ACCESS\nBADGE CHECK   /   RECEPTION",Vector3(-2.61,2.18,-9.85),0.0,Vector2(1.92,.43))
	Brand.wall_logo(self,"ExecutiveMark",Vector3(8.30,2.75,-5.9),-PI/2,.72,false,true)
	Brand.wall_logo(self,"ExitCartonMark",Vector3(5,1.25,6.285),PI,.22)
	_plaque("THINK OUTSIDE THE BOX\nBOX SOLD SEPARATELY",Vector3(-8.31,2.58,2.25),PI/2,Vector2(1.45,.38))
	_plaque("PEOPLE EXPERIENCE",Vector3(-8.31,2.94,-5.0),PI/2,Vector2(1.7,.24))
	_plaque("EXECUTIVE AFFAIRS",Vector3(8.31,2.94,-4.9),-PI/2,Vector2(1.7,.24))
	_plaque("RECEPTION / EXIT PROCESSING",Vector3(5.2,2.05,9.81),PI,Vector2(2.40,.26))
	if has_meta("retained_campus_review"):
		_plaque("EMPLOYEE SERVICES",Vector3(8.31,2.98,4.50),-PI/2,Vector2(2.18,.24))
	else:
		_plaque("ELEVATORS / B1 IT + OFFICES",Vector3(8.31,2.64,4.25),-PI/2,Vector2(2.3,.30))
	var overhead := Architecture.assembly(self,"LobbyLiftDirection",LIFT_DIRECTION_SIGN,Vector3(2.15,2.86,3.66),PI)
	Architecture.inscription(overhead,"←  RECEPTION      LIFTS  →",Vector3(0,0,.068),Vector2(2.22,.155))
	Architecture.inscription(overhead,"←  STAFF EXIT      SECURITY  ↑",Vector3(0,0,-.068),Vector2(2.22,.155)).rotation.y=PI
	_plaque("STAFF EXIT",Vector3(-8.34,2.89,4.50),PI/2,Vector2(1.21,.23))
	var canvas := CanvasLayer.new()
	_intro_canvas = canvas
	canvas.layer = 5
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.position = Vector2(24,24)
	panel.custom_minimum_size = Vector2(420,0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(panel)
	_hint = Label.new()
	_hint.add_theme_font_size_override("font_size",20)
	panel.add_child(_hint)
	var tracker := PanelContainer.new()
	tracker.name="QuestTracker"
	tracker.anchor_left=1.0
	tracker.anchor_right=1.0
	tracker.offset_left=-414.0
	tracker.offset_right=-24.0
	tracker.offset_top=24.0
	tracker.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tracker.add_theme_stylebox_override("panel",QuestUi.card(.86,12))
	canvas.add_child(tracker)
	var stack := VBoxContainer.new()
	stack.mouse_filter=Control.MOUSE_FILTER_IGNORE
	tracker.add_child(stack)
	var heading := Label.new()
	heading.text="CHAPTER ONE / EXECUTIVE PRIVILEGE"
	heading.add_theme_font_size_override("font_size",14)
	heading.add_theme_color_override("font_color",QuestUi.MUTED)
	heading.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_child(heading)
	_quest_goal=Label.new()
	_quest_goal.name="CurrentGoal"
	_quest_goal.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_quest_goal.add_theme_font_size_override("font_size",20)
	_quest_goal.add_theme_color_override("font_color",QuestUi.ACCENT)
	_quest_goal.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_child(_quest_goal)
	_quest_route=Label.new()
	_quest_route.name="GoalRoute"
	_quest_route.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_quest_route.add_theme_font_size_override("font_size",16)
	_quest_route.add_theme_color_override("font_color",QuestUi.TEXT)
	_quest_route.mouse_filter=Control.MOUSE_FILTER_IGNORE
	stack.add_child(_quest_route)
	_radar = Radar.new()
	_radar.name = "OfficeRadar"
	_radar.anchor_top = 1.0
	_radar.anchor_bottom = 1.0
	_radar.offset_left = 24.0
	_radar.offset_right = 264.0
	_radar.offset_top = -264.0
	_radar.offset_bottom = -24.0
	_radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(_radar)
	_ground_ambience=GeneratedAudio.emitter(self,"office_air",Vector3(0,1,1),-22.0,16.0,true)
	_lift_audio=GeneratedAudio.emitter(self,"lift_chime",Vector3(0,1.2,5),-13.0,8.0)
	_build_arrival_canvas()
	_lift_transition=LiftTransition.new()
	_lift_transition.name="LiftTransition"
	add_child(_lift_transition)
	set_stage(0)
	_intro_canvas.hide()
	# Ground-floor furniture and collision remain; stage lighting is local.
	for light in find_children("*","Light3D",true,false):
		light.hide()

func _build_exit_props(desk:Material,accent:Material,screen:Material) -> void:
	_returned_kit=Node3D.new()
	_returned_kit.name="ReturnedCompanyEquipment"
	_returned_kit.position=Vector3(4.55,1.10,6.34)
	add_child(_returned_kit)
	# Meshes authored here, parented to the return tray for atomic visibility.
	_exit_prop(_returned_kit,"LaptopBase",Vector3.ZERO,Vector3(.32,.034,.23),desk)
	_exit_prop(_returned_kit,"LaptopLid",Vector3(0,.027,0),Vector3(.32,.018,.23),accent)
	_exit_prop(_returned_kit,"Badge",Vector3(.27,.016,0),Vector3(.10,.025,.072),accent)
	_exit_prop(_returned_kit,"BadgeStripe",Vector3(.27,.030,-.023),Vector3(.095,.005,.02),screen)
	_returned_kit.hide()
	_personal_bag=Node3D.new()
	_personal_bag.name="PersonalBelongings"
	_personal_bag.position=Vector3(4.84,GroundLayout.DESK_04.y+.07,1.84)
	add_child(_personal_bag)
	var cloth:=_material("personal_bag",Color("5b5d60"))
	_exit_prop(_personal_bag,"FoldedClothing",Vector3.ZERO,Vector3(.32,.14,.25),cloth)
	_exit_prop(_personal_bag,"FoldedShirt",Vector3(0,.075,0),Vector3(.29,.05,.22),accent)
	_exit_prop(_personal_bag,"PersonalNotebook",Vector3(-.20,-.035,0),Vector3(.13,.025,.19),desk)
	_personal_bag.hide()

func _exit_prop(parent:Node3D,id:String,at:Vector3,size:Vector3,mat:Material) -> void:
	var instance:=MeshInstance3D.new()
	instance.name=id
	var mesh:=BoxMesh.new()
	mesh.size=size
	instance.mesh=mesh
	instance.material_override=mat
	instance.position=at
	parent.add_child(instance)

func begin_exit(at:Vector3) -> bool:
	if not _prologue_active or _exit_phase!=0 or not reachable(5,at):
		return false
	_exit_phase=1
	_set_staff_exit(false)
	set_stage(6)
	return true

func exit_active() -> bool:
	return _exit_phase>0

func exit_ready(at:Vector3) -> bool:
	return _exit_phase==3 and at.is_finite() and at.distance_to(point(8))<1.8

func try_exit_step(player:CharacterBody3D) -> bool:
	if _exit_phase==1 and reachable(6,player.global_position):
		_returned_kit.show()
		_personal_bag.show()
		_exit_phase=2
		player.call("play_visual_action",&"interact")
		set_stage(7)
		return true
	if _exit_phase==2 and reachable(7,player.global_position):
		_personal_bag.hide()
		player.get("visual").call("set_corporate_attire",false)
		player.call("play_visual_action",&"interact")
		_exit_phase=3
		_set_gate_open(true,true)
		set_stage(8)
		return true
	return false

# The roof sits above the executive ceiling slab, not through its room.
# A closed parapet and coping give the future mechanical equipment a
# credible mounting envelope. Roof access remains out of scope.
func _build_roof_envelope() -> void:
	var concrete := Architecture.surface("Concrete")
	var metal := Architecture.surface("LiftSteel")
	var membrane := _material("roof_membrane",Color("525759"))
	var deck_top := ROOF_DATUM+ROOF_MEMBRANE_THICKNESS
	_visual("RoofMembrane",Vector3(0,ROOF_DATUM+ROOF_MEMBRANE_THICKNESS*.5,0),Vector3(17,ROOF_MEMBRANE_THICKNESS,20),membrane)
	for side in [-1.0,1.0]:
		var suffix := "NorthWest" if side<0.0 else "SouthEast"
		var y := deck_top+ROOF_PARAPET_HEIGHT*.5
		_visual("RoofParapetEnd"+suffix,Vector3(0,y,side*9.88),Vector3(17,ROOF_PARAPET_HEIGHT,ROOF_PARAPET_THICKNESS),concrete)
		_visual("RoofParapetSide"+suffix,Vector3(side*8.38,y,0),Vector3(ROOF_PARAPET_THICKNESS,ROOF_PARAPET_HEIGHT,19.52),concrete)
		var coping_y := deck_top+ROOF_PARAPET_HEIGHT+.035
		_visual("RoofCopingEnd"+suffix,Vector3(0,coping_y,side*9.88),Vector3(17.08,.07,.32),metal)
		_visual("RoofCopingSide"+suffix,Vector3(side*8.38,coping_y,0),Vector3(.32,.07,19.44),metal)
	# Retain the existing physical ceiling as the only roof collision.
	# No roof access, rooftop interaction or unapproved mechanical assets.

func _build_workfloor_shell(wall: Material,floor_mat: Material) -> void:
	for level in range(1,Workfloor.FLOOR_COUNT+1):
		var base:=level*Workfloor.FLOOR_HEIGHT
		# Ground ceiling already serves as level 1's floor slab.
		if level>1:
			_solid("UpperSlab",Vector3(0,base-.15,0),Vector3(17,.3,20),floor_mat)
		for side in [-1.0,1.0]:
			if side>0 and has_meta("staff_core_preview"):
				var segment:=0
				for span:Vector2 in StaffSite.spans(0,20):
					_solid("UpperSideJamb%d_%d"%[level,segment],Vector3(8.5,base+1.675,(span.x+span.y)*.5),Vector3(.25,3.35,span.y-span.x),wall)
					segment+=1
				_solid("UpperSideHeader%d"%level,Vector3(8.5,base+(3.35+StaffSite.PORTAL_HEIGHT)*.5,(StaffSite.PORTAL_MIN+StaffSite.PORTAL_MAX)*.5),Vector3(.25,3.35-StaffSite.PORTAL_HEIGHT,StaffSite.PORTAL_MAX-StaffSite.PORTAL_MIN),wall)
			else:
				_solid("UpperSide",Vector3(side*8.5,base+1.675,0),Vector3(.25,3.35,20),wall)
			_solid("UpperEnd",Vector3(0,base+1.675,side*10),Vector3(17,3.35,.25),wall)
	# Seal the gap between level four walls and the retained upper core.
	_solid("WorkfloorCap",Vector3(0,(Workfloor.FLOOR_COUNT+1)*Workfloor.FLOOR_HEIGHT-.15,0),Vector3(17,.3,20),floor_mat)
	# Crown suite sits at the top of the retained exterior tower core.
	var top:=ExecutiveFloor.BASE
	_solid("CrownSuiteSlab",Vector3(0,top-.15,0),Vector3(17,.3,20),floor_mat)
	_solid("CrownSuiteCeiling",Vector3(0,top+3.5,0),Vector3(17,.3,20),wall)
	_solid("CrownWest",Vector3(-8.5,top+1.675,0),Vector3(.25,3.35,20),wall)
	for side in [-1.0,1.0]:
		_solid("CrownEnd",Vector3(0,top+1.675,side*10),Vector3(17,3.35,.25),wall)
	_solid("CrownEastUtility",Vector3(8.5,top+1.675,4.65),Vector3(.25,3.35,10.7),wall)
	# Real transparent glazing on the skyline side, leaving a full-height terrace doorway.
	var clear:=StandardMaterial3D.new()
	clear.albedo_color=Color(.53,.69,.74,.17)
	clear.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	clear.roughness=.15
	for interval in [Vector2(-10,-5),Vector2(-3,-.7)]:
		var bounds:Vector2=interval
		_solid("CrownWindow",Vector3(8.5,top+1.675,(bounds.x+bounds.y)*.5),Vector3(.10,3.35,bounds.y-bounds.x),clear)
	_solid("CrownDoorHeader",Vector3(8.5,top+3.07,-4),Vector3(.25,.56,2),wall)
	var frame:=_material("crown_mullion",Color("59666a"))
	for z in [-9.95,-7.5,-5.05,-2.95,-.75]:
		_visual("CrownMullion",Vector3(8.5,top+1.675,z),Vector3(.19,3.35,.08),frame)
	for interval in [Vector2(-10,-5),Vector2(-3,-.7)]:
		var bounds:Vector2=interval
		for y in [.07,3.29]:
			_visual("CrownWindowFrame",Vector3(8.5,top+y,(bounds.x+bounds.y)*.5),Vector3(.18,.10,bounds.y-bounds.x),frame)
	_visual("CrownDoorThreshold",Vector3(8.5,top+.018,-4),Vector3(.30,.036,2.0),frame)
	_solid("CrownTerraceSlab",Vector3(9.85,top-.15,-5),Vector3(2.7,.3,7.4),floor_mat)
	# Outside the terrace extent, retain a barrier to prevent stepping into the void.
	_collision("CrownCornerGuard",Vector3(8.5,top+1.675,-9.35),Vector3(.10,3.35,1.3))
	var lift:=LiftFrontage.new()
	lift.name="LiftFrontage"
	lift.floor_label="G"
	lift.up_label="UP / OFFICES"
	lift.down_label="DOWN / B1 IT"
	add_child(lift)
	var utility := Architecture.surface("Concrete")
	_solid("BasementSlab",Vector3(0,-Workfloor.FLOOR_HEIGHT-.15,0),Vector3(17,.3,20),utility)
	for side in [-1.0,1.0]:
		_solid("BasementSide",Vector3(side*8.5,-Workfloor.FLOOR_HEIGHT+1.675,0),Vector3(.25,3.35,20),utility)
		_solid("BasementEnd",Vector3(0,-Workfloor.FLOOR_HEIGHT+1.675,side*10),Vector3(17,3.35,.25),utility)

func _ensure_workfloors() -> void:
	if not _workfloors.is_empty():
		return
	for level in range(1,Workfloor.FLOOR_COUNT+1):
		var deck:=Workfloor.new()
		deck.level=level
		deck.staff_core_preview=has_meta("staff_core_preview")
		deck.name="Workfloor%d" % level
		deck.position.y=level*Workfloor.FLOOR_HEIGHT
		add_child(deck)
		_workfloors.append(deck)
	_basement=Basement.new()
	_basement.name="BasementIT"
	_basement.position.y=-Workfloor.FLOOR_HEIGHT
	add_child(_basement)
	_executive_floor=ExecutiveFloor.new()
	_executive_floor.name="ExecutiveFloor"
	_executive_floor.position.y=ExecutiveFloor.FLOOR*Workfloor.FLOOR_HEIGHT
	add_child(_executive_floor)

func executive_floor_stats() -> Dictionary:
	return _executive_floor.call("executive_stats") if is_instance_valid(_executive_floor) else {}

func workfloor_stats() -> Array[Dictionary]:
	var results: Array[Dictionary]=[]
	for deck in _workfloors:
		results.append(deck.call("get_floor_stats"))
	return results

func _select_floor(level: int) -> void:
	_active_floor=clampi(level,Basement.FLOOR,ExecutiveFloor.FLOOR)
	if is_instance_valid(_staff_core):
		_staff_core.call("set_active_landing",_active_floor-StaffSite.FIRST if _prologue_active and _active_floor>=StaffSite.FIRST and _active_floor<=StaffSite.LAST else -1)
	GeneratedAudio.activate(_ground_ambience,_prologue_active and _active_floor==0)
	var campus_lights := get_node_or_null("RetainedCampusReview/CampusLighting")
	if campus_lights!=null:
		campus_lights.call("set_occupied",_prologue_active and _active_floor==0)
	for child in get_children():
		if child is Light3D:
			child.visible=_prologue_active and _active_floor==0
	# Opaque slabs and lift transitions separate these contents visually.
	# Visibility does not disable the existing collision or room anchors.
	for i in _workfloors.size():
		var occupied := _prologue_active and _active_floor == i + 1
		_workfloors[i].visible = occupied
		_workfloors[i].call("set_occupied", occupied)
	if is_instance_valid(_executive_floor):
		var occupied := _prologue_active and _active_floor == ExecutiveFloor.FLOOR
		_executive_floor.visible = occupied
		_executive_floor.call("set_occupied", occupied)
	if is_instance_valid(_basement):
		var occupied := _prologue_active and _active_floor == Basement.FLOOR
		_basement.visible = occupied
		_basement.call("set_occupied", occupied)
	var breakroom := get_node_or_null("BreakroomArt") as Node3D
	if breakroom != null:
		breakroom.visible = _active_floor == 0
	var baked_fitout := get_node_or_null("GroundEnvelope/BreakroomFitout") as Node3D
	if baked_fitout != null:
		baked_fitout.visible = _active_floor == 0
	for id in _staff:
		var actor:Node3D=_staff[id]
		var occupied:bool=_prologue_active and _active_floor==staff_floor(id)
		actor.visible=occupied
		actor.process_mode=Node.PROCESS_MODE_ALWAYS if occupied else Node.PROCESS_MODE_DISABLED
		if not occupied:
			actor.call("attend",Vector3.ZERO,false)
	if is_instance_valid(_assistant):
		_assistant.visible=_prologue_active and _active_floor==ExecutiveFloor.FLOOR
		_assistant.process_mode=Node.PROCESS_MODE_ALWAYS if _assistant.visible else Node.PROCESS_MODE_DISABLED

func tick_staff_core(at:Vector3) -> void:
	if not is_instance_valid(_staff_core) or not _prologue_active or arrival_active() or lift_active() or exit_active():
		return
	var level:=StaffSite.landing_floor(to_local(at))
	if level>=StaffSite.FIRST and absi(level-_active_floor)==1:
		_select_floor(level)

func _within_lift_landing(local: Vector3) -> bool:
	# Entire marked call area; the same bounds govern route copy and presses.
	return local.is_finite() and absf(local.y-(_active_floor*Workfloor.FLOOR_HEIGHT+1.15))<=.8 and local.z>=4.15 and local.z<=5.85 and absf(local.x)<=1.65

func lift_direction(at: Vector3) -> int:
	if not _prologue_active or _arrival!=null or lift_active() or exit_active():
		return 0
	var local:=to_local(at)
	if not _within_lift_landing(local):
		return 0
	if local.x < -LIFT_NEUTRAL_HALF_WIDTH and _active_floor<ExecutiveFloor.FLOOR:
		return 1
	if local.x > LIFT_NEUTRAL_HALF_WIDTH and _active_floor>Basement.FLOOR:
		return -1
	return 0

func lift_destination(direction:int) -> int:
	if direction>0 and _active_floor==Workfloor.FLOOR_COUNT:
		return ExecutiveFloor.FLOOR
	if direction<0 and _active_floor==ExecutiveFloor.FLOOR:
		return Workfloor.FLOOR_COUNT
	return clampi(_active_floor+direction,Basement.FLOOR,ExecutiveFloor.FLOOR)

func floor_title(level:int) -> String:
	if level==Basement.FLOOR:
		return "B1 IT"
	if level==0:
		return "GROUND / LOBBY"
	if level==ExecutiveFloor.FLOOR:
		return "14 / EXECUTIVE LEADERSHIP"
	return "%d / %s" % [level+1,Workfloor.DEPARTMENTS[level-1]]

func try_office_service(at:Vector3) -> bool:
	if not _prologue_active or _active_floor<1 or _active_floor>Workfloor.FLOOR_COUNT:
		return false
	var service:=_workfloors[_active_floor-1].get_node_or_null("OfficeServices")
	return is_instance_valid(service) and bool(service.call("interact",at))

## Keep physical up/down call mats, but choose any served floor in that
## direction. The neutral space opens both directions.
func lift_selector_available(at: Vector3) -> bool:
	if not _prologue_active or _arrival!=null or lift_active() or exit_active():
		return false
	var local := to_local(at)
	return _within_lift_landing(local) and (absf(local.x)<=LIFT_NEUTRAL_HALF_WIDTH or lift_direction(at)!=0)

func lift_options(at: Vector3, stage: int) -> Array[Dictionary]:
	var rows: Array[Dictionary]=[]
	if not lift_selector_available(at):
		return rows
	var direction := lift_direction(at)
	var served: Array[int]=[Basement.FLOOR,0]
	for level in range(1,Workfloor.FLOOR_COUNT+1):
		served.append(level)
	served.append(ExecutiveFloor.FLOOR)
	var goal := objective_floor(stage)
	for level in served:
		if level==_active_floor:
			continue
		if direction>0 and level<_active_floor or direction<0 and level>_active_floor:
			continue
		rows.append({"floor":level,"title":floor_title(level),"recommended":POINTS.has(stage) and level==goal})
	return rows

func try_lift(player: CharacterBody3D) -> bool:
	var direction:=lift_direction(player.global_position)
	if direction==0:
		return false
	return try_lift_to(player,lift_destination(direction))

func try_lift_to(player: CharacterBody3D, destination: int, stage: int = -2) -> bool:
	var allowed := false
	for row in lift_options(player.global_position,stage):
		if int(row["floor"])==destination:
			allowed=true
			break
	if not allowed:
		return false
	_lift_target=destination
	player.set("input_blocked",true)
	player.velocity=Vector3.ZERO
	_intro_canvas.hide()
	_lift_transition.call("begin",_active_floor,_lift_target,floor_title(_lift_target),str(TITLES.get(stage,"")))
	return true

func lift_active() -> bool:
	return is_instance_valid(_lift_transition) and bool(_lift_transition.get("active"))

# Returns true only on the frame in which the hidden relocation occurs.
func tick_lift(delta:float,player:CharacterBody3D) -> bool:
	if not lift_active():
		return false
	var doors_opening:bool=_lift_transition.call("advance",delta)
	var moved:=false
	if _lift_transition.call("transfer_ready"):
		_select_floor(_lift_target)
		player.global_position=to_global(Vector3(0,_active_floor*Workfloor.FLOOR_HEIGHT+1.15,Workfloor.LIFT.y))
		player.velocity=Vector3.ZERO
		_lift_transition.set("transferred",true)
		moved=true
	if doors_opening and is_instance_valid(_lift_audio):
		_lift_audio.position.y=_active_floor*Workfloor.FLOOR_HEIGHT+1.2
		_lift_audio.play()
	if _lift_transition.call("complete"):
		_lift_transition.call("reset")
		player.set("input_blocked",false)
		_intro_canvas.show()
	return moved

# Acoustic zones share the physical campus coordinates. Parking and the
# executive terrace are outdoors; an elevator ride is enclosed even while
# its staged transfer changes floors.
static func acoustic_zone(local:Vector3,level:int,parking_open:bool,in_lift:bool) -> String:
	if not local.is_finite():
		return ""
	if in_lift:
		return "SYNAXIS_LIFT"
	var relative_y:=local.y-level*Workfloor.FLOOR_HEIGHT
	if relative_y<-.3 or relative_y>3.35:
		return ""
	if level==0:
		if absf(local.x)<=8.5 and local.z>=-10.0 and local.z< -7.65:
			return "SYNAXIS_LOBBY"
		var washroom:=local-Restrooms.OFFSET
		if absf(washroom.x)<2.35 and washroom.z>6.25 and washroom.z<9.76:
			return "SYNAXIS_FACILITIES"
		if GroundLayout.in_breakroom(local):
			return "SYNAXIS_FACILITIES"
		if absf(local.x)<=8.5 and local.z>=-7.65 and local.z<=10.0:
			return "SYNAXIS_OFFICE"
		if parking_open and within_chapter_bounds(local,0,true,false):
			return "SYNAXIS_PARKING"
		return ""
	if level==ExecutiveFloor.FLOOR and local.x>8.5 and within_chapter_bounds(local,level,false,false):
		return "SYNAXIS_PARKING"
	if not (absf(local.x)<=8.5 and absf(local.z)<=10.0):
		return ""
	if level==Basement.FLOOR:
		return "SYNAXIS_BASEMENT"
	if level==ExecutiveFloor.FLOOR:
		return "SYNAXIS_EXECUTIVE"
	if level>=1 and level<=Workfloor.FLOOR_COUNT:
		return "SYNAXIS_CARPET" if absf(local.x)<=8.275 and absf(local.z)<=9.825 else "SYNAXIS_OFFICE"
	return ""

func acoustic_room(at:Vector3) -> String:
	var local := to_local(at)
	if is_instance_valid(_staff_core) and StaffSite.contains(local):
		return "SYNAXIS_OFFICE"
	if has_meta("retained_campus_review") and _active_floor==0 and not lift_active() and local.is_finite() and local.y>=-.3 and local.y<=3.35:
		var point := Vector2(local.x,local.z)
		if CampusReview.BREAKROOM_BOUNDS.has_point(point):
			return "SYNAXIS_FACILITIES"
		if Rect2(8.4,-8.5,20.1,31.5).has_point(point):
			return "SYNAXIS_OFFICE"
	return acoustic_zone(local,_active_floor,_staff_exit_open,lift_active())

func recovery_floor() -> float:
	return global_position.y+_active_floor*Workfloor.FLOOR_HEIGHT-2.0

# Keep optional parking and terrace exploration, but do not allow the
# active chapter to spill into the unrestricted city. This is a secondary
# safety net behind the physical shell, not a substitute for collision art.
static func within_chapter_bounds(local:Vector3,level:int,parking_open:bool,exit_unlocked:bool) -> bool:
	if not local.is_finite():
		return false
	var relative_y:=local.y-level*Workfloor.FLOOR_HEIGHT
	if relative_y < -2.0 or relative_y > 3.5:
		return false
	if level!=0 and level!=Basement.FLOOR and level!=ExecutiveFloor.FLOOR and (level<1 or level>Workfloor.FLOOR_COUNT):
		return false
	if level==0:
		if absf(local.x)<=8.6 and local.z>=-7.8 and local.z<=10.1:
			return true
		# The only ground-floor street exit is the completed offboarding route.
		if exit_unlocked and absf(local.x)<=1.6 and local.z>=-14.2 and local.z<=-7.6:
			return true
		# Bounded west walkway from the staff door and rear founder forecourt.
		# Preserve the guard and employee parking visit, not the entire city.
		if parking_open:
			if local.x>=-10.3 and local.x<=-8.3 and local.z>=3.3 and local.z<=25.9:
				return true
			if local.x>=-10.3 and local.x<=8.0 and local.z>=9.8 and local.z<=25.9:
				return true
		return false
	if absf(local.x)<=8.6 and absf(local.z)<=10.1:
		return true
	return level==ExecutiveFloor.FLOOR and local.x>=8.4 and local.x<=11.3 and local.z>=-8.8 and local.z<=-1.2

func needs_recovery(at:Vector3) -> bool:
	if not _prologue_active or arrival_active() or lift_active():
		return false
	if not at.is_finite():
		return true
	var local := to_local(at)
	if is_instance_valid(_staff_core) and _active_floor>=StaffSite.FIRST and _active_floor<=StaffSite.LAST and StaffSite.contains(local):
		return false
	# Interior annex only; do not unlock the rear street route or permit
	# escaping the chapter before the established offboarding sequence.
	if has_meta("retained_campus_review") and _active_floor==0 and local.y>=-.1 and local.y<=3.5 and Rect2(8.4,-8.5,20.1,31.5).has_point(Vector2(local.x,local.z)):
		return false
	return not within_chapter_bounds(local,_active_floor,_staff_exit_open,_exit_phase==3)

func recovery_position() -> Vector3:
	return to_global(CUBICLE_POINT if _active_floor==0 else Vector3(0,_active_floor*Workfloor.FLOOR_HEIGHT+1.15,Workfloor.LIFT.y))

func _build_lobby(accent: Material) -> void:
	_collision("VisitorKiosk", Vector3(-2.8,.61,-8.65), Vector3(.62,1.22,.44))
	Equipment.place(self, Equipment.KIOSK, "VisitorKioskArt", Vector3(-2.8,0,-8.65))
	# Both readers represent the same physical gate. A dedicated shared
	# material keeps their status synchronized without touching other panels.
	_badge_reader_material = _material("lobby_badge_status",BADGE_LOCKED,true)
	var reader_shell := Architecture.surface("LiftSteel")
	var reader_face := _material("badge_reader_face",Color("182125"))
	var reader_pad := _material("badge_reader_pad",Color("353d40"))
	for x in [-1.55,1.55]:
		_solid("CardReaderPedestal",Vector3(x,.55,-8.1),Vector3(.19,1.1,.19),accent)
		_visual("BadgeReaderBase",Vector3(x,.018,-8.1),Vector3(.25,.036,.25),reader_shell)
		_visual("BadgeReaderHousing",Vector3(x,1.14,-8.1),Vector3(.23,.10,.25),reader_shell)
		# Dark, recessed contactless antenna face. Only the small status
		# window emits light; the entire terminal no longer glows red/green.
		_visual("BadgeReaderFace",Vector3(x,1.192,-8.1),Vector3(.202,.008,.222),reader_face)
		_visual("BadgeReaderPad",Vector3(x,1.197,-8.123),Vector3(.11,.004,.106),reader_pad)
		_visual("BadgeReader",Vector3(x,1.198,-8.027),Vector3(.115,.004,.012),_badge_reader_material)
	_gate_audio = GeneratedAudio.emitter(self,"event_door",Vector3(0,1.1,-7.65),-18.0,7.5)
	_visual("LobbyRunner",Vector3(0,.012,-8.8),Vector3(2.4,.015,2.2),_material("runner",Color("20343e")))
	_lobby_light=OmniLight3D.new()
	_lobby_light.position=Vector3(0,2.95,-8.7)
	_lobby_light.omni_range=5.0
	_lobby_light.light_energy=.55
	_lobby_light.light_color=Color("fff0dc")
	_lobby_light.shadow_enabled=false
	add_child(_lobby_light)

func _build_public_arrival() -> void:
	# A staffed public-side reception point, not the offboarding desk
	# beyond the badge barrier. Owen stands behind it facing the door lane.
	# The stone-clad counter and visitor bench stay outside the 2.6 m
	# employee approach, including the authored cinematic camera poses.
	var stone := Architecture.surface("Stone")
	var walnut := Architecture.surface("Walnut")
	var metal := Architecture.surface("LiftSteel")
	var fabric := Architecture.surface("Fabric")
	_solid("PublicSecurityCounter",Vector3(2.61,.55,-8.78),Vector3(.66,1.10,1.46),stone)
	_visual("PublicSecurityWorktop",Vector3(2.61,1.11,-8.78),Vector3(.72,.07,1.52),walnut)
	_visual("PublicSecurityKick",Vector3(2.265,.075,-8.78),Vector3(.025,.15,1.36),metal)
	Architecture.nameplate(self,"PublicSecuritySign","SECURITY / VISITOR HELP",Vector3(2.267,.86,-8.78),-PI/2,Vector2(1.26,.23))
	# Counter equipment faces the guard at +X, not the visitor lane.
	_visual("SecurityScreenHousing",Vector3(2.64,1.41,-8.45),Vector3(.065,.41,.62),metal)
	_visual("SecurityScreen",Vector3(2.678,1.41,-8.45),Vector3(.012,.36,.55),_material("security_workstation",Color("36545b"),true))
	_visual("SecurityScreenStand",Vector3(2.64,1.20,-8.45),Vector3(.18,.18,.09),metal)
	# Compact guard-side keyboard, mouse pad and wired badge reader.
	# All equipment remains within the counter's existing collision.
	var equipment_dark:=_material("security_equipment",Color("283239"))
	_visual("SecurityKeyboard",Vector3(2.84,1.158,-8.54),Vector3(.13,.026,.40),equipment_dark)
	_visual("SecurityMousePad",Vector3(2.84,1.15,-8.91),Vector3(.16,.008,.19),equipment_dark)
	_visual("SecurityMouse",Vector3(2.84,1.178,-8.91),Vector3(.065,.045,.10),metal)
	_visual("SecurityBadgeDock",Vector3(2.61,1.19,-9.23),Vector3(.22,.09,.21),metal)
	_visual("SecurityBadgeDockFace",Vector3(2.61,1.24,-9.23),Vector3(.14,.012,.14),equipment_dark)
	_visual("SecurityCableDuct",Vector3(2.62,1.154,-8.73),Vector3(.035,.018,.48),equipment_dark)
	# Counter front seams and guard-side recessed access panel. No
	# enlargement of the existing counter collision or badge lane.
	for z in [-9.10,-8.46]:
		_visual("SecurityPanelJoint",Vector3(2.278,.55,z),Vector3(.008,.83,.008),metal)
	_visual("SecurityGuardAccess",Vector3(2.947,.51,-8.78),Vector3(.008,.72,.91),equipment_dark)
	_visual("SecurityAccessPull",Vector3(2.96,.76,-8.49),Vector3(.018,.018,.115),metal)
	# Short, grounded wall-side waiting bench before access control.
	# Kiosk at x=-2.8 remains accessible; no seating in the through lane.
	_collision("PublicVisitorBench",Vector3(-5.15,.44,-9.47),Vector3(2.10,.88,.64))
	for x in [-6.04,-4.26]:
		_visual("PublicBenchSupport",Vector3(x,.23,-9.47),Vector3(.14,.46,.56),metal)
	_visual("PublicBenchSeat",Vector3(-5.15,.48,-9.47),Vector3(2.10,.13,.64),fabric)
	_visual("PublicBenchBack",Vector3(-5.15,.75,-9.74),Vector3(2.10,.45,.10),fabric)
	# Wall-mounted information separates visitor check-in from employee
	# access, with a directory rather than a floating objective marker.
	Architecture.nameplate(self,"PublicVisitorDirectory","VISITOR CHECK-IN / KIOSK",Vector3(-4.82,2.23,-7.795),PI,Vector2(2.85,.34))
	Architecture.nameplate(self,"PublicVisitorWaiting","VISITOR WAITING",Vector3(-5.15,1.77,-9.845),0.0,Vector2(2.08,.29))
	Architecture.nameplate(self,"PublicEmployeeDirectory","EMPLOYEES / BADGE ACCESS",Vector3(4.52,2.33,-7.795),PI,Vector2(2.85,.34))
	Architecture.nameplate(self,"PublicFloorDirectory","G  RECEPTION / IP SECURITY\nB1  IT SERVICES\nL14  EXECUTIVE OFFICES",Vector3(5.1,1.66,-7.795),PI,Vector2(2.8,.82))
	# Beyond security, low-profile wall signage gives the corridor a
	# destination without projecting into the narrow aisle.
	Architecture.nameplate(self,"SecureCirculationDirectory","RECEPTION / ELEVATORS",Vector3(.105,2.43,-3.6),PI/2,Vector2(2.15,.29))

func _build_reception_light(at: Vector3) -> void:
	var light: Light3D
	if "--experimental-reception-area-light" in OS.get_cmdline_user_args() and RenderingServer.get_current_rendering_method() == "forward_plus":
		var area := AreaLight3D.new()
		area.name = "ReceptionAreaLight"
		area.area_size = Vector2(3.16,.218)
		area.area_attenuation = 2.0
		area.area_range = 6.0
		area.light_energy = 1.8
		area.light_size = .33
		light = area
	else:
		var spot := SpotLight3D.new()
		spot.name = "ReceptionSpot"
		spot.spot_range = 7.0
		spot.spot_angle = 58.0
		spot.spot_attenuation = 1.1
		spot.light_energy = 1.35
		light = spot
	light.position = at - Vector3(0,.154,0)
	light.rotation.x = -PI/2
	if light is SpotLight3D:
		# Feed the reception worktop from the desk end of the linear lens.
		# The existing shadow pass also reaches Nina and the stone behind her.
		light.position.x += 1.04
		light.basis = Basis.looking_at(Vector3(6.15, 1.25, 8.30) - light.position)
	light.light_color = Color("fff0da")
	light.light_specular = .30
	light.light_bake_mode = Light3D.BAKE_DISABLED
	light.shadow_enabled = true
	add_child(light)

func _build_office_details(desk: Material,accent: Material,screen: Material) -> void:
	# Ground floor former IT alcove is now a records and compliance station.
	for x in [-7.55,-6.7]:
		_solid("RecordsCabinet",Vector3(x,1.07,.7),Vector3(.72,2.14,.85),desk)
		for row in range(4):
			_visual("FileDrawer",Vector3(x,.35+row*.50,1.14),Vector3(.63,.43,.035),accent)
			_visual("FileHandle",Vector3(x,.40+row*.50,1.17),Vector3(.21,.035,.025),desk)
	for x in [-6.4,6.4]:
		_visual("DeskNamePlate",Vector3(x,1.13,-5.05),Vector3(.47,.13,.08),accent)
	var carpet:=_material("carpet",Color.WHITE)
	carpet.albedo_texture=preload("res://assets/synaxis/office_carpet.svg")
	carpet.uv1_triplanar=true
	carpet.uv1_scale=Vector3(2,2,2)
	carpet.roughness=.96
	_visual("ExecutiveCarpet",Vector3(5,.012,-3.3),Vector3(5,.015,3.1),carpet)

func _build_ground_wayfinding(wall:Material,accent:Material) -> void:
	# Rear shaft side, exterior walls and these two spans form a separate
	# room. Its 1.9 m open doorway leaves the staff exit and main aisle clear.
	for i in GroundLayout.BREAKROOM_EDGES.size():
		var edge:Array=GroundLayout.BREAKROOM_EDGES[i]
		var center:Vector2=(edge[0]+edge[1])*.5
		_solid("BreakroomFront"+str(i),Vector3(center.x,1.675,center.y),Vector3(edge[0].distance_to(edge[1]),3.35,.16),wall)
	var door_center:float=(GroundLayout.DOOR_LEFT+GroundLayout.DOOR_RIGHT)*.5
	_solid("BreakroomDoorHeader",Vector3(door_center,2.925,GroundLayout.BREAKROOM_FRONT),Vector3(1.90,.85,.16),wall)
	for x in [GroundLayout.DOOR_LEFT,GroundLayout.DOOR_RIGHT]:
		_visual("BreakroomJamb",Vector3(x,1.25,GroundLayout.BREAKROOM_FRONT),Vector3(.065,2.5,.24),accent)
	_visual("BreakroomSill",Vector3(door_center,.012,GroundLayout.BREAKROOM_FRONT),Vector3(1.9,.015,.27),accent)
	_plaque("RECORDS STORAGE" if has_meta("retained_campus_review") else "EMPLOYEE BREAKROOM",Vector3(door_center,2.83,GroundLayout.BREAKROOM_FRONT-.105),PI,Vector2(1.76,.29))
	_plaque("MAIN OFFICE",Vector3(door_center,2.83,GroundLayout.BREAKROOM_FRONT+.105),0,Vector2(1.76,.29))
	_plaque("ELEVATORS / B1 IT",Vector3(-6.62,2.20,GroundLayout.BREAKROOM_FRONT-.105),PI,Vector2(2.30,.32))
	# The approach from the arrival corridor and desk 04 uses flush,
	# contrasting arrows. No collision or hovering billboard.
	var arrow_mesh:=QuadMesh.new()
	arrow_mesh.size=Vector2(.70,.70)
	var arrow_material:=_material("lift_route_art",Color.WHITE)
	arrow_material.albedo_texture=preload("res://assets/synaxis/elevator_floor_arrow.svg")
	arrow_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	arrow_material.roughness=.85
	for at in [Vector3(2.15,.018,-.15),Vector3(2.15,.018,2.55)]:
		_floor_arrow(at,0.0,arrow_mesh,arrow_material)
	_floor_arrow(Vector3(3.10,.018,4.55),-PI/2,arrow_mesh,arrow_material)
	_floor_arrow(Vector3(1.70,.018,4.55),-PI/2,arrow_mesh,arrow_material)

func _floor_arrow(at:Vector3,yaw:float,mesh:QuadMesh,material:StandardMaterial3D) -> void:
	var node:=MeshInstance3D.new()
	node.name="ElevatorFloorDirection"
	node.mesh=mesh
	node.material_override=material
	node.position=at
	node.basis=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-PI/2)
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node,true)

func _breakroom_local(old: Vector3) -> Vector3:
	return CampusReview.breakroom_point(old) if has_meta("retained_campus_review") else old

func _build_breakroom() -> void:
	var art := BreakroomArt.new()
	art.name = "BreakroomArt"
	var campus := has_meta("retained_campus_review")
	if campus:
		art.position=CampusReview.BREAKROOM_ART_ORIGIN
		art.rotation.y=PI
	add_child(art)
	# The rigid half-turn preserves exact dimensions and all surface contact.
	_collision("BreakroomTable", _breakroom_local(Vector3(-4.2,.38,8.12)), Vector3(3.4,.76,1.02))
	_collision("BreakroomCasework", _breakroom_local(Vector3(-7.992,.468,8.0)), Vector3(.749,.936,3.20))
	Architecture.nameplate(self,"AppreciationDayDisplay","PEOPLE EXPERIENCE  /  TALENT APPRECIATION DAY",_breakroom_local(Vector3(-4.2,3.025,9.84)),0.0 if campus else PI,Vector2(4.32,.30))


func _build_corporate_relics(desk: Material,accent: Material,screen: Material) -> void:
	# Actual desk objects, not floating tutorial text. Keep the circulation aisle clear.
	var trophy_gold := _material("recognition_gold",Brand.GOLD)
	var drop := GroundLayout.desktop_offset(GroundLayout.RECORDS_DESK)
	_visual("RecognitionPlinth",Vector3(-5.68,1.125+drop,2.78),Vector3(.30,.09,.22),desk)
	_visual("RecognitionStem",Vector3(-5.68,1.30+drop,2.78),Vector3(.075,.27,.075),trophy_gold)
	_visual("RecognitionAward",Vector3(-5.68,1.46+drop,2.78),Vector3(.24,.13,.065),trophy_gold)
	_sign("ABOVE & BEYOND\n$0 CASH VALUE",Vector3(-5.68,1.46+drop,2.817),.00034)
	_visual("DeskTimeTracker",Vector3(-4.30,1.15+drop,2.78),Vector3(.24,.12,.12),desk)
	_visual("TimeTrackerDisplay",Vector3(-4.30,1.15+drop,2.848),Vector3(.20,.07,.007),screen)
	_sign("IDLE: 00:01",Vector3(-4.30,1.15+drop,2.856),.00065)
	# A real executive-only amenity contrasts with the employee catering table.
	_solid("ExecutiveRefreshmentCabinet",Vector3(7.62,.49,-.25),Vector3(.85,.98,1.5),desk)
	_visual("ExecutiveCoffeeMachine",Vector3(7.62,1.18,-.52),Vector3(.42,.40,.41),accent)
	_visual("ExecutiveCoffeeDisplay",Vector3(7.385,1.24,-.52),Vector3(.012,.12,.26),screen)
	_visual("ExecutivePorcelainCup",Vector3(7.57,1.07,.12),Vector3(.13,.16,.13),_material("porcelain",Brand.WHITE))
	# Exit packaging price: consistent with the existing HR line. No charge until a future shop transaction.
	_visual("CartonPriceCard",Vector3(5.47,1.13,6.19),Vector3(.20,.11,.018),_material("exit_card",Brand.PAPER))
	var price_label:=_sign("BOX $4.99",Vector3(5.47,1.13,6.176),.00085)
	price_label.rotation.y=PI
	price_label.modulate=Brand.INK

func restroom_encounter(at: Vector3) -> String:
	if not _prologue_active or _arrival!=null:
		return ""
	var local:Vector3=_restrooms.to_local(at)
	_restrooms.call("update_effects",local)
	return str(_restrooms.call("encounter",local))

func breakroom_reachable(at: Vector3) -> bool:
	if not _prologue_active or _active_floor!=0 or not at.is_finite():
		return false
	var local := to_local(at)
	if has_meta("retained_campus_review"):
		return CampusReview.BREAKROOM_BOUNDS.has_point(Vector2(local.x,local.z)) and local.distance_to(_breakroom_local(BREAKROOM_POINT))<1.35
	return GroundLayout.in_breakroom(local) and at.distance_to(to_global(BREAKROOM_POINT))<1.35

func mark_breakroom_seen() -> void:
	_breakroom_seen=true

func can_reuse_exterior() -> bool:
	# Once the prologue has installed private floors and mission state,
	# retain the original eviction/reset behavior.
	return not _prologue_active and _workfloors.is_empty() and not has_meta("retained_campus_review")

func update_public_light(at: Vector3) -> void:
	update_parking_guard(at)
	var active := at.is_finite() and at.distance_squared_to(ENTRY)<81.0
	if _lobby_active==active:
		return
	_lobby_active=active
	if is_instance_valid(_lobby_light):
		_lobby_light.visible=active or _prologue_active

func parking_guard_reachable(at:Vector3) -> bool:
	var parking:=get_node_or_null("FounderParking")
	return is_instance_valid(parking) and bool(parking.call("guard_reachable",at))

func update_parking_guard(at:Vector3) -> void:
	var parking:=get_node_or_null("FounderParking")
	if is_instance_valid(parking):
		parking.call("update_guard",at)

func public_checkpoint_reachable(at: Vector3) -> bool:
	return at.is_finite() and at.distance_to(to_global(LOBBY_CHECKPOINT))<1.5

func _set_staff_exit(open:bool) -> void:
	_staff_exit_open=open
	get_node("StaffExitDoor").visible=not open
	get_node("StaffExitDoorCollision").get_child(0).set_deferred("disabled",open)

func begin_prologue() -> void:
	_prologue_active=true
	_exit_phase=0
	_returned_kit.hide()
	_personal_bag.hide()
	_set_staff_exit(true)
	_restrooms.call("begin_visit")
	_errand_phase=0
	_folder_desk.position=Vector3(4.05,GroundLayout.DESK_04.y+.006,1.93)
	_folder_desk.show()
	_breakroom_seen=false
	if not is_instance_valid(_cast):
		_build_cast()
	_intro_canvas.show()
	_ensure_workfloors()
	_select_floor(0)
	set_stage(-2)

func finish_prologue() -> void:
	_prologue_active=false
	_exit_phase=0
	_returned_kit.hide()
	_personal_bag.hide()
	if is_instance_valid(_lift_transition):
		_lift_transition.call("reset")
	_set_staff_exit(false)
	_select_floor(0)
	_restrooms.call("end_visit")
	_clear_arrival_handoff()
	_arrival=null
	_arrival_walk_speed = 0.0
	_arrival_surveillance.hide()
	_update_arrival_security(false,Vector3.ZERO)
	_arrival_canvas.hide()
	_set_gate_open(false)
	_clear_folder()
	_folder_desk.hide()
	end_dialogue()
	_intro_canvas.hide()
	if is_instance_valid(_cast):
		_cast.queue_free()
		_cast = null
	_staff.clear()
	_near_staff=""
	_staff_remark=""
	_staff_phase=-1
	_assistant = null
	_ceo = null
	_hr = null
	for light in find_children("*","Light3D",true,false):
		light.hide()
	_lobby_light.visible=_lobby_active

static func entrance_reachable(at: Vector3) -> bool:
	return at.is_finite() and at.distance_to(ENTRY) < 3.0

func _build_cast() -> void:
	_cast = Node3D.new()
	_cast.name = "OpeningCast"
	add_child(_cast)
	_staff.clear()
	for spec in Cast.STAFF:
		var actor:=Staff.new()
		actor.configure_staff(spec)
		actor.position=spec["position"]
		if spec["id"]=="jetson_wang":
			actor.position=ExecutiveFloor.CEO_ANCHOR+Vector3.UP*ExecutiveFloor.BASE
		elif spec["id"]=="people_ops":
			actor.position=ExecutiveFloor.HR_ANCHOR+Vector3.UP*ExecutiveFloor.BASE
		actor.rotation.y=float(spec["yaw"])
		if has_meta("retained_campus_review") and spec["id"] in ["dev","rina"]:
			actor.position=_breakroom_local(actor.position)
			actor.rotation.y+=PI
		actor.process_mode=Node.PROCESS_MODE_ALWAYS
		_cast.add_child(actor)
		CreatorCast.install(actor, str(spec["id"]))
		for mesh: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
			mesh.gi_mode = GeometryInstance3D.GI_MODE_DYNAMIC
		_staff[spec["id"]]=actor
	_ceo=_staff["jetson_wang"]
	_hr=_staff["people_ops"]
	_assistant=Assistant.new()
	_assistant.name="LinXue"
	_assistant.position=ExecutiveFloor.ASSISTANT_ANCHOR+Vector3.UP*ExecutiveFloor.BASE
	_assistant.scale=Vector3.ONE*.88
	_assistant.process_mode=Node.PROCESS_MODE_ALWAYS
	_cast.add_child(_assistant)

# Fixed room-local coverage, not a free camera moving through furniture.
# Each cut changes emphasis while preserving the established actor anchors.
var _dialogue_lens: Tween
var _dialogue_camera: Camera3D
var _dialogue_original_fov := 68.0

func dialogue_camera(camera: Camera3D,stage: int,beat: int) -> void:
	if not is_instance_valid(camera) or stage not in [2,3,4]:
		return
	if _dialogue_camera != camera:
		_dialogue_camera = camera
		_dialogue_original_fov = camera.fov
	if is_instance_valid(_dialogue_lens):
		_dialogue_lens.kill()
	var from := Vector3(3.2,1.95,-3.85)
	var toward := ExecutiveFloor.CEO_ANCHOR+Vector3.UP*1.30
	var lens := 58.0
	var framing := .48
	if stage == 4:
		from = Vector3(-7.3,1.85,3.9)
		toward = ExecutiveFloor.HR_ANCHOR+Vector3.UP*1.26
		lens = 51.0
		framing = .40
	elif stage == 2 and beat == 1:
		from = Vector3(5.9,1.85,-3.65)
		toward = ExecutiveFloor.ASSISTANT_ANCHOR+Vector3.UP*1.48
		lens = 52.0
		framing = .28
	elif stage == 3 or beat == 2:
		# Return to the founder for the decision and its immediate fallout.
		from = Vector3(3.65,1.75,-4.08)
		lens = 48.0 if stage == 3 else 53.0
		framing = .42
	var position_world := to_global(from+Vector3.UP*ExecutiveFloor.BASE)
	var subject := to_global(toward+Vector3.UP*ExecutiveFloor.BASE)
	var right := (subject-position_world).normalized().cross(Vector3.UP).normalized()
	camera.global_position = position_world
	# Frame the speaker left of center; the existing conversation panel sits right.
	camera.look_at(subject+right*framing,Vector3.UP)
	camera.fov = lens+2.0
	_dialogue_lens = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_dialogue_lens.tween_property(camera,"fov",lens,.65).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_intro_canvas.hide()
	if is_instance_valid(_assistant):
		_assistant.call("set_phone_call",stage==2 and beat==1)
	if is_instance_valid(_ceo):
		_ceo.call("set_scene_beat",beat if stage==2 else (2 if stage==3 else -1))
		_ceo.call("attend",to_global(ExecutiveFloor.CEO_GOAL+Vector3.UP*ExecutiveFloor.BASE),stage in [2,3] and beat!=1)
	if is_instance_valid(_hr):
		_hr.call("set_scene_beat",2 if stage==4 else -1)
		_hr.call("attend",to_global(ExecutiveFloor.HR_GOAL+Vector3.UP*ExecutiveFloor.BASE),stage==4)

func breakroom_camera(camera: Camera3D) -> void:
	camera.global_position=to_global(_breakroom_local(Vector3(-7.25,2.15,6.65)))
	camera.look_at(to_global(_breakroom_local(Vector3(-3.7,1.5,8.7))),Vector3.UP)

func end_dialogue() -> void:
	if is_instance_valid(_dialogue_lens):
		_dialogue_lens.kill()
	_dialogue_lens = null
	if is_instance_valid(_dialogue_camera):
		_dialogue_camera.fov = _dialogue_original_fov
	_dialogue_camera = null
	if _prologue_active and is_instance_valid(_intro_canvas):
		_intro_canvas.show()
	if is_instance_valid(_assistant):
		_assistant.call("set_phone_call",false)
	for actor in _staff.values():
		actor.call("set_scene_beat",-1)
		actor.call("attend",Vector3.ZERO,false)

# Reuse the existing CC0 photo-derived concrete maps, documented in
# central_exchange_curb/SOURCE.json, as a honed aggregate finish.
func _configure_stone(material:StandardMaterial3D) -> void:
	material.albedo_texture=preload("res://assets/models/nightgrid/central_exchange_curb/textures/concrete_base_1k.jpg")
	material.normal_enabled=true
	material.normal_texture=preload("res://assets/models/nightgrid/central_exchange_curb/textures/concrete_normal_1k.jpg")
	material.normal_scale=.22
	material.roughness=.55
	material.uv1_triplanar=true
	material.uv1_scale=Vector3(.75,.75,.75)

func _material(key: String,tint: Color,emissive: bool=false) -> StandardMaterial3D:
	if not _mat.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.roughness = .82
		if emissive:
			material.emission_enabled = true
			material.emission = tint
			material.emission_energy_multiplier = .55
		_mat[key] = material
	return _mat[key]

var _shell_boxes: Dictionary[Vector3,BoxMesh] = {}
# Experimental, visual only. Reuse the original box dimensions and material
# instead of scaling a unit cube, so UVs and tangent space stay identical.
const OPAQUE_BATCH_IDS = ["UpperSlab","UpperSide","UpperEnd","WorkfloorCap","RoofParapetEndNorthWest","RoofParapetEndSouthEast",
	"RoofParapetSideNorthWest","RoofParapetSideSouthEast","RoofCopingEndNorthWest","RoofCopingEndSouthEast",
	"RoofCopingSideNorthWest","RoofCopingSideSouthEast"]
var _opaque_shell_batch := false
var _shell_geometry := {}

func _gather_opaque_shell(id: String, at: Vector3, size: Vector3, mat: Material) -> bool:
	if not _opaque_shell_batch or id not in OPAQUE_BATCH_IDS:
		return false
	var base := mat as BaseMaterial3D
	if base == null or base.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or base.emission_enabled:
		return false
	# Separate roof from occupied floors and keep mid-tower AABBs vertically bounded.
	var band := 99 if id.begins_with("Roof") else floori(at.y / (Workfloor.FLOOR_HEIGHT * 2.0))

	var index := "%d:%d" % [base.get_instance_id(), band]
	if not _shell_geometry.has(index):
		_shell_geometry[index] = {"material":mat,"parts":[]}
	var box := BoxMesh.new()
	box.size = size
	_shell_geometry[index]["parts"].append([box, at])
	return true

func _flush_opaque_shell() -> void:
	var originals := 0
	for group: Dictionary in _shell_geometry.values():
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		for record: Array in group["parts"]:
			tool.append_from(record[0], 0, Transform3D(Basis.IDENTITY, record[1]))
			originals += 1
		tool.set_material(group["material"])
		var view := MeshInstance3D.new()
		view.name = "OpaqueSynaxisShellBatch"
		view.mesh = tool.commit()
		add_child(view, true)
	if _opaque_shell_batch:
		set_meta("opaque_shell_batch_counts", Vector2i(originals, _shell_geometry.size()))
	_shell_geometry.clear()

func _visual(id: String,at: Vector3,size: Vector3,mat: Material) -> void:
	if _gather_opaque_shell(id, at, size, mat):
		return
	var instance := MeshInstance3D.new()
	instance.name = id
	if not _shell_boxes.has(size):
		var box := BoxMesh.new()
		box.size = size
		_shell_boxes[size] = box
	var mesh := _shell_boxes[size]
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = at
	add_child(instance)
	if survey_public_reception_only and id!="SecurityScreen":
		public_reception_sources.append({"id":"Reception_"+id+"_"+str(public_reception_sources.size()),"mesh":mesh,"pose":instance.transform,"override":mat})

func _solid(id: String,at: Vector3,size: Vector3,mat: Material) -> void:
	_visual(id,at,size,mat)
	_collision(id,at,size)

func _collision(id: String,at: Vector3,size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = id+"Collision"
	body.position = at
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	body.add_child(collider)
	add_child(body)

func _plaque(value:String,at:Vector3,yaw:float,size:Vector2) -> void:
	Architecture.nameplate(self,"MountedWayfinding",value,at,yaw,size)

func _sign(value: String,at: Vector3,pixel: float) -> Label3D:
	var label := Label3D.new()
	label.text = value
	label.position = at
	label.font_size = 40
	label.pixel_size = pixel
	label.outline_size = 0
	label.fixed_size = false
	label.no_depth_test = false
	add_child(label)
	return label

func _build_arrival_canvas() -> void:
	_arrival_canvas = CanvasLayer.new()
	_arrival_canvas.layer = 6
	add_child(_arrival_canvas)
	for top in [true,false]:
		var bar := ColorRect.new()
		bar.color=Color("080b10")
		bar.mouse_filter=Control.MOUSE_FILTER_IGNORE
		bar.anchor_right=1.0
		bar.anchor_top=0.0 if top else 1.0
		bar.anchor_bottom=bar.anchor_top
		bar.offset_top=0.0 if top else -74.0
		bar.offset_bottom=74.0 if top else 0.0
		_arrival_canvas.add_child(bar)
	_arrival_caption=Label.new()
	_arrival_caption.anchor_left=.0
	_arrival_caption.anchor_right=1.0
	_arrival_caption.anchor_top=1.0
	_arrival_caption.anchor_bottom=1.0
	_arrival_caption.offset_top=-69.0
	_arrival_caption.offset_bottom=-30.0
	_arrival_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_arrival_caption.add_theme_font_size_override("font_size",22)
	_arrival_canvas.add_child(_arrival_caption)
	var chapter := Label.new()
	chapter.name = "ArrivalChapter"
	chapter.text = "CHAPTER ONE  /  EXECUTIVE PRIVILEGE"
	chapter.offset_left = 24
	chapter.offset_top = 22
	chapter.add_theme_font_size_override("font_size", 16)
	chapter.add_theme_color_override("font_color", Color("d4b4b7"))
	chapter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrival_canvas.add_child(chapter)
	_arrival_skip = Label.new()
	_arrival_skip.name = "ArrivalSkip"
	_arrival_skip.anchor_left=1.0
	_arrival_skip.anchor_right=1.0
	_arrival_skip.offset_left=-260
	_arrival_skip.offset_right=-24
	_arrival_skip.offset_top=22
	_arrival_skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_arrival_skip.add_theme_font_size_override("font_size",16)
	_arrival_skip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrival_canvas.add_child(_arrival_skip)
	_update_arrival_skip(false)
	# An actual fixed in-engine camera insert, not a second viewport or a
	# fake recorded video. Sparse framing leaves the imported environment visible.
	_arrival_surveillance = Control.new()
	_arrival_surveillance.name = "ArrivalSurveillance"
	_arrival_surveillance.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_arrival_surveillance.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrival_canvas.add_child(_arrival_surveillance)
	var wash := ColorRect.new()
	wash.color = Color(.13, .29, .32, .07)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrival_surveillance.add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.offset_top = 74
	wash.offset_bottom = -74
	for corner in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		for horizontal in [true, false]:
			var line := ColorRect.new()
			line.color = Color(.61, .85, .83, .65)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			line.anchor_left = corner.x
			line.anchor_right = corner.x
			line.anchor_top = corner.y
			line.anchor_bottom = corner.y
			var x := 28.0 if corner.x == 0.0 else -28.0
			var y := 98.0 if corner.y == 0.0 else -98.0
			var width := 34.0 if horizontal else 2.0
			var height := 2.0 if horizontal else 34.0
			line.offset_left = x if corner.x == 0.0 else x - width
			line.offset_right = line.offset_left + width
			line.offset_top = y if corner.y == 0.0 else y - height
			line.offset_bottom = line.offset_top + height
			_arrival_surveillance.add_child(line)
	_arrival_surveillance.hide()
	_arrival_fade = _make_handoff_scrim(_arrival_canvas, "ArrivalFade")
	_handoff_fade = _make_handoff_scrim(_intro_canvas, "GameplayReveal")
	_arrival_canvas.hide()

func _make_handoff_scrim(layer: CanvasLayer, node_name: String) -> ColorRect:
	var scrim := ColorRect.new()
	scrim.name = node_name
	scrim.color = Color(0, 0, 0, 0)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.hide()
	return scrim

func _clear_arrival_handoff() -> void:
	if _handoff_tween != null and _handoff_tween.is_valid():
		_handoff_tween.kill()
	_handoff_tween = null
	_arrival_fade.hide()
	_arrival_fade.color.a = 0.0
	_handoff_fade.hide()
	_handoff_fade.color.a = 0.0

func _reveal_gameplay() -> void:
	# World snaps to its normal collision-safe camera before the next draw.
	# The scrim covers that cut without interpolating through office walls.
	_handoff_fade.color.a = 1.0
	_handoff_fade.show()
	_handoff_tween = create_tween()
	_handoff_tween.tween_property(_handoff_fade, "color:a", 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_handoff_tween.tween_callback(_handoff_fade.hide)

func _build_gate_leaves(finish: Node3D) -> void:
	var assembly := Node3D.new()
	assembly.name = "SecurityGate"
	add_child(assembly)
	_gate_left = Node3D.new()
	_gate_left.name = "LeftLeaf"
	assembly.add_child(_gate_left)
	_gate_right = Node3D.new()
	_gate_right.name = "RightLeaf"
	assembly.add_child(_gate_right)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(1.29,2.78,.035)
	for pivot in [_gate_left,_gate_right]:
		var side := -1.0 if pivot == _gate_left else 1.0
		var leaf := MeshInstance3D.new()
		leaf.name = "LeafBody"
		leaf.mesh = mesh
		leaf.material_override = Architecture.surface("PartitionGlass")
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.position = Vector3(side*.65,1.40,-7.65)
		pivot.add_child(leaf)
	for child in finish.get_children():
		if str(child.name).begins_with("gateleft_"):
			child.reparent(_gate_left)
		elif str(child.name).begins_with("gateright_"):
			child.reparent(_gate_right)

func _apply_gate_fraction(fraction: float) -> void:
	var next := clampf(fraction,0.0,1.0)
	if next == _gate_fraction:
		return
	_gate_fraction = next
	_gate_left.position.x = -GATE_TRAVEL * _gate_fraction
	_gate_right.position.x = GATE_TRAVEL * _gate_fraction

func _authorize_gate(value: bool) -> void:
	if _gate_open == value:
		return
	_gate_open = value
	var status := BADGE_GRANTED if value else BADGE_LOCKED
	_badge_reader_material.albedo_color = status
	_badge_reader_material.emission = status
	# Preserve the authoritative collision contract.
	get_node("SecurityGateCollision").get_child(0).set_deferred("disabled",value)

func _cancel_gate_tween() -> void:
	if is_instance_valid(_gate_tween):
		_gate_tween.kill()
		_gate_tween = null

func _set_gate_open(value: bool, animate: bool = false) -> void:
	var target := 1.0 if value else 0.0
	if _gate_open == value and animate:
		return
	_cancel_gate_tween()
	_authorize_gate(value)
	if animate and not is_equal_approx(_gate_fraction,target):
		_gate_tween = create_tween()
		_gate_tween.tween_method(_apply_gate_fraction,_gate_fraction,target,GATE_TRAVEL_SECONDS * absf(target-_gate_fraction)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	else:
		_apply_gate_fraction(target)

func _update_arrival_security(active: bool, at: Vector3) -> void:
	var guard := _staff.get("security") as Node3D
	if active:
		# The named guard watches the badge holder during the ingress insert,
		# using the imported rig's bounded head-attention controller.
		if not _arrival_guard_tracking:
			GeneratedAudio.activate(_gate_audio,true)
		if is_instance_valid(guard):
			guard.call("attend",at,true)
	elif _arrival_guard_tracking:
		if is_instance_valid(guard):
			guard.call("attend",Vector3.ZERO,false)
		GeneratedAudio.activate(_gate_audio,false)
	_arrival_guard_tracking = active

func _update_arrival_skip(gamepad: bool) -> void:
	var prompt := "X / Start  ·  Skip arrival" if gamepad else "G / Esc  ·  Skip arrival"
	if _arrival_skip.text != prompt:
		_arrival_skip.text = prompt

func start_arrival(player: Node3D,camera: Camera3D,gamepad: bool = false) -> void:
	_clear_arrival_handoff()
	_set_gate_open(false)
	_arrival=Arrival.new()
	_desk_beat_played=false
	_arrival_fov=camera.fov
	player.set("input_blocked",true)
	_intro_canvas.hide()
	_arrival_canvas.show()
	tick_arrival(0.0,player,camera,gamepad)

func arrival_active() -> bool:
	return _arrival!=null

func arrival_walk_speed() -> float:
	return _arrival_walk_speed if arrival_active() else 0.0

func tick_arrival(delta: float,player: Node3D,camera: Camera3D,gamepad: bool = false) -> bool:
	if _arrival==null:
		return false
	_update_arrival_skip(gamepad)
	if not _arrival.call("advance",delta):
		finish_arrival(player,camera,true)
		return false
	var shot: Dictionary=_arrival.call("sample")
	var fade := float(shot["handoff"])
	if _arrival_fade.color.a != fade:
		_arrival_fade.color.a = fade
	if _arrival_fade.visible != (fade > 0.0):
		_arrival_fade.visible = fade > 0.0
	player.global_position=to_global(shot["position"])
	player.set("velocity",Vector3.ZERO)
	var motion: Vector3=shot["motion"]
	_arrival_walk_speed = Vector2(motion.x, motion.z).length()
	var surveillance: bool = shot["surveillance"]
	if _arrival_surveillance.visible != surveillance:
		_arrival_surveillance.visible = surveillance
	var visual: Node3D=player.get("visual")
	if is_instance_valid(visual):
		if motion.length_squared()>.01:
			visual.rotation.y=atan2(motion.x,motion.z)
		elif bool(shot["desk"]):
			visual.rotation.y=PI
		visual.call("update_motion",visual.global_basis.inverse()*motion,true,false,false,false)
		if bool(shot["desk"]) and motion.length_squared()<.01 and not _desk_beat_played:
			_desk_beat_played=true
			player.call("play_visual_action",&"interact")
	_authorize_gate(bool(shot["gate_open"]))
	_apply_gate_fraction(float(shot["gate_fraction"]))
	_update_arrival_security(surveillance,player.global_position)
	camera.global_position=to_global(shot["camera"])
	camera.look_at(to_global(shot["look"]),Vector3.UP)
	camera.fov=float(shot["fov"])
	if _arrival_caption.text != str(shot["caption"]):
		_arrival_caption.text = str(shot["caption"])
	return true

func finish_arrival(player: Node3D,camera: Camera3D,natural: bool = false) -> void:
	if _arrival==null:
		return
	_clear_arrival_handoff()
	_arrival=null
	_arrival_walk_speed = 0.0
	_arrival_surveillance.hide()
	_update_arrival_security(false,Vector3.ZERO)
	_set_gate_open(false)
	camera.fov=_arrival_fov
	player.global_position=to_global(CUBICLE_POINT)
	player.set("velocity",Vector3.ZERO)
	player.set("input_blocked",false)
	var visual: Node3D=player.get("visual")
	if is_instance_valid(visual):
		visual.rotation.y=PI
		visual.call("update_motion",Vector3.ZERO,true,false,false,false)
	_arrival_canvas.hide()
	_intro_canvas.show()
	set_stage(-2)
	if natural:
		_reveal_gameplay()

func objective_stage(story_stage: int) -> int:
	if _exit_phase>0:
		return 5+_exit_phase
	return -2 if _errand_phase==0 else (-1 if _errand_phase==1 else story_stage)

func errand_complete() -> bool:
	return _errand_phase==2

func _make_folder() -> Node3D:
	var folder := Node3D.new()
	folder.name="AuditFolder"
	for spec in [
		{"size":Vector3(.245,.012,.315),"at":Vector3.ZERO,"color":"b69b6c"},
		{"size":Vector3(.224,.016,.288),"at":Vector3(0,.014,0),"color":"e2e0d7"},
		{"size":Vector3(.245,.009,.315),"at":Vector3(0,.029,0),"color":"b69b6c"},
		{"size":Vector3(.092,.006,.042),"at":Vector3(.065,.035,-.095),"color":"b54c4b"}
	]:
		var part := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size=spec["size"]
		part.mesh=mesh
		part.position=spec["at"]
		part.material_override=_material("folder_"+str(spec["color"]),Color(spec["color"]))
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		folder.add_child(part)
	return folder

func _clear_folder() -> void:
	if is_instance_valid(_folder_hand):
		_folder_hand.hide()
		_folder_hand.queue_free()
	_folder_hand=null
	_folder=null

func try_errand(player: Node3D) -> bool:
	if _arrival!=null or _errand_phase>=2 or not reachable(objective_stage(0),player.global_position):
		return false
	if _errand_phase==0:
		_folder_desk.hide()
		var visual: Node3D=player.get("visual")
		var skel: Skeleton3D=visual.get("skeleton") if is_instance_valid(visual) else null
		if skel!=null and skel.find_bone("LeftHand")>=0:
			_folder_hand=BoneAttachment3D.new()
			_folder_hand.name="SynaxisFolderHand"
			_folder_hand.bone_name="LeftHand"
			skel.add_child(_folder_hand)
			_folder=_make_folder()
			_folder.position=Vector3(0,.03,.10)
			_folder.rotation.z=PI/2
			_folder_hand.add_child(_folder)
		_errand_phase=1
	else:
		_clear_folder()
		_folder_desk.position=Vector3(-5.57,GroundLayout.IT_DESK.y+.006-Workfloor.FLOOR_HEIGHT,2.77)
		_folder_desk.show()
		_errand_phase=2
	player.call("play_visual_action",&"interact")
	set_stage(objective_stage(0))
	return true

func point(stage: int) -> Vector3:
	return to_global(POINTS.get(stage,Vector3.INF))

func reachable(stage: int,at: Vector3) -> bool:
	return POINTS.has(stage) and _active_floor==objective_floor(stage) and at.distance_to(point(stage)) <= 1.8

func objective_floor(stage:int) -> int:
	if stage in [2,4]:
		return ExecutiveFloor.FLOOR
	return Basement.FLOOR if stage in [-1,0] else 0

func staff_floor(id:String) -> int:
	if id in ["jetson_wang","people_ops"]:
		return ExecutiveFloor.FLOOR
	return Basement.FLOOR if id=="eli" else 0

func set_stage(stage: int) -> void:
	for deck in _workfloors:
		deck.call("set_story_stage",stage)
	if not POINTS.has(stage):
		return

func _clear_staff_attention() -> void:
	_near_staff=""
	_staff_remark=""
	_staff_phase=-1
	for actor in _staff.values():
		actor.call("attend",Vector3.ZERO,false)

func update_staff_attention(stage: int,at: Vector3) -> String:
	if not _prologue_active or _arrival!=null or not at.is_finite():
		_clear_staff_attention()
		return ""
	var closest := ""
	var best := 2.25*2.25
	for id in _staff:
		var actor: Node3D=_staff[id]
		if _active_floor!=staff_floor(id):
			continue
		var distance:=actor.global_position.distance_squared_to(at-Vector3.UP*1.15)
		# Avoid talking through executive partitions or across the locked gate.
		var local:=to_local(at)
		var anchor:=actor.position
		if _active_floor==0 and (local.z< -7.65)!=(anchor.z< -7.65):
			continue
		if _active_floor==0 and local.z>Arrival.PARTITION_NEAR_Z and local.z<Arrival.PARTITION_FAR_Z and anchor.z>Arrival.PARTITION_NEAR_Z and anchor.z<Arrival.PARTITION_FAR_Z and local.x*anchor.x<0.0:
			continue
		if _active_floor==ExecutiveFloor.FLOOR and ExecutiveFloor.blocks_staff_sight(Vector2(local.x,local.z),Vector2(anchor.x,anchor.z)):
			continue
		if _active_floor==0:
			var blocked:=false
			for edge in GroundLayout.BREAKROOM_EDGES:
				if Geometry2D.segment_intersects_segment(Vector2(local.x,local.z),Vector2(anchor.x,anchor.z),edge[0],edge[1])!=null:
					blocked=true
					break
			if blocked:
				continue
		if distance<best:
			closest=id
			best=distance
	var phase:=0 if stage< -1 else (1 if stage<4 else 2)
	if closest!=_near_staff or phase!=_staff_phase:
		_near_staff=closest
		_staff_phase=phase
		_staff_remark="" if closest.is_empty() else "%s: %s" % [_staff[closest].get("display_name"),Cast.remark(closest,phase)]
	for id in _staff:
		_staff[id].call("attend",at,id==closest)
	return _staff_remark

static func lift_goal_pad(current:int,desired:int) -> Vector2:
	if current==desired:
		return Workfloor.LIFT
	return Workfloor.LIFT+Vector2(.90 if desired<current else -.90,0)

func _lift_hint(stage:int,local:Vector3) -> String:
	var desired:=objective_floor(stage)
	if desired==_active_floor:
		return ""
	var pad:=lift_goal_pad(_active_floor,desired)
	var distance:=Vector2(local.x,local.z).distance_to(pad)
	var button:="RIGHT / DOWN" if desired<_active_floor else "LEFT / UP"
	if _within_lift_landing(local):
		if absf(local.x)<=LIFT_NEUTRAL_HALF_WIDTH:
			return "\nSelect a floor here, or use the %s call mat toward %s" % [button,floor_title(desired)]
		var matches_direction := (local.x>0.0)==(desired<_active_floor)
		if matches_direction:
			return "\nSelect %s from this call mat" % floor_title(desired)
		return "\nThis mat serves the other direction. Use the center or %s call mat for %s" % [button,floor_title(desired)]
	return "\nFollow the marked aisle to ELEVATORS · %.0f m · %s toward %s" % [distance,button,floor_title(desired)]

func update_prompt(stage: int,at: Vector3,gamepad: bool,heading:Vector3=Vector3.FORWARD) -> void:
	if not POINTS.has(stage):
		return
	update_parking_guard(at)
	var local := to_local(at)
	var goal: Vector3=POINTS[stage]
	var desired := objective_floor(stage)
	var route := "DESTINATION: "+floor_title(desired)
	if desired!=_active_floor:
		route+="\n"+_lift_hint(stage,local).strip_edges()
	else:
		route+="\n"+("Interact at the objective" if reachable(stage,at) else "%.0f m to objective (straight-line)" % local.distance_to(goal))
	if _quest_goal.text!=TITLES[stage]:
		_quest_goal.text=TITLES[stage]
	if _quest_route.text!=route:
		_quest_route.text=route
	var local_heading:=global_basis.inverse()*heading
	_radar.call("set_office_heading",Vector2(local_heading.x,local_heading.z))
	_radar.call("set_office_state",Vector2(local.x,local.z),Vector2(goal.x,goal.z) if _active_floor==objective_floor(stage) else lift_goal_pad(_active_floor,objective_floor(stage)),_active_floor,_gate_open,_staff_exit_open,reachable(stage,at))
	if _active_floor==Basement.FLOOR:
		_hint.text="SYNAXIS / "+Basement.TITLE
		if reachable(stage,at):
			_hint.text+="\n"+("X / INTERACT" if gamepad else "G / INTERACT")
		if lift_selector_available(at):
			_hint.text+="\n"+("X" if gamepad else "G")+" / SELECT FLOOR"
		var eli_line:=update_staff_attention(stage,at)
		if not eli_line.is_empty():
			_hint.text+="\n"+eli_line
		return
	if _active_floor>0:
		var department: String=ExecutiveFloor.TITLE if _active_floor==ExecutiveFloor.FLOOR else Workfloor.DEPARTMENTS[_active_floor-1]
		_hint.text="SYNAXIS / LEVEL %d / %s" % [_active_floor+1,department]
		if reachable(stage,at):
			_hint.text+="\n"+("X / INTERACT" if gamepad else "G / INTERACT")
		if _active_floor==ExecutiveFloor.FLOOR and is_instance_valid(_executive_floor):
			var executive_line: String=_executive_floor.call("staff_remark",at,stage)
			if executive_line.is_empty():
				executive_line=update_staff_attention(stage,at)
			else:
				_clear_staff_attention()
			if not executive_line.is_empty():
				_hint.text+="\n"+executive_line
		if _active_floor<=Workfloor.FLOOR_COUNT:
			var service:=_workfloors[_active_floor-1].get_node_or_null("OfficeServices")
			if is_instance_valid(service):
				var service_prompt:=str(service.call("prompt",at))
				if not service_prompt.is_empty():
					_hint.text+="\n"+("X" if gamepad else "G")+" / "+service_prompt
			var worker_line:String=_workfloors[_active_floor-1].call("observe_worker",at)
			if not worker_line.is_empty():
				_hint.text+="\n"+worker_line
		var interview:=interview_at(at,stage)
		if not interview.is_empty() and not reachable(stage,at):
			_hint.text+="\n"+("X" if gamepad else "G")+" / TALK TO "+str(interview["name"])
		if lift_selector_available(at):
			_hint.text+="\n"+("X" if gamepad else "G")+" / SELECT FLOOR"
		return
	_hint.text = "SYNAXIS / GROUND FLOOR"
	if _exit_phase>0:
		match _exit_phase:
			1: _hint.text+="\nNina: Laptop and badge on the desk, please."
			2: _hint.text+="\nNina: Your personal clothes are back at desk 04."
			3: _hint.text+="\nSecurity: The front gate is open. Please proceed to the street."
		if _exit_phase<3 and reachable(stage,at):
			_hint.text+="\n"+("X / INTERACT" if gamepad else "G / INTERACT")
		return
	if stage==-2:
		_hint.text += "\nMika: Take the sealed access-control request to Eli in IT."
	elif stage==-1:
		_hint.text += "\nEli can verify the authorization records."
	if reachable(stage,at):
		_hint.text += "\n"+("X / INTERACT" if gamepad else "G / INTERACT")
	if terminal_reachable(at) and stage==-1:
		_hint.text+="\n"+("X" if gamepad else "G")+" / OPEN WORKSTATION"
	if breakroom_reachable(at) and not _breakroom_seen:
		_hint.text += "\n" + ("X" if gamepad else "G") + " / OPTIONAL: BREAKROOM PARTY"
	if lift_selector_available(at):
		_hint.text+="\n"+("X" if gamepad else "G")+" / SELECT FLOOR"
	if parking_guard_reachable(at):
		_hint.text+="\n"+("X" if gamepad else "G")+" / TALK TO PARKING SECURITY"
	var remark:=update_staff_attention(stage,at)
	if not remark.is_empty():
		_hint.text += "\n"+remark

func interview_at(at:Vector3,stage:int) -> Dictionary:
	if not _prologue_active or _arrival!=null or not at.is_finite():
		return {}
	var id: String=""
	if _active_floor==ExecutiveFloor.FLOOR and is_instance_valid(_executive_floor):
		id=str(_executive_floor.call("executive_interview_id",at,stage))
	elif _active_floor>=1 and _active_floor<=_workfloors.size():
		id=str(_workfloors[_active_floor-1].call("interview_id",at))
	return Interviews.conversation(id,stage)

## Collecting the folder retains priority; the adjacent workstation is available
## while carrying the request, before the verified IT report.
func terminal_reachable(at:Vector3) -> bool:
	return _prologue_active and _arrival==null and _active_floor==0 and _errand_phase==1 and at.is_finite() and at.distance_to(to_global(CUBICLE_POINT))<=1.8
