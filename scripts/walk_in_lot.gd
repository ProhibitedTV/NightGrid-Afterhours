extends StaticBody3D
## Two accessible levels at their actual street coordinates. The surrounding
## solid volume stays intact; no teleports, sub-worlds or loading overlays.
## Collision and matching shell meshes arrive in the existing stage zero.
const HospitalityArt = preload("res://scripts/anubis_hospitality.gd")
const Street = preload("res://scripts/high_street.gd")
const Materials = preload("res://scripts/material_library.gd")
const PhotoMasonry = preload("res://scripts/photo_masonry.gd")
const Door = preload("res://scripts/storefront_door.gd")
const RenderBatchOwner = preload("res://scripts/render_batch_owner.gd")
const StreamProfile = preload("res://scripts/streaming_profile.gd")
const DOOR_WIDTH = 2.8
const DOOR_HEIGHT = 3.05
const ROOM_WIDTH = 9.6
const ROOM_DEPTH = 17.0
const RAMP_START = 9.4
const RAMP_END = 15.0
const RAMP_X = -3.275
const UPPER_HEIGHT = 8.2
const HALL_HALF = 1.75
const PARTITION_START = 4.6
const SIDE_PASSAGE_CENTER = 8.1
const SIDE_PASSAGE_WIDTH = 1.9
const ROOM_HEIGHT = 4.1
var _width: float
var _depth: float
var _height: float
var _dressed := false
var _displays_ready := false
var _worktop_anchors: Array[Vector3] = []
var physical_venue_id := ""
var home_id := ""
const ArmsDealer = preload("res://scripts/arms_dealer.gd")
const Gear = preload("res://scripts/arcade_equipment.gd")
const DealerRig = preload("res://scripts/pedestrian_rig_visual.gd")
const ResidentCast = preload("res://scripts/resident_cast.gd")
var _dealer: DealerRig
var arms_id := ""
var clothing_store_id := ""
var _clothing_clerk:Node3D
var _clothing_greeted:=false
var _clothing_visit:=false
var _clothing_remark_index:=0
const ShopClerk=preload("res://scripts/synaxis_staff.gd")
const ClothingStore = preload("res://scripts/clothing_store.gd")
const Wardrobe = preload("res://scripts/wardrobe_catalog.gd")
const FashionAccessories=preload("res://scripts/wardrobe_accessories.gd")
const FashionMeshes=preload("res://scripts/fashion_meshes.gd")
var door: AnimatableBody3D
var _lamp: OmniLight3D
var _pending_visuals: Dictionary = {}
var _opaque_occlusion_pilot := campaign_occlusion()
var _quay_culling := preload("res://scripts/tideway_alignment.gd").parcel_culling()
var _opaque_exterior := false
# Independent native A/B switch: exterior batching may be tested separately.
var _bulk_interior_upload := "--bulk-interior-instances" in OS.get_cmdline_user_args()
var _interior_batches := 0
var _interior_instances := 0
static var _unit := BoxMesh.new()
static var _shapes: Dictionary = {}
static var _materials: Dictionary = {}
# Five immutable, lot-local sets. Only the fixed 9.6 x 17 m plan can
# populate this cache. Every streamed lot retains its own culling bounds.
static var _structure_batches: Dictionary = {}

static func campaign_occlusion() -> bool:
	var args := OS.get_cmdline_user_args()
	if "--opaque-parcel-occlusion" in args:
		return true
	return (DisplayServer.get_name() != "headless" and not OS.has_feature("cascadia_assembly")
			and "--cascadia-assembly" not in args and "--tideway-reference" not in args
			and "--no-parcel-occlusion" not in args)

func configure(width: float, height: float, depth: float, wall: Color, kind: String,
		row: RefCounted = null, district := "") -> void:
	_width = width
	_depth = depth
	_height = height
	var exterior: Material = PhotoMasonry.surface(wall) if kind == "BRICK" else Materials.surface(kind, wall)
	_opaque_exterior = kind != "GLASS" and exterior is BaseMaterial3D and exterior.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
	var half := ROOM_WIDTH * .5
	var flank := (width - ROOM_WIDTH) * .5
	# Preserve the original footprint and upper mass. Every box is disjoint.
	for side in [-1.0, 1.0]:
		_section("SideMass", Vector3(side * (half + flank * .5), height * .5, depth * .5), Vector3(flank, height, depth), exterior)
	_section("RearMass", Vector3(0,height * .5,(ROOM_DEPTH + depth)*.5), Vector3(ROOM_WIDTH,height,depth-ROOM_DEPTH), exterior)
	_section("UpperMass", Vector3(0,(UPPER_HEIGHT+height)*.5,ROOM_DEPTH*.5), Vector3(ROOM_WIDTH,height-UPPER_HEIGHT,ROOM_DEPTH), exterior)
	# The shop and clerestory replace just these three wall visuals. The
	# original collision planes stop at the clear glazing on both levels.
	if row != null:
		row.threshold(self, district, kind, ROOM_HEIGHT)
	_section("UpperFrontWall",Vector3(0,(ROOM_HEIGHT+UPPER_HEIGHT)*.5,.13),Vector3(ROOM_WIDTH,UPPER_HEIGHT-ROOM_HEIGHT,.26),exterior,0.,row == null)
	var jamb := (ROOM_WIDTH - DOOR_WIDTH)*.5
	for side in [-1.0,1.0]:
		_section("FrontWall", Vector3(side * (DOOR_WIDTH*.5+jamb*.5),ROOM_HEIGHT*.5,.13), Vector3(jamb,ROOM_HEIGHT,.26), exterior,0.,row == null)
	_section("DoorHeader", Vector3(0,(DOOR_HEIGHT+ROOM_HEIGHT)*.5,.13), Vector3(DOOR_WIDTH,ROOM_HEIGHT-DOOR_HEIGHT,.26), exterior)
	_section("Floor", Vector3(0,-.075,ROOM_DEPTH*.5),Vector3(ROOM_WIDTH,.15,ROOM_DEPTH),Materials.surface("CONCRETE",Color("68666a")))
	# The visible sidewalk meets the floor, but the street collision plane
	# is 23 cm lower. Blend into the sill behind the existing pavement.
	# At walking speed the capsule otherwise hits the vertical slab edge.
	const RUN = 1.35
	const RISE = .26
	var slope := -atan2(RISE,RUN)
	var normal := Vector3.UP.rotated(Vector3.RIGHT,slope)
	_section("Threshold",Vector3(0,-RISE*.5,-RUN*.5)-normal*.04,
		Vector3(DOOR_WIDTH,.08,Vector2(RUN,RISE).length()),null,slope,false)
	# Inward swing from the right jamb. The existing obstruction-aware
	# storefront hinge checks characters and rigid bodies before each step.
	door = Door.new()
	door.name = "EntryDoor"
	door.position = Vector3(DOOR_WIDTH*.5-.04,0,.16)
	add_child(door)
	var size := Vector3(DOOR_WIDTH-.08,DOOR_HEIGHT-.10,.12)
	var center := Vector3(-size.x*.5,size.y*.5,0)
	door.call("configure",size,center)
	var leaf := MeshInstance3D.new()
	leaf.name = "DoorLeaf"
	leaf.mesh=Street.mesh_for("Entrance",0)
	# The imported hinge leaf is authored on the threshold, not at mid-height.
	leaf.position=Vector3(center.x,0,0)
	door.add_child(leaf)
	door.set("art_ready",true)
	# Thin interior finishes on the solid surfaces, without added colliders.
	var inside := _mat(Color("777d80"))
	for side in [-1.0,1.0]:
		_visual("InteriorWall",Vector3(side*(half-.018),ROOM_HEIGHT*.5,ROOM_DEPTH*.5),Vector3(.025,ROOM_HEIGHT,ROOM_DEPTH),inside)
	_visual("InteriorBack",Vector3(0,ROOM_HEIGHT*.5,ROOM_DEPTH-.018),Vector3(ROOM_WIDTH,ROOM_HEIGHT,.025),inside)
	_build_upper_level(inside)
	# Two actual side rooms open off a central corridor, each with a framed
	# 1.9 m passage. All partitions are registered in stage zero so later
	# decoration can never create a new wall inside an occupied player.
	var divider := _mat(Color("858581"))
	var first_end := SIDE_PASSAGE_CENTER - SIDE_PASSAGE_WIDTH*.5
	var second_start := SIDE_PASSAGE_CENTER + SIDE_PASSAGE_WIDTH*.5
	for side in [-1.0,1.0]:
		var x: float = side * HALL_HALF
		_section("RoomDivider",Vector3(x,ROOM_HEIGHT*.5,(PARTITION_START+first_end)*.5),Vector3(.18,ROOM_HEIGHT,first_end-PARTITION_START),divider)
		_section("RoomDivider",Vector3(x,ROOM_HEIGHT*.5,(second_start+ROOM_DEPTH)*.5),Vector3(.18,ROOM_HEIGHT,ROOM_DEPTH-second_start),divider)
		_section("RoomLintel",Vector3(x,(DOOR_HEIGHT+ROOM_HEIGHT)*.5,SIDE_PASSAGE_CENTER),Vector3(.18,ROOM_HEIGHT-DOOR_HEIGHT,SIDE_PASSAGE_WIDTH),divider)
		# Front walls make these real rooms rather than simple bays; the
		# central corridor stays clear from the street to the rear wall.
		var side_width := half-HALL_HALF-.09
		_section("RoomFront",Vector3(side*(HALL_HALF+.09+side_width*.5),ROOM_HEIGHT*.5,PARTITION_START),Vector3(side_width,ROOM_HEIGHT,.18),divider)
	_flush_interior_visuals()

func _build_upper_level(inside: Material) -> void:
	# Clear the entire ramp shaft at stage zero. All walking surfaces and
	# guardrails belong to the same immutable parcel collision body.
	var slab := _mat(Color("747b80"))
	var rail := _mat(Color("47555d"))
	var west_width := ROOM_WIDTH*.5-HALL_HALF
	var east_width := ROOM_WIDTH*.5+HALL_HALF
	var shaft_start := RAMP_START-.45
	_section("UpperMainFloor",Vector3((ROOM_WIDTH*.5-HALL_HALF)*.5,ROOM_HEIGHT-.09,ROOM_DEPTH*.5),Vector3(east_width,.18,ROOM_DEPTH),slab)
	_section("UpperWestFront",Vector3(RAMP_X,ROOM_HEIGHT-.09,shaft_start*.5),Vector3(west_width,.18,shaft_start),slab)
	_section("UpperLanding",Vector3(RAMP_X,ROOM_HEIGHT-.09,(RAMP_END+ROOM_DEPTH)*.5),Vector3(west_width,.18,ROOM_DEPTH-RAMP_END),slab)
	# Sloped solid, with its upper plane exactly matching both floor heights.
	var run := RAMP_END-RAMP_START
	var angle := -atan2(ROOM_HEIGHT,run)
	var length := Vector2(run,ROOM_HEIGHT).length()
	var normal := Basis(Vector3.RIGHT,angle)*Vector3.UP
	var midpoint := Vector3(RAMP_X,ROOM_HEIGHT*.5,(RAMP_START+RAMP_END)*.5)-normal*.10
	_section("AccessRamp",midpoint,Vector3(west_width-.16,.20,length),slab,angle)
	# Upper-level edges facing the shaft cannot be walked through.
	_section("UpperGuard",Vector3(-HALL_HALF+.06,ROOM_HEIGHT+.55,(shaft_start+RAMP_END)*.5),Vector3(.12,1.1,RAMP_END-shaft_start),rail)
	_section("UpperGuardFront",Vector3(RAMP_X,ROOM_HEIGHT+.55,shaft_start-.06),Vector3(west_width,1.1,.12),rail)
	# Close the narrow drop between the ramp and east-side shaft wall.
	_section("RampRail",midpoint+normal*.72+Vector3(west_width*.5-.12,0,0),Vector3(.12,1.1,length),rail,angle)
	_visual("UpperRearFinish",Vector3(0,(UPPER_HEIGHT+ROOM_HEIGHT)*.5,ROOM_DEPTH-.018),Vector3(ROOM_WIDTH,ROOM_HEIGHT,.025),inside)
	_visual("UpperCeiling",Vector3(0,UPPER_HEIGHT-.018,ROOM_DEPTH*.5),Vector3(ROOM_WIDTH,.025,ROOM_DEPTH),_mat(Color("b1a9a1")))
	for side in [-1.0,1.0]:
		_visual("UpperSideFinish",Vector3(side*(ROOM_WIDTH*.5-.018),(UPPER_HEIGHT+ROOM_HEIGHT)*.5,ROOM_DEPTH*.5),Vector3(.025,ROOM_HEIGHT,ROOM_DEPTH),inside)

func dress(district: String, _accent: Color, variant: int, coffee := false) -> void:
	if _dressed:
		return
	_dressed = true
	var industrial := district in ["WEST DOCKS","SOUTHWORKS","BRICKWATER"]
	var office := district in ["GLASSLINE","HORIZON GARDENS"]
	# The lifting ramp, vestibule swing and two cross-passages stay clear.
	for side: float in [-1,1]:
		for z: float in [2.8,6.2,11.,14.8]:
			if not arms_id.is_empty() and z < 3.0:
				continue
			if side<0 and z>=9.:
				continue
			var label := "Mill"
			if not coffee:
				if industrial:
					label="Bench" if (z<6 or z>12) else "Files"
				elif office:
					label="Workdesk" if side>0 else "Files"
				elif z>9 or (z==6.2 and variant%2==0):
					label="Files"
			var yaw := -side*PI*.5 if label in ["Bench","Workdesk"] else 0.
			var pos := Vector3(3.55*side,0,z)
			_fitted(label,pos,yaw,variant%3)
			if coffee:
				_worktop_anchors.append(pos+Vector3.UP*1.12)
	# Low-cost luminous fixtures; a single local light follows the player.
	for z in [2.3,6.1,10.7,14.5]:
		_visual("CeilingFixture",Vector3(0,ROOM_HEIGHT-.13,z),Vector3(3.0,.12,.42),_mat(Color("d8dad2"),true))

	for z in [2.8,6.2,10.0,13.0]:
		_visual("UpperFixture",Vector3(0,UPPER_HEIGHT-.13,z),Vector3(3.0,.12,.42),_mat(Color("d8dad2"),true))
		_fitted("Workdesk" if office or z<8 else "Files",Vector3(3.55,ROOM_HEIGHT,z),-PI*.5,variant%3)
	_flush_interior_visuals()

func fit_dealer(id: String) -> void:
	arms_id = id
	var site: Dictionary = ArmsDealer.STORES[id]
	var counter := Gear.piece("counter")
	var rack := Gear.piece("rack")
	var lockers := Gear.piece("lockers")
	lockers.position = Vector3(-4.72, 0, 2.98)
	counter.position = Vector3(-3.16, 0, 2.98)
	rack.position = Vector3(4.72, 0, 2.8)
	rack.rotation.y = PI
	for prop: MeshInstance3D in [counter, rack, lockers]:
		_furniture_collision(prop.name, prop.get_aabb(), prop.transform)
		prop.visibility_range_end = 45
		add_child(prop)
	var sample := Gear.piece(site.feature)
	sample.rotation.z = PI * .5
	sample.position = Vector3(-3.16, 1.024 - sample.get_aabb().position.x, 3.0)
	sample.visibility_range_end = 16
	add_child(sample)
	for row in 3:
		var display := Gear.piece(["pulse", site.feature, "arc"][row])
		display.position = Vector3(4.543, .698 + row * .5 - display.get_aabb().position.y, 2.8 + (row - 1) * .48)
		display.rotation.y = PI
		display.visibility_range_end = 16
		add_child(display, true)
# Old saves can occupy a former gap against the wall. Move only a
# capsule that would now overlap the fitted furniture into the aisle.
func safe_dealer_spawn(at: Vector3) -> Vector3:
	if not arms_id.is_empty():
		for label in ["CounterCollision", "RackCollision", "LockersCollision"]:
			var solid := get_node(label) as CollisionShape3D
			var half := (solid.shape as BoxShape3D).size * .5
			var p := solid.to_local(at).abs()
			if p.y < half.y + .9 and p.x < half.x + .38 and p.z < half.z + .38:
				return to_global(Vector3(0, to_local(at).y, 3.0))
	return at

func arms_reachable(at: Vector3) -> bool:
	if arms_id.is_empty() or not contains(at):
		return false
	var p := to_local(at)
	return p.x >= -2.79 and p.x < -1.22 and absf(p.z - 2.98) <= 1.12 and p.y < 2.0

func _staff_dealer() -> void:
	var site: Dictionary = ArmsDealer.STORES[arms_id]
	_dealer = DealerRig.new()
	_dealer.name = "ArmsDealer"
	_dealer.set_pedestrian_model(ResidentCast.MODELS[2 if arms_id == "breakline" else 1])
	_dealer.position = Vector3(-3.99, 0, 2.98)
	_dealer.rotation.y = PI / 2
	_dealer.set_meta("display_name", site.clerk)
	add_child(_dealer)
	_dealer.set_activity("IDLE")
	_dealer.set_crew_finish(Color(site.coat), Color("282e32"))
	_dealer.set_motion_identity(arms_id.hash())

## Original shop dressing, with the same collision-first streamed shell.
func prepare_clothing_store(store_id:String) -> void:
	if _dressed or not ClothingStore.STORES.has(store_id):
		return
	_dressed=true
	clothing_store_id=store_id
	var black := _mat(Color(ClothingStore.THEMES[store_id]["base"]))
	# All four permanent obstacles and their matching solids precede
	# merchandise. No collision is added during the later display stage.
	_section("Furnishing",Vector3(-3.55,.52,2.8),Vector3(1.65,1.04,1.7),black)
	for z in [2.6,6.3,11.8]:
		_section("Furnishing",Vector3(3.58,.45,z),Vector3(1.45,.90,1.55),black)
	_flush_interior_visuals()

func dress_clothing_store(store_id:String=ClothingStore.ID) -> void:
	if _dressed or not ClothingStore.STORES.has(store_id):
		return
	prepare_clothing_store(store_id)
	finish_displays()
	install_clerk()

func finish_displays() -> void:
	if _displays_ready:
		return
	_displays_ready = true
	if physical_venue_id == "helix_espresso":
		HospitalityArt.dress_physical_cafe(self, _worktop_anchors)
		_worktop_anchors.clear()
	if clothing_store_id.is_empty():
		return
	var store_id := clothing_store_id
	var store:Dictionary=ClothingStore.STORES[store_id]
	var theme:Dictionary=ClothingStore.THEMES[store_id]
	var black:=_mat(Color(theme["base"]))
	var oak:=_mat(Color(theme["wood"]))
	var brass:=_mat(Color(theme["trim"]))
	# Counter against west wall; center route and side passages remain open.
	_visual("Worktop",Vector3(-3.55,1.07,2.8),Vector3(1.75,.10,1.8),oak)
	_visual("Worktop",Vector3(-3.35,1.22,2.65),Vector3(.32,.23,.22),black)
	var display:Array=[]
	for stock_id in store["stock"]:
		if Wardrobe.valid_id(stock_id) and stock_id!=Wardrobe.DEFAULT:
			display.append(stock_id)
		elif Wardrobe.piece_valid(stock_id) and Wardrobe.PIECES[stock_id]["slot"] in ["jacket","pants"]:
			display.append(stock_id)
	# Put the newest collection on the front fixtures; preserve a stable display order.
	display.reverse()
	# Three collision-backed display fixtures with folded colorways.
	var fixture_index:=0
	for z in [2.6,6.3,11.8]:
		_visual("Worktop",Vector3(3.58,.93,z),Vector3(1.52,.08,1.63),oak)
		_visual("Worktop",Vector3(4.19,1.53,z),Vector3(.055,1.15,1.43),brass)
		for i in range(3):
			var id:String=display[(fixture_index*3+i)%display.size()]
			var item:Dictionary=Wardrobe.ITEMS[id] if Wardrobe.valid_id(id) else Wardrobe.PIECES[id]
			var tint:Color=item["jacket"] if Wardrobe.valid_id(id) else item["tint"]
			var at:=Vector3(3.48,1.15,z-.48+float(i)*.48)
			for layer in range(3):
				_visual("Worktop",Vector3(at.x,1.00+float(layer)*.065,at.z),Vector3(.60,.058,.36),_mat(tint.darkened(.24+float(layer)*.06)))
			var shape:="display_cargo" if Wardrobe.piece_valid(id) and item["slot"]=="pants" else "display_jacket"
			var garment:=FashionMeshes.build(shape,tint.darkened(.25),tint.darkened(.44),.72)
			if garment!=null:
				garment.position=Vector3(4.04,1.57,at.z)
				garment.rotation.y=-PI/2
				add_child(garment)
			var listing:=Wardrobe.listing(id)
			_shop_label("$%d" % listing["price"],Vector3(2.79,1.04,at.z),.002,-PI/2)
		fixture_index+=1
	for z in [2.3,6.1,10.7,14.5]:
		_visual("CeilingFixture",Vector3(0,ROOM_HEIGHT-.13,z),Vector3(2.6,.12,.42),_mat(Color(theme["light"]),true))
	# Branded sign panels, counter point-of-sale and merchandise tags.
	_visual("Worktop",Vector3(4.68,2.0,8.2),Vector3(.07,1.1,1.2),black)
	_visual("Worktop",Vector3(-3.82,1.24,2.25),Vector3(.30,.28,.12),black)
	_visual("Worktop",Vector3(-3.65,1.23,2.25),Vector3(.018,.20,.09),_mat(Color("90c4b1"),true))
	_visual("Worktop",Vector3(-3.15,1.14,3.15),Vector3(.22,.028,.16),brass)
	for z in [2.6,6.3,11.8]:
		_visual("Worktop",Vector3(2.82,.99,z),Vector3(.045,.12,.65),brass)
	_shop_label(str(theme["tag"]),Vector3(0,2.66,4.1),.003,PI)
	_shop_label(str(store["name"]),Vector3(4.62,2.12,8.2),.003,-PI/2)
	_shop_label("USD / BTC ACCEPTED",Vector3(-3.50,1.83,2.8),.003,PI)
	_shop_label("FITTING / LOOK GOOD. FEEL LIKE YOURSELF.",Vector3(3.45,2.25,6.3),.003,-PI/2)
	_shop_label(str(store["name"])+" / "+str(store["district"]),Vector3(0,2.95,4.1),.005,PI)
	_shop_label("FITTING / CHECKOUT",Vector3(-3.55,2.28,2.8),.004,PI)
	_shop_label(str(store["style"])+" / COLLECTION EXAMPLES",Vector3(3.45,2.25,2.6),.003,PI)
	_dress_retail_feature(store_id,theme,black,oak,brass)
	_dress_headwear(store["stock"],oak)
	# Unpriced samples for future fitted releases; not checkout inventory.
	var sample_tee:=FashionMeshes.build("display_tee",Color(theme["coat"]),Color(theme["trim"]),.65)
	if sample_tee!=null:
		sample_tee.position=Vector3(4.12,2.40,9.2)
		sample_tee.rotation.y=-PI/2
		add_child(sample_tee)
		_shop_label("COLLECTION SAMPLE",Vector3(4.0,2.05,9.2),.002,-PI/2)
	var sample_boot:=FashionMeshes.build("display_boot",Color(theme["base"]),Color(theme["trim"]),.85)
	if sample_boot!=null:
		sample_boot.position=Vector3(3.90,1.00,11.80)
		sample_boot.rotation.y=-PI/2
		add_child(sample_boot)

	_dress_patch_display(store["stock"],black)
	_flush_interior_visuals()

func install_clerk() -> void:
	if clothing_store_id.is_empty() or is_instance_valid(_clothing_clerk):
		return
	var store_id := clothing_store_id
	var store: Dictionary = ClothingStore.STORES[store_id]
	var theme: Dictionary = ClothingStore.THEMES[store_id]
	_clothing_clerk=ShopClerk.new()
	_clothing_clerk.call("configure_staff",{"id":store_id+"_clerk","name":theme["clerk"],"role":str(store["name"])+" shopkeeper","activity":"TYPE","seated":false,"palette":theme["palette"],"phase":1.4,"outfit":"retail","hair":theme["hair"],"glasses":store_id!="nocturne","coat":Color(theme["coat"]),"height":.92,"width":.78})
	_clothing_clerk.name="ThreadlineClerk"
	_clothing_clerk.position=Vector3(-4.12,0,2.0)
	_clothing_clerk.rotation.y=PI/2
	add_child(_clothing_clerk)
	_clothing_clerk.process_mode=Node.PROCESS_MODE_DISABLED
	_clothing_clerk.hide()

# Shop-specific wall installations; leave the door, main corridor, ramp
# and side passages clear. All decor is static and uses the existing batches.
func _dress_retail_feature(id:String,theme:Dictionary,base:Material,wood:Material,trim:Material) -> void:
	var x:=4.63
	var z:=3.65
	var glow:=_mat(Color(theme["trim"]),true)
	var feature:String=theme["featured"]
	var tint:Color=Wardrobe.ITEMS[feature]["jacket"]
	_visual("Worktop",Vector3(x,2.35,z),Vector3(.10,1.2,1.6),base)
	match id:
		"vesper_threadline":
			# Woven patch wall, a repaired-jacket brand signature.
			for row in range(3):
				for col in range(5):
					var color:=Color(theme["trim"]).lerp(tint,float((row+col)%4)/4.0).darkened(.1)
					_visual("Worktop",Vector3(x-.075,2.12+row*.20,z-.56+col*.28),Vector3(.045,.14,.21),_mat(color))
		"quay_standard":
			# Tool-board ribs and canvas swatches, industrial hazard stripes.
			for i in range(7):
				_visual("Worktop",Vector3(x-.075,2.36,z-.63+i*.21),Vector3(.045,.85,.07),trim)
			for i in range(4):
				_visual("Worktop",Vector3(x-.12,2.25,z-.48+i*.32),Vector3(.075,.38,.24),_mat(tint.darkened(i*.12)))
		"vesper_line":
			# Tailor's fabric library, arranged by shade.
			for i in range(6):
				_visual("Worktop",Vector3(x-.09,2.34,z-.60+i*.24),Vector3(.10,.80,.18),_mat(tint.lerp(Color("ddd1bf"),i*.13)))
			_visual("Worktop",Vector3(x-.12,1.86,z),Vector3(.16,.045,1.47),wood)
		"nocturne":
			# Graphic violet bars in a dark frame; no flashing or strobe.
			for i in range(5):
				_visual("Worktop",Vector3(x-.08,2.2+i*.14,z),Vector3(.06,.036,1.28-i*.17),glow)
			_visual("Worktop",Vector3(x-.09,2.53,z),Vector3(.05,.60,.035),trim)
		"second_signal":
			for i in range(5):
				_visual("Worktop",Vector3(x-.08,2.12,z-.56+i*.28),Vector3(.05,.28,.21),_mat(tint.lerp(Color("d9bd58"),i*.18)))
			for i in range(3):
				_visual("Worktop",Vector3(x-.09,2.50,z-.48+i*.48),Vector3(.06,.32,.39),wood)
				_shop_label(["DIY","FIX","REUSE"][i],Vector3(x-.14,2.50,z-.48+i*.48),.0028,-PI/2)

		"obscura":
			# Sparse brass display and a single folded signature piece.
			for edge in [-.68,.68]:
				_visual("Worktop",Vector3(x-.08,2.35,z+edge),Vector3(.06,1.02,.026),trim)
			_visual("Worktop",Vector3(x-.16,2.18,z),Vector3(.20,.055,.85),trim)
			_visual("Worktop",Vector3(x-.16,2.29,z),Vector3(.19,.17,.54),_mat(tint))
	_shop_label(str(theme["feature"]),Vector3(x-.17,2.94,z),.0026,-PI/2)
	_shop_label("%s / $%d" % [Wardrobe.ITEMS[feature]["name"],Wardrobe.price(feature)],Vector3(x-.18,1.72,z),.0024,-PI/2)

# Two physical hat samples on the existing wall fixture, no new collision or light.
func _dress_headwear(stock:Array,wood:Material) -> void:
	var hats:Array=[]
	for id in stock:
		if Wardrobe.piece_valid(id) and Wardrobe.PIECES[id]["slot"]=="hat":
			hats.append(id)
	if hats.is_empty():
		return
	_visual("Worktop",Vector3(4.28,2.27,11.8),Vector3(.43,.07,1.45),wood)
	for i in range(mini(hats.size(),2)):
		var id:String=hats[i]
		var sample:=FashionAccessories.display_hat(id)
		if sample==null:
			continue
		sample.position=Vector3(4.25,2.36,11.45+float(i)*.70)
		sample.rotation.y=-PI/2
		add_child(sample)
		_shop_label("$%d" % Wardrobe.piece_price(id),Vector3(4.03,2.22,sample.position.z),.002,-PI/2)
	_shop_label("HEADWEAR",Vector3(4.02,2.65,11.8),.003,-PI/2)

# Bounded wall grid uses exact wearable textures and shelf prices.
func _dress_patch_display(stock:Array,base:Material) -> void:
	var patches:Array=[]
	for id in stock:
		if Wardrobe.piece_valid(id) and Wardrobe.PIECES[id]["slot"]=="patch":
			patches.append(id)
	if patches.is_empty():
		return
	var x:=4.64
	var z:=13.65
	_visual("Worktop",Vector3(x,2.13,z),Vector3(.08,1.10,1.65),base)
	for i in range(mini(patches.size(),8)):
		var id:String=patches[i]
		var card:=MeshInstance3D.new()
		card.name=id+"_display"
		var quad:=QuadMesh.new()
		quad.size=Vector2(.25,.25)
		card.mesh=quad
		var material:=StandardMaterial3D.new()
		material.albedo_texture=load("res://assets/textures/fashion/"+id+".svg") as Texture2D
		material.roughness=.94
		card.material_override=material
		var col:=i%4
		var row:=floori(float(i)/4.0)
		card.position=Vector3(x-.07,2.36-float(row)*.40,z-.54+float(col)*.36)
		card.rotation.y=-PI/2
		card.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(card)
		_shop_label("$%d" % Wardrobe.piece_price(id),card.position+Vector3(-.012,-.16,0),.002,-PI/2)
	_shop_label("LOCAL SIGNAL / PATCHES",Vector3(x-.07,2.71,z),.003,-PI/2)

func _shop_label(value:String,at:Vector3,pixel:float,yaw:float) -> void:
	var label:=Label3D.new()
	label.text=value
	label.position=at
	label.rotation.y=yaw
	label.font_size=40
	label.pixel_size=pixel
	label.modulate=Color("f4d9b0")
	label.outline_size=3
	add_child(label)

func clothing_greeting() -> String:
	if _clothing_greeted:
		return ""
	_clothing_greeted=true
	var theme:Dictionary=ClothingStore.THEMES[clothing_store_id]
	return str(theme["clerk"])+": "+str(theme["greet"])

func clothing_remark(purchased:bool=false) -> String:
	var theme:Dictionary=ClothingStore.THEMES[clothing_store_id]
	if purchased:
		return str(theme["clerk"])+": "+str(theme["receipt"])
	var lines:Array=["Good clothes do not have to come with a corporate badge.","The colors change under the streetlights.","Try the accessories with something you already own."]
	var line:String=lines[_clothing_remark_index%lines.size()]
	_clothing_remark_index+=1
	return str(theme["clerk"])+": "+line

func clothing_counter() -> Vector3:
	return to_global(ClothingStore.COUNTER)

func clothing_reachable(at:Vector3) -> bool:
	return ClothingStore.STORES.has(clothing_store_id) and contains(at) and at.distance_to(clothing_counter())<1.4

## Prototype furnishings, installed with collision in stage zero.
func dress_home(id: String) -> void:
	if _dressed:
		return
	_dressed = true
	home_id = id
	var timber := _mat(Color("604d40"))
	var linen := _mat(Color("536d77"))
	_section("Furnishing",Vector3(3.35,.28,13.9),Vector3(1.75,.56,2.25),timber)
	_visual("Worktop",Vector3(3.35,.70,13.9),Vector3(1.68,.28,2.14),linen)
	_visual("Worktop",Vector3(3.35,.89,14.64),Vector3(1.15,.12,.45),_mat(Color("d5ceba")))
	# Compact enclosed sleeping berth within the reused shell. Leave the
	# entrance at z=12 open, and keep the shared walking aisle unobstructed.
	var shell := _mat(Color("555d63"))
	_section("PodPartition",Vector3(2.35,1.1,14.05),Vector3(.12,2.2,2.55),shell)
	_visual("PodCeiling",Vector3(3.35,2.14,14.05),Vector3(2.0,.15,2.55),shell)
	_visual("PodLight",Vector3(3.35,2.04,13.65),Vector3(.75,.045,.18),_mat(Color("e0b587"),true))
	_section("Furnishing",Vector3(3.55,.72,6.0),Vector3(1.55,1.44,.85),timber)
	_section("Furnishing",Vector3(-3.55,.52,2.8),Vector3(1.65,1.04,1.45),timber)
	_visual("Worktop",Vector3(-3.55,1.08,2.8),Vector3(1.72,.10,1.55),_mat(Color("a69c85")))
	for z in [2.3,6.1,10.7,14.5]:
		_visual("CeilingFixture",Vector3(0,ROOM_HEIGHT-.13,z),Vector3(2.0,.12,.42),_mat(Color("f1d5ad"),true))
	_flush_interior_visuals()
	var wardrobe_label := Label3D.new()
	wardrobe_label.name = "WardrobeLabel"
	wardrobe_label.text = "WARDROBE"
	wardrobe_label.font_size = 28
	wardrobe_label.pixel_size = .005
	wardrobe_label.position = Vector3(3.55,1.7,5.52)
	wardrobe_label.rotation.y = PI
	wardrobe_label.modulate = Color("b4d7d4")
	add_child(wardrobe_label)

func home_action_point(action: String) -> Vector3:
	match action:
		"rest":
			return to_global(Vector3(3.35,1.15,12.0))
		"storage":
			return to_global(Vector3(3.55,1.15,7.45))
		"wardrobe":
			return to_global(Vector3(3.55,1.15,4.55))
		"exchange":
			return to_global(Vector3(-2.1,1.15,5.0))
		"save":
			return to_global(Vector3(-2.1,1.15,2.8))
	return Vector3.INF

func home_action(at: Vector3) -> String:
	if home_id.is_empty() or not contains(at):
		return ""
	for action in ["rest","storage","wardrobe","exchange","save"]:
		if at.distance_to(home_action_point(action)) < 1.1:
			return action
	return ""

func bind_physical_venue(id: String, staged := false) -> void:
	physical_venue_id = id
	# Existing lobby furniture supplies the actual service counter on the
	# left. A permanent label identifies the interaction from the entrance.
	if not staged:
		finish_displays()
	var label := Label3D.new()
	label.name = "PhysicalServiceCounter"
	label.text = "HELIX ESPRESSO / ORDER HERE"
	label.font_size = 24
	label.pixel_size = .006
	label.position = Vector3(-3.55,2.32,2.752)
	label.rotation.y = PI
	label.modulate = Color("85cad0")
	add_child(label)

func service_counter() -> Vector3:
	return to_global(Vector3(-2.35,1.15,2.8))

func service_reachable(at: Vector3) -> bool:
	return not physical_venue_id.is_empty() and contains(at) and at.distance_to(service_counter()) <= 1.65

func install_fitted_entry_art(source: PackedScene) -> void:
	# The current imported leaf includes its handle. Keep the hinge and
	# local reach target even when swapping that leaf for Quay's model.
	var art := source.instantiate() as Node3D
	if art == null:
		return
	art.name = "FittedDoorArt"
	door.add_child(art)
	(door.get_node("DoorLeaf") as MeshInstance3D).hide()
	var handle := door.get_node_or_null("InteractionHandle") as MeshInstance3D
	if handle:
		handle.hide()


func door_handle_anchor() -> Vector3:
	var handle := door.get_node_or_null("InteractionHandle") as Node3D
	# Match the fitted leaf width if the streamed art is not yet present.
	return handle.position+Vector3(0,0,-.10) if handle!=null else Vector3(-(DOOR_WIDTH-.08)+.26,1.13,-.18)

func doorway_reachable(at: Vector3) -> bool:
	var p := to_local(at)
	return absf(p.x)<2.0 and absf(p.z)<2.0 and p.y>=-.2 and p.y<2.8

func set_local_light(enabled: bool, at: Vector3 = Vector3.INF) -> void:
	if not arms_id.is_empty():
		if enabled and not is_instance_valid(_dealer):
			_staff_dealer()
		if is_instance_valid(_dealer):
			var serving := enabled and at.is_finite() and to_local(at).y < ROOM_HEIGHT
			if _dealer.visible != serving:
				_dealer.visible = serving
				_dealer.process_mode = Node.PROCESS_MODE_INHERIT if serving else Node.PROCESS_MODE_DISABLED
			_dealer.set_attention_target(at, serving and arms_reachable(at))
	if is_instance_valid(_clothing_clerk):
		var occupied:=enabled and at.is_finite() and contains(at) and to_local(at).y<ROOM_HEIGHT
		if occupied!=_clothing_visit:
			_clothing_visit=occupied
			_clothing_clerk.visible=occupied
			_clothing_clerk.process_mode=Node.PROCESS_MODE_INHERIT if occupied else Node.PROCESS_MODE_DISABLED
			if not occupied:
				_clothing_greeted=false
		_clothing_clerk.call("attend",at,occupied and clothing_reachable(at))
	if enabled and not is_instance_valid(_lamp):
		_lamp = OmniLight3D.new()
		_lamp.name = "NearInteriorLight"
		_lamp.position = Vector3(0,ROOM_HEIGHT-.45,6.3)
		_lamp.omni_range = 12.0
		_lamp.light_energy = .9 if arms_id.is_empty() else 1.55
		_lamp.light_color = Color(ClothingStore.THEMES[clothing_store_id]["light"]) if ClothingStore.THEMES.has(clothing_store_id) else Color("f6dfbf")
		_lamp.shadow_enabled = false
		add_child(_lamp)
	if is_instance_valid(_lamp):
		_lamp.visible = enabled
		if enabled and at.is_finite():
			# Reuse the same light on the occupied level. No additional
			# active lights are allocated when the player climbs the ramp.
			var p := to_local(at)
			var level := ROOM_HEIGHT if p.y >= ROOM_HEIGHT+.5 else 0.0
			_lamp.position = Vector3(0,level+ROOM_HEIGHT-.45,8.0 if level > 0.0 else (2.3 if not arms_id.is_empty() else 6.3))

func restore_safe_threshold(at: Vector3) -> void:
	var p := to_local(at)
	# An ordinary save stores the real player coordinates. If a save is
	# restored in the door plane, never reconstruct a closed leaf over it.
	if is_instance_valid(door) and absf(p.x) < DOOR_WIDTH*.5+.45 and absf(p.z-.16) < .65 and p.y < DOOR_HEIGHT+.3:
		door.call("restore_open",true)

func contains(at: Vector3) -> bool:
	var p := to_local(at)
	return absf(p.x)<ROOM_WIDTH*.5 and p.z>0.27 and p.z<ROOM_DEPTH and p.y>=-.1 and p.y<UPPER_HEIGHT

func room_at(at: Vector3) -> String:
	if not contains(at):
		return ""
	var p := to_local(at)
	if p.x < -HALL_HALF and p.z >= RAMP_START and p.z < RAMP_END:
		return "access_ramp"
	if p.y >= ROOM_HEIGHT+.5:
		return "upper_floor"
	if p.z < PARTITION_START:
		return "lobby"
	if absf(p.x) <= HALL_HALF:
		return "corridor"
	return "west_room" if p.x < 0.0 else "east_room"

func _mat(tint: Color, glow: bool = false) -> StandardMaterial3D:
	var key := tint.to_html(false)+str(glow)
	if not _materials.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_color = tint
		material.roughness = .82
		if glow:
			material.emission_enabled = true
			material.emission = tint
			material.emission_energy_multiplier = .65
		_materials[key] = material
	return _materials[key]

func _section(label: String, at: Vector3, size: Vector3, material: Material, angle: float = 0.0, draw := true) -> void:
	var collision := CollisionShape3D.new()
	collision.name = label+"Collision"
	if not _shapes.has(size):
		var box := BoxShape3D.new()
		box.size = size
		_shapes[size] = box
	collision.shape = _shapes[size]
	collision.position = at
	collision.rotation.x = angle
	add_child(collision,true)
	if not draw:
		return
	_visual(label,at,size,material,angle)
	# Only proven opaque, stationary solid masses. Never cover the doorway,
	# glass façades, furnished rooms, ramps, or moving door leaf.
	# Looking inland from the harbor, the near side returns also hide the
	# district beyond. Use only actual opaque shell volumes, in lot space.
	if not _opaque_exterior or angle != 0.0:
		return
	if (_opaque_occlusion_pilot or _quay_culling) and label in ["RearMass","UpperMass","SideMass"]:
		_add_mass_occluder(label, at, size)

func _add_mass_occluder(label: String, at: Vector3, size: Vector3) -> void:
	# Inset each face by 10cm: never extend beyond the actual visual box.
	var inset := size - Vector3.ONE * .20
	if inset.x <= 0.0 or inset.y <= 0.0 or inset.z <= 0.0:
		return
	var box := BoxOccluder3D.new()
	box.size = inset
	var instance := OccluderInstance3D.new()
	instance.name = label + "Occluder"
	instance.occluder = box
	instance.position = at
	add_child(instance, true)

func get_interior_batch_stats() -> Dictionary:
	return {"batches":_interior_batches,"instances":_interior_instances}

func _fitted(label: String, bottom: Vector3, yaw: float, variant: int) -> void:
	var mesh := Street.mesh_for(label,variant)
	var bounds := mesh.get_aabb()
	var pose := Transform3D(Basis(Vector3.UP,yaw),bottom)
	_furniture_collision(label, bounds, pose)
	var key: String=label+str(variant)+str(bottom.y>=ROOM_HEIGHT)
	if not _pending_visuals.has(key):
		_pending_visuals[key]={"mesh":mesh,"material":null,"transforms":[]}
	_pending_visuals[key].transforms.append(pose)

func _furniture_collision(label: String, bounds: AABB, pose: Transform3D) -> void:
	var solid := CollisionShape3D.new()
	var size:=bounds.size
	if not _shapes.has(size):
		var box:=BoxShape3D.new()
		box.size=size
		_shapes[size]=box
	solid.shape=_shapes[size]
	solid.transform=pose.translated_local(bounds.get_center())
	solid.name=label+"Collision"
	add_child(solid,true)

func _flush_interior_visuals() -> void:
	# Local-space per-material batches are owned by this streamed lot.
	# Keep the real collision shapes, moving door, and exterior meshes
	# independent. Splitting floors keeps culling reasonably granular.
	for key in _pending_visuals:
		var bucket: Dictionary = _pending_visuals[key]
		var transforms: Array = bucket["transforms"]
		var structure: bool = bucket.get("structure",false)
		var batch: MultiMesh = _structure_batches.get(key) if structure else null
		if batch == null:
			batch = MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = bucket.get("mesh",_unit)
			batch.instance_count = transforms.size()
			var upload_started := StreamProfile.begin()
			if _bulk_interior_upload:
				batch.buffer = RenderBatchOwner.pack_transforms(transforms)
			else:
				for i in transforms.size():
					batch.set_instance_transform(i,transforms[i])
			StreamProfile.end(upload_started, "interior_bulk_upload" if _bulk_interior_upload else "interior_scalar_upload", transforms.size())
			if structure:
				_structure_batches[key] = batch
		var view := MultiMeshInstance3D.new()
		view.name = "PartitionBatch" if structure else "InteriorBatch"
		view.multimesh = batch
		view.material_override = bucket["material"]
		if not structure:
			view.visibility_range_end = 45.0
			view.visibility_range_end_margin = 5.0
			view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_interior_batches += 1
			_interior_instances += transforms.size()
		add_child(view,true)
	_pending_visuals.clear()

func _visual(label: String, at: Vector3, size: Vector3, material: Material, angle: float = 0.0) -> void:
	# Leave collision and door motion independent. Group the shaft by
	# surface, not centroid height (the sloping rail crosses both floors).
	var shaft := label in ["UpperMainFloor","UpperWestFront","UpperLanding","AccessRamp",
		"UpperGuard","UpperGuardFront","RampRail"]
	var structure := shaft or label in ["InteriorWall","InteriorBack","RoomDivider",
		"RoomLintel","RoomFront","UpperSideFinish","UpperRearFinish"]
	if structure or label in ["Furnishing","Worktop","CeilingFixture","UpperFixture","UpperWorkstation"]:
		var key := "%d:%d:%d" % [material.get_instance_id(),int(shaft or at.y >= ROOM_HEIGHT),int(structure)]
		if not _pending_visuals.has(key):
			_pending_visuals[key] = {"material":material,"transforms":[],"structure":structure}
		var transform := Transform3D(Basis(Vector3.RIGHT,angle).scaled_local(size),at)
		_pending_visuals[key]["transforms"].append(transform)
		return
	var view := MeshInstance3D.new()
	view.name = label
	view.mesh = _unit
	view.scale = size
	view.position = at
	view.rotation.x = angle
	view.material_override = material
	add_child(view,true)
