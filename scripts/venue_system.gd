extends Node3D
const FirstShift = preload("res://scripts/first_shift_fit.gd")
var _kitchen_steam: MeshInstance3D
var _shutter: MeshInstance3D
var _server: Node3D
const AudioMix = preload("res://scripts/audio_mix.gd")
const Satire=preload("res://scripts/street_satire.gd")
const SOUNDCHECK="soundcheck_pass"
const MUSIC_REPUTATION=100
const PocketBeat=preload("res://assets/instruments/pocketbeat_m3.glb")
var _sampler_display:Node3D
const AmbientGuitar=preload("res://scripts/ambient_guitar_performer.gd")
var _lantern_guitar:Node3D
const AmbientSynth=preload("res://scripts/ambient_synth_performer.gd")
var _static_room_performer:Node3D
var _daddy_stanky:Node3D
var _stanky_show_active:=false
const MusicVisual=preload("res://scripts/pedestrian_rig_visual.gd")
const Cast = preload("res://scripts/resident_cast.gd")
const FRONTAGE_TOP = .19 + .09 * .5
var _blue_hour_performer:Node3D
var _blue_hour_rig:Node3D
var _band_flyers:Dictionary={}
var _band_promotion_text:=""
const Breaker=preload("res://assets/instruments/ironwake_breaker_g6.glb")
const Dredge=preload("res://assets/instruments/ironwake_dredge_b4.glb")
var _string_display:Node3D
## Morrow Bay's authored social hubs: fixed addresses, opening hours, readable
## streetfront set dressing, services and four directed side-story contracts.
## The seed never changes a venue's address, contact or narrative identity.
const Materials = preload("res://scripts/material_library.gd")
const WorldPlan = preload("res://scripts/world_plan.gd")
const VenueAmbience = preload("res://scripts/venue_ambience.gd")
const CELL = 58.0
const INTERACT_RANGE = 5.5

const VENUES = [
	{"id": "insert_coin", "name": "INSERT COIN", "kind": "ARCADE", "ix": 1, "iz": 2, "side": 0, "opens": 14.0, "closes": 3.0, "price": 0, "host": "Rook", "flavor": "Independent games. No shareholders. No server required.", "item": "Free practice"},
	{"id": "moon_noodles", "name": "MOON NOODLES", "kind": "STALL", "ix": -3, "iz": -3, "side": 0, "opens": 11.0, "closes": 2.0, "price": 16, "host": "Auntie Sol", "flavor": "Steam, star anise and courier gossip.", "item": "Hot noodle bowl"},
	{"id": "lantern_cup", "name": "LANTERN CUP", "kind": "CAFE", "ix": -2, "iz": -3, "side": 1, "opens": 6.0, "closes": 22.0, "price": 18, "host": "Mara", "flavor": "Half the neighborhood runs on its dark roast.", "item": "Double espresso"},
	{"id": "ink_tonic", "name": "INK & TONIC", "kind": "BAR", "ix": -1, "iz": -1, "side": 0, "opens": 17.0, "closes": 3.0, "price": 24, "host": "The Archivist", "flavor": "Quiet booths and stories that never reach the police.", "item": "An anonymous introduction"},
	{"id": "helix_espresso", "name": "HELIX ESPRESSO", "kind": "CAFE", "ix": 0, "iz": -3, "side": 1, "opens": 5.0, "closes": 20.0, "price": 20, "host": "Ev", "flavor": "Perfect pours beneath the corporate rail.", "item": "Recovery coffee"},
	{"id": "afterimage", "name": "AFTERIMAGE LOUNGE", "kind": "BAR", "ix": 1, "iz": -2, "side": 0, "opens": 18.0, "closes": 4.0, "price": 30, "host": "Iris", "flavor": "Deals are made over glass and broken projections.", "item": "Low-profile meeting"},
	{"id": "prism_club", "name": "PRISM CLUB", "kind": "CLUB", "ix": 2, "iz": -1, "side": 1, "opens": 20.0, "closes": 5.0, "price": 38, "host": "DJ Lumen", "flavor": "A bass-heavy refuge from corporate schedules.", "item": "Quiet-room cover"},
	{"id": "dock_nine", "name": "DOCK NINE SOCIAL", "kind": "BAR", "ix": -3, "iz": 0, "side": 0, "opens": 15.0, "closes": 2.0, "price": 22, "host": "Old Ren", "flavor": "Shift workers trade stories under copper lamps.", "item": "Safehouse tip"},
	{"id": "furnace_skewers", "name": "FURNACE SKEWERS", "kind": "STALL", "ix": -2, "iz": 1, "side": 1, "opens": 12.0, "closes": 1.0, "price": 17, "host": "Nell", "flavor": "Charcoal smoke and stubborn neighborhood pride.", "item": "Midnight skewers"},
	{"id": "copper_cup", "name": "COPPER CUP", "kind": "CAFE", "ix": -1, "iz": 2, "side": 0, "opens": 6.0, "closes": 19.0, "price": 15, "host": "Hal", "flavor": "A tiny espresso counter built from scrap brass.", "item": "Restorative coffee"},
	{"id": "static_room", "name": "STATIC ROOM", "kind": "CLUB", "ix": 2, "iz": 1, "side": 0, "opens": 21.0, "closes": 5.0, "price": 45, "host": "Nyx", "flavor": "No cameras. Violet light. Daddy Stanky, underground legend, holds court out front after 9 PM.", "item": "Anonymous floor pass"},
	{"id": "neon_bao", "name": "NEON BAO", "kind": "STALL", "ix": 0, "iz": 1, "side": 1, "opens": 14.0, "closes": 4.0, "price": 19, "host": "Jun", "flavor": "A midnight counter where even rivals share a table.", "item": "Steamed bao"},
	{"id": "blue_hour", "name": "BLUE HOUR", "kind": "CLUB", "ix": 2, "iz": 2, "side": 0, "opens": 19.0, "closes": 4.0, "price": 35, "host": "Rae", "flavor": "Live light sculptures over a sunken dance floor.", "item": "Back-door discretion"}
]

const SIDE_JOBS = [
	{"id": "midnight_thermos", "title": "THE MIDNIGHT THERMOS", "from": "moon_noodles", "to": "copper_cup", "reward": 180,
		"brief": "Auntie Sol needs a sealed thermos delivered to Hal before the next shift.", "ending": "Hal takes the thermos. The dock workers get breakfast after all."},
	{"id": "dead_frequency", "title": "DEAD FREQUENCY", "from": "ink_tonic", "to": "static_room", "reward": 265,
		"brief": "Carry an analog recording to Nyx. Keep it off the public data grid.", "ending": "Nyx recognizes the voice on the recording and pays for discretion."},
	{"id": "glass_invoice", "title": "THE GLASS INVOICE", "from": "afterimage", "to": "dock_nine", "reward": 230,
		"brief": "A private receipt shows who is buying the district's power rights.", "ending": "Old Ren files the invoice where the corporation cannot rewrite it."},
	{"id": "last_shift_recipe", "title": "LAST SHIFT RECIPE", "from": "furnace_skewers", "to": "neon_bao", "reward": 150,
		"brief": "Nell wants Jun to try her late father's recipe before the market closes.", "ending": "Jun puts the recipe on the menu. The old district lives another night."},
	{"id":"soundcheck_pass","title":"SOUNDCHECK PASS","from":"static_room","to":"blue_hour","reward":125,"min_cred":MUSIC_REPUTATION}
]

const KIND_COLOR = {
	"STALL": Color("f6ac68"),
	"CAFE": Color("85cad0"),
	"BAR": Color("e2a0a3"),
	"CLUB": Color("db80e8"),
	"ARCADE": Color("72d7cf")
}

var _venue_index: Dictionary = {}
var _venue_positions: Dictionary = {}
static var _fixture_boxes: Dictionary = {}
static var _fixture_materials: Dictionary = {}
var _nodes: Dictionary = {}
var _sign_materials: Dictionary = {}
var _open_labels: Dictionary = {}
var _patrons: Dictionary = {}
var _lights: Array[OmniLight3D] = []
var _focus := Vector3.ZERO
var _hour := 19.25
var _last_lighting_writes := 0
var _refresh_timer := 0.0
var _map_pins: Array[Dictionary] = []
var _ambience: Dictionary = {}

func _init() -> void:
	# Immutable authored catalog: one index and position calculation per ID.
	for venue: Dictionary in VENUES:
		var id: String = venue["id"]
		assert(not _venue_index.has(id), "Duplicate venue ID: " + id)
		_venue_index[id] = venue
		_venue_positions[id] = _catalog_position(venue)

func _ready() -> void:
	const Depth = preload("res://scripts/rigid_depth.gd")
	var unit := BoxMesh.new()
	unit.size = Vector3.ONE
	for venue in VENUES:
		_build_venue(venue)
		var id: String = venue["id"]
		Depth.fixtures(_nodes[id],unit)
		for patron: Node3D in _patrons[id]:
			Depth.patron(patron.get_node("CharacterRig"))
	for index in range(2):
		var pool_light := OmniLight3D.new()
		pool_light.name = "LocalVenueLight_%d" % index
		pool_light.omni_range = 13.0
		pool_light.light_energy = 0.0
		pool_light.shadow_enabled = false
		pool_light.visible = false
		add_child(pool_light)
		_lights.append(pool_light)
	_refresh()

func _process(delta: float) -> void:
	_refresh_timer += delta
	if _refresh_timer >= 0.45:
		_refresh_timer = 0.0
		_refresh()

func set_focus(position: Vector3) -> void:
	_focus = position

func set_hour(hour: float) -> void:
	_hour = fposmod(hour, 24.0)
	_refresh()

func get_map_pins() -> Array[Dictionary]:
	return _map_pins

func witness_candidates(target: Vector3) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for venue_id in _patrons:
		for patron in _patrons[venue_id]:
			var p := patron as Node3D
			if p.is_visible_in_tree() and p.global_position.distance_squared_to(target) <= 30.0 * 30.0:
				# Exterior patrons are authored with their faces toward -Z.
				result.append({"eye": p.global_position + Vector3.UP * 1.56, "facing": -p.global_basis.z, "police": false})
	return result

func get_venue_count() -> int:
	return _nodes.size()

func venue_by_id(venue_id: String) -> Dictionary:
	return _venue_index.get(venue_id, {})

func job_by_id(job_id: String) -> Dictionary:
	for job in SIDE_JOBS:
		if str(job["id"]) == job_id:
			return _job_details(job)
	return {}

func job_from(venue_id: String) -> Dictionary:
	for job in SIDE_JOBS:
		if str(job["from"]) == venue_id:
			return _job_details(job)
	return {}

func venue_position(venue_id: String) -> Vector3:
	return _venue_positions.get(venue_id, Vector3.ZERO)

static func _catalog_position(venue: Dictionary) -> Vector3:
	var center := Vector3((float(venue["ix"]) + 0.5) * CELL, 0.0,
		(float(venue["iz"]) + 0.5) * CELL)
	var x := -10.5 if int(venue["side"]) == 0 else 10.5
	# The curbside interaction point is on the authored sidewalk, not in traffic.
	return center + Vector3(x, 1.15, -19.3)

func nearest_venue(at: Vector3, radius: float = INTERACT_RANGE) -> Dictionary:
	var selected := {}
	var minimum := radius
	for venue in VENUES:
		var point := venue_position(str(venue["id"]))
		var distance := Vector2(at.x - point.x, at.z - point.z).length()
		if distance <= minimum:
			minimum = distance
			selected = venue
	return selected

func is_open(venue_id: String, hour: float = -1.0) -> bool:
	var venue := venue_by_id(venue_id)
	if venue.is_empty():
		return false
	var now := _hour if hour < 0.0 else fposmod(hour, 24.0)
	var opens: float = venue["opens"]
	var closes: float = venue["closes"]
	if opens < closes:
		return now >= opens and now < closes
	return now >= opens or now < closes

func get_lighting_state(venue_id: String) -> Dictionary:
	var material: StandardMaterial3D = _sign_materials.get(venue_id)
	return {"open": is_open(venue_id), "energy": material.emission_energy_multiplier if material != null else -1.0}

func get_soundscape_count() -> int:
	return VenueAmbience.soundscape_count()

func get_audio_player_count() -> int:
	return _ambience.size()

func get_active_audio_count() -> int:
	var count := 0
	for player in _ambience.values():
		if (player as AudioStreamPlayer3D).playing:
			count += 1
	return count

func get_active_light_count() -> int:
	var total := 0
	for lamp in _lights:
		if lamp.visible:
			total += 1
	return total

func service_effect(kind: String) -> Dictionary:
	match kind:
		"STALL":
			return {"heal": 28.0, "heat": 0.0}
		"CAFE":
			return {"heal": 20.0, "heat": 0.0}
		"BAR":
			return {"heal": 0.0, "heat": 0.65}
		"CLUB":
			return {"heal": 0.0, "heat": 1.0}
	return {"heal": 0.0, "heat": 0.0}

func _build_venue(venue: Dictionary) -> void:
	var venue_id: String = venue["id"]
	var kind: String = venue["kind"]
	var accent: Color = KIND_COLOR[kind]
	var sidewalk := venue_position(venue_id)
	var front := Node3D.new()
	front.name = venue_id
	front.position = sidewalk + Vector3(0.0, -1.15, 2.3)
	add_child(front)
	_nodes[venue_id] = front
	if venue_id=="static_room":
		_build_stanky_flyer(front)
	if venue_id in ["copper_cup","dock_nine","blue_hour","static_room"]:
		var flyer:=_make_label(front,"",Vector3(-2.65,2.7,1.91),Color("e6a8cf"),12)
		flyer.name="BandFlyer"
		flyer.visible=false
		flyer.visibility_range_end=24.0
		_band_flyers[venue_id]=flyer
	_map_pins.append({
		"id": venue_id,
		"point": Vector2(sidewalk.x, sidewalk.z),
		"kind": kind,
		"open": false
	})
	# Pad, facade, lightbox and close-up pavement details form an authored
	# sidewalk vignette. No new collision body obstructs pedestrian movement.
	_box(front, Vector3(0.0, 0.19, -0.5), Vector3(8.4, 0.09, 5.3), Color("3d4350"), "PAVERS")
	var fitted := venue_id in ["moon_noodles","lantern_cup"]
	var existing_front := venue_id == "furnace_skewers"
	if existing_front:
		_box(front, Vector3(0.0, 2.35, 2.12), Vector3(8.5, 4.2, 0.22), Color("243146"))
		_box(front, Vector3(0.0, 4.25, 1.82), Vector3(8.3, 0.95, 0.24), Color("172335"))
	var neon := StandardMaterial3D.new()
	neon.albedo_color = accent
	neon.emission_enabled = true
	neon.emission = accent
	neon.emission_energy_multiplier = 0.0
	neon.metallic = 0.20
	neon.roughness = 0.4
	_sign_materials[venue_id] = neon
	if fitted:
		neon.albedo_color = Color.WHITE
		neon.emission = Color("ffd599")
		var fit := FirstShift.install(front, FirstShift.MOON if venue_id == "moon_noodles" else FirstShift.COFFEE, neon)
		if venue_id == "moon_noodles":
			_kitchen_steam = fit.get_node("Steam")
			_shutter = fit.get_node("Shutter")
	elif existing_front:
		_box(front, Vector3(0.0, 4.75, 1.55), Vector3(8.4, 0.09, 0.18), accent, "", neon)
		_box(front, Vector3(0.0, 3.75, 1.55), Vector3(8.4, 0.10, 0.18), accent, "", neon)
		_label(front, str(venue["name"]), Vector3(0.0, 4.24, 1.694), accent, 51)
	else:
		_label(front, str(venue["name"]), Vector3(0,3.947,.178), accent, 43)
	var hours := _make_label(front, "OPEN", Vector3(3.42, 4.24 if existing_front else 3.947, 1.694 if existing_front else .178), accent, 17)
	if fitted:
		hours.position = Vector3(3.33,3.87,-2.31)
		hours.font_size = 15
		hours.outline_size = 0
	_open_labels[venue_id] = hours
	match kind:
		"STALL":
			if not fitted:
				_build_stall(front, accent, neon)
		"CAFE":
			# Physical Helix lobby replaces the visual-only sidewalk counter.
			if not fitted and venue_id != "helix_espresso":
				_build_cafe(front, accent, neon)
			if venue_id=="copper_cup":
				_sampler_display=PocketBeat.instantiate() as Node3D
				_sampler_display.name="PocketBeatConsignment"
				_sampler_display.position=Vector3(0.45,1.676,0.57)
				_sampler_display.rotation.y=deg_to_rad(12.0)
				front.add_child(_sampler_display)
				_build_ironwake_display(front)
			if venue_id == "lantern_cup":
				_build_lantern_cup_streetfront(front)
		"BAR":
			_build_bar(front, accent, neon)
		"CLUB":
			_build_club(front, accent, neon)
	# Street furniture and non-colliding patrons share the frontage.
	_box(front, Vector3(-3.75, 0.24, -1.55), Vector3(0.65, 0.14, 0.64), Color("6d7784"))
	_box(front, Vector3(3.7, 0.24, -1.55), Vector3(0.64, 0.14, 0.65), Color("6d7784"))
	var patrons: Array[Node3D] = []
	if venue_id == "moon_noodles":
		# One existing resident works the pass. Preserve the population budget.
		var cook := _build_patron(front, Vector3(-.20,.3,.395), venue_id, 0)
		_server = cook.get_node("CharacterRig")
		patrons.append(cook)
	for i in range(1 if fitted else 0,2 if kind != "CLUB" else (3 if venue_id in ["blue_hour","static_room"] else 4)):
		var x := -3.2 + float(i) * 1.3
		var patron:Node3D
		if venue_id=="static_room" and i<2:
			patron=_build_stanky_friend(front,Vector3(x,.3,-2.1),i)
		else:
			patron=_build_patron(front,Vector3(x,.3,-2.1),venue_id,i)
			if venue_id == "moon_noodles":
				patron.rotation.y = PI + .58
		patrons.append(patron)
	_patrons[venue_id] = patrons
	var audio := AudioStreamPlayer3D.new()
	audio.name = "Atmosphere"
	AudioMix.ensure()
	audio.bus = AudioMix.OUTSIDE_BEDS
	audio.position = Vector3(0.0, 1.9, 0.0)
	audio.stream = VenueAmbience.soundscape("BAR" if kind == "ARCADE" else kind)
	audio.max_distance = 28.0
	audio.unit_size = 5.0
	audio.volume_db = -17.0 if kind != "CLUB" else -14.5
	front.add_child(audio)
	_ambience[venue_id] = audio

func _build_stall(root: Node3D, accent: Color, neon: StandardMaterial3D) -> void:
	_box(root, Vector3(0.0, 2.85, -0.65), Vector3(7.7, 0.18, 3.35), accent)
	_box(root, Vector3(0.0, 2.67, -2.12), Vector3(7.4, 0.16, 0.15), accent, "", neon)
	for x in [-3.25, 3.25]:
		_box(root, Vector3(x, 1.48, -2.1), Vector3(0.15, 2.8, 0.17), Color("a0a8ad"))
	_box(root, Vector3(0.0, 1.25, -0.60), Vector3(6.3, 0.93, 1.12), Color("6b5860"), "METAL")
	_box(root, Vector3(-1.2, 1.73, -0.87), Vector3(2.25, 0.13, 0.95), Color("343944"), "METAL")
	for x in [-2.2, -1.25, -0.30, 0.65, 1.6]:
		_box(root, Vector3(x, 1.90, -0.89), Vector3(0.35, 0.26, 0.36), Color("efd7a6"))
	for x in [-2.7, 2.7]:
		_box(root, Vector3(x, 2.46, -2.20), Vector3(0.43, 0.56, 0.45), accent, "", neon)
	_box(root, Vector3(2.4, 0.68, 0.55), Vector3(1.4, 1.14, 1.0), Color("807763"))
	_box(root, Vector3(2.4, 1.35, 0.55), Vector3(1.5, 0.12, 1.1), Color("3a4144"))

func _build_cafe(root: Node3D, accent: Color, neon: StandardMaterial3D) -> void:
	_box(root, Vector3(0.0, 3.05, -0.48), Vector3(8.1, 0.18, 3.1), Color("697c83"))
	_box(root, Vector3(0.0, 2.85, -2.0), Vector3(7.6, 0.13, 0.15), accent, "", neon)
	_box(root, Vector3(0.0, 1.2, 0.75), Vector3(5.6, 0.95, 1.05), Color("87796c"))
	_box(root, Vector3(1.80, 1.85, 0.16), Vector3(1.2, 0.53, 0.74), Color("596b73"), "METAL")
	for i in range(4):
		var x := -2.0 + float(i) * 0.68
		_box(root, Vector3(x, 1.83, 0.12), Vector3(0.26, 0.24, 0.28), Color("f4dfb4"))
		_box(root, Vector3(x, 1.97, 0.12), Vector3(0.35, 0.07, 0.34), accent)
	for x in [-2.0, 2.0]:
		_box(root, Vector3(x, 0.75, -1.67), Vector3(1.25, 0.14, 1.15), Color("aa8774"))
		_box(root, Vector3(x, 0.42, -1.67), Vector3(0.18, 0.6, 0.18), Color("485c65"))
	_box(root, Vector3(-3.4, 0.66, 0.75), Vector3(0.95, 1.1, 0.95), Color("3a5360"))
	_box(root, Vector3(-3.4, 1.37, 0.75), Vector3(0.9, 0.75, 0.9), Color("548d78"))

func _build_lantern_cup_streetfront(front: Node3D) -> void:
	# A recognisable piece of the real Vesper Market street, not an unplaced
	# showcase. All artwork is static, original and safe for existing H/G input.
	var cafe := Node3D.new()
	cafe.name = "LanternCupStreetfront"
	front.add_child(cafe)
	var copper := Color("b38b6b")
	var steel := Color("3f5765")
	for side in [-1.0, 1.0]:
		# Recessed shopfront glazing. The center remains an open H entry way,
		# with gold door handles, exterior floor drain and readable signage.
		var window := MeshInstance3D.new()
		window.name = "TranslucentStreetWindow"
		var window_mesh := BoxMesh.new()
		window_mesh.size = Vector3(2.31, 2.42, 0.045)
		window.mesh = window_mesh
		window.position = Vector3(side * 2.85, 2.02, 1.68)
		var tinted := StandardMaterial3D.new()
		tinted.albedo_color = Color(0.30, 0.48, 0.55, 0.42)
		tinted.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tinted.cull_mode = BaseMaterial3D.CULL_DISABLED
		tinted.roughness = 0.15
		window.material_override = tinted
		cafe.add_child(window)
		for arch_x in [1.57, 4.1]:
			_box(cafe, Vector3(side * float(arch_x), 2.04, 1.60),
				Vector3(0.085, 2.6, 0.10), copper, "METAL")
		for transom in [0.77, 3.29]:
			_box(cafe, Vector3(side * 2.85, float(transom), 1.60),
				Vector3(2.41, 0.10, 0.11), steel, "METAL")
		_box(cafe, Vector3(side * 1.48, 2.05, 1.56),
			Vector3(0.092, 3.0, 0.15), copper, "METAL")
		_box(cafe, Vector3(side * 1.28, 1.34, 1.47),
			Vector3(0.045, 0.27, 0.09), Color("e3c597"), "METAL")
		_box(cafe, Vector3(side * 3.55, 0.13, -1.64),
			Vector3(0.45, 0.10, 1.0), Color("71898d"), "PAVERS")
	_box(cafe, Vector3(0.0, 3.41, 1.62), Vector3(3.05,.12,.18), copper, "METAL")

func _build_bar(root: Node3D, accent: Color, neon: StandardMaterial3D) -> void:
	_box(root, Vector3(0.0, 1.12, -0.04), Vector3(7.4, 1.06, 1.05), Color("674b56"))
	_box(root, Vector3(0.0, 1.71, -0.24), Vector3(7.6, 0.17, 1.25), Color("b48d79"))
	for shelf in [2.2, 2.8]:
		_box(root, Vector3(0.0, shelf, 1.58), Vector3(6.8, 0.12, 0.42), Color("9c6e63"))
		for i in range(9):
			var x := -2.9 + float(i) * 0.72
			var color := Color("73b4b4") if i % 3 == 0 else (Color("cf9a80") if i % 3 == 1 else Color("ad8eb5"))
			_box(root, Vector3(x, shelf + 0.29, 1.43), Vector3(0.21, 0.51, 0.22), color)
	for x in [-2.55, -0.85, 0.85, 2.55]:
		_box(root, Vector3(x, 0.78, -1.38), Vector3(0.74, 0.14, 0.65), Color("455c65"))
		_box(root, Vector3(x, 0.40, -1.38), Vector3(0.12, 0.70, 0.12), Color("8b9799"))
	_box(root, Vector3(0.0, 2.04, -0.95), Vector3(6.7, 0.09, 0.16), accent, "", neon)

func _build_club(root: Node3D, accent: Color, neon: StandardMaterial3D) -> void:
	_box(root, Vector3(-3.5, 2.1, 0.66), Vector3(0.55, 4.1, 1.45), Color("253046"))
	_box(root, Vector3(3.5, 2.1, 0.66), Vector3(0.55, 4.1, 1.45), Color("253046"))
	for x in [-3.5, 3.5]:
		_box(root, Vector3(x, 2.2, -0.22), Vector3(0.12, 4.1, 0.12), accent, "", neon)
		_box(root, Vector3(x, 0.57, -1.30), Vector3(0.8, 1.05, 0.8), Color("191f35"))
	_box(root, Vector3(0.0, 2.35, 0.92), Vector3(3.8, 3.2, 0.16), Color("25223d"))
	_box(root, Vector3(0.0, 3.93, -0.33), Vector3(6.0, 0.14, 0.18), accent, "", neon)
	for segment in range(7):
		var x := (float(segment) - 3.0) * 0.72
		_box(root, Vector3(x, 1.35 + float(segment % 3) * 0.28, -0.60),
			Vector3(0.35, 1.55 + float(segment % 3) * 0.55, 0.12), accent, "", neon)
	for x in [-2.9, 2.9]:
		_box(root, Vector3(x, 0.55, -2.0), Vector3(0.14, 1.1, 0.14), Color("b7a0b9"))
		_box(root, Vector3(x, 1.08, -2.0), Vector3(1.3, 0.08, 0.20), Color("d9b2cc"))
	_box(root, Vector3(0.0, 0.27, -2.0), Vector3(3.4, 0.14, 1.25), Color("58566c"))

func _build_patron(parent: Node3D, at: Vector3, venue_id: String, index: int) -> Node3D:
	var patron := Node3D.new()
	patron.position = at
	parent.add_child(patron)
	var rig := MusicVisual.new()
	rig.name = "CharacterRig"
	rig.rotation.y = PI
	var style := posmod(venue_id.hash()+index,Cast.MODELS.size())
	if venue_id == "moon_noodles" and index == 0:
		style = Cast.TECH
	elif venue_id == "static_room":
		style = Cast.SURVEYOR
	elif venue_id == "blue_hour":
		style = [Cast.AGENT,Cast.TECH,Cast.DISPATCH][index]
	elif venue_id == "lantern_cup":
		style = Cast.CLERK
	rig.set_pedestrian_model(Cast.MODELS[style])
	patron.add_child(rig)
	# Keep the witness anchor while placing boots on the .235 m tiled pad.
	rig.position.y = FRONTAGE_TOP - at.y
	rig.rotation.y += -.23 if index%2 else .23
	rig.set_resident_finish(venue_id.hash()+7*index)
	rig.reset_pedestrian_visual()
	rig.set_process(false)
	return patron

func _make_label(parent: Node3D, contents: String, at: Vector3, color: Color, point_size: int) -> Label3D:
	var label := Label3D.new()
	label.text = contents
	label.position = at
	label.rotation.y = PI
	label.font_size = point_size
	label.pixel_size = 0.010
	label.modulate = color
	label.outline_size = 7
	label.outline_modulate = Color("101623")
	label.double_sided = false
	parent.add_child(label)
	return label

func _label(parent: Node3D, contents: String, at: Vector3, color: Color, point_size: int) -> void:
	_make_label(parent, contents, at, color, point_size)

func _box(parent: Node3D, at: Vector3, size: Vector3, tint: Color, surface_kind: String = "",
	shared_material: Material = null) -> void:
	var visual := MeshInstance3D.new()
	# Only immutable fixture geometry is shared; preserve exact dimensions,
	# UVs, positions and per-instance overrides.
	if not _fixture_boxes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		_fixture_boxes[size] = mesh
	visual.mesh = _fixture_boxes[size]
	visual.position = at
	if shared_material != null:
		visual.material_override = shared_material
	elif not surface_kind.is_empty():
		visual.material_override = Materials.surface(surface_kind, tint)
	else:
		# Exact Color keys avoid quantizing authored tints. Dynamic signage
		# enters the shared_material branch and remains venue-owned.
		if not _fixture_materials.has(tint):
			var material := StandardMaterial3D.new()
			material.albedo_color = tint
			material.roughness = 0.72
			_fixture_materials[tint] = material
		visual.material_override = _fixture_materials[tint]
	parent.add_child(visual)

func _night_factor() -> float:
	return preload("res://scripts/venue_lighting_curve.gd").darkness(_hour)

func _refresh() -> void:
	_last_lighting_writes = 0
	_refresh_blue_hour_performer()
	_refresh_static_room_performer()
	_refresh_daddy_stanky()
	_refresh_lantern_guitar()
	if is_instance_valid(_sampler_display):
		_sampler_display.visible=is_open("copper_cup") and venue_position("copper_cup").distance_squared_to(_focus)<35.0*35.0
	if is_instance_valid(_string_display):
		_string_display.visible=is_open("copper_cup") and venue_position("copper_cup").distance_squared_to(_focus)<25.0*25.0
	var darkness := _night_factor()
	var nearby: Array[Dictionary] = []
	for pin in _map_pins:
		pin["open"] = is_open(str(pin["id"]))
	for venue in VENUES:
		var venue_id: String = venue["id"]
		var open_now := is_open(venue_id)
		var material: StandardMaterial3D = _sign_materials[venue_id]
		var energy := (0.17 + 2.15 * darkness) if open_now else (0.045 + 0.16 * darkness)
		if not is_equal_approx(material.emission_energy_multiplier, energy):
			material.emission_energy_multiplier = energy
			_last_lighting_writes += 1
		var label: Label3D = _open_labels[venue_id]
		var status := "OPEN" if open_now else "CLOSED"
		var tint: Color = KIND_COLOR[str(venue["kind"])] if open_now else Color("718293")
		if label.text != status:
			label.text = status
			_last_lighting_writes += 1
		if label.modulate != tint:
			label.modulate = tint
			_last_lighting_writes += 1
		var patrons: Array = _patrons[venue_id]
		var animate := open_now and venue_position(venue_id).distance_squared_to(_focus)<24.0*24.0
		if venue_id == "moon_noodles":
			if _kitchen_steam.visible != animate:
				_kitchen_steam.visible = animate
			if _shutter.visible == open_now:
				_shutter.visible = not open_now
			if animate:
				var at_counter := _server.global_position.distance_squared_to(_focus) < 25.0
				_server.set_attention_target(_focus, at_counter)
				_server.set_activity("SOCIALIZE" if at_counter else "STOREFRONT")
		for patron in patrons:
			var actor := patron as Node3D
			if actor.visible != open_now:
				actor.visible = open_now
			var visual:Node3D=patron.get_node("CharacterRig")
			if visual.is_processing() != animate:
				visual.set_process(animate)
		var sound_position := venue_position(venue_id)
		var sound_distance := Vector2(sound_position.x - _focus.x, sound_position.z - _focus.z).length()
		var nearby_audio := open_now and sound_distance < 26.0
		var ambient_player: AudioStreamPlayer3D = _ambience[venue_id]
		if nearby_audio and not ambient_player.playing:
			ambient_player.play()
		elif not nearby_audio and ambient_player.playing:
			ambient_player.stop()
		if open_now and darkness > 0.02:
			if sound_distance < 34.0:
				var hood := venue_id in ["moon_noodles", "lantern_cup"]
				var source := sound_position + (Vector3(-.82,1.77,1.27) if hood else Vector3(0,3.4,1.5))
				nearby.append({"distance": sound_distance, "position": source, "color": Color("ffd598") if hood else KIND_COLOR[str(venue["kind"])]})
	nearby.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["distance"] < b["distance"])
	for index in range(_lights.size()):
		var lamp := _lights[index]
		var enabled := index < nearby.size()
		if lamp.visible != enabled:
			lamp.visible = enabled
			_last_lighting_writes += 1
		var target_energy := 0.75 * darkness if enabled else 0.0
		if enabled:
			var target_position: Vector3 = nearby[index]["position"]
			var target_color: Color = nearby[index]["color"]
			if not lamp.global_position.is_equal_approx(target_position):
				lamp.global_position = target_position
				_last_lighting_writes += 1
			if not lamp.light_color.is_equal_approx(target_color):
				lamp.light_color = target_color
				_last_lighting_writes += 1
		if not is_equal_approx(lamp.light_energy, target_energy):
			lamp.light_energy = target_energy
			_last_lighting_writes += 1

## Static Room has a late-night synth resident; the retained visual is lazy.
func _refresh_static_room_performer()->void:
	var active:=is_open("static_room") and (_hour>=21.0 or _hour<3.0) and venue_position("static_room").distance_squared_to(_focus)<24.0*24.0
	if not is_instance_valid(_static_room_performer):
		if not active:
			return
		_static_room_performer=AmbientSynth.new()
		_static_room_performer.name="AmbientSynthPerformer"
		_static_room_performer.position=Vector3(.7,.34,-1.75)
		var front:Node3D=_nodes["static_room"]
		front.add_child(_static_room_performer)
	_static_room_performer.call("set_active",active)

func job_unlocked(job:Dictionary,cred:int)->bool:
	return not job.is_empty() and cred>=int(job.get("min_cred",0))

static func _job_details(job:Dictionary)->Dictionary:
	var result:=job.duplicate()
	if result["id"]==SOUNDCHECK:
		for beat in ["brief","ending"]:
			result[beat]=Satire.venue_job_line(SOUNDCHECK,beat)["text"]
	return result

## Static consignment wall display, not player inventory. Meter-scale imported
## assets share existing frontage lighting; no new collision or processing.
func _build_ironwake_display(front:Node3D)->void:
	_string_display=Node3D.new()
	_string_display.name="IronwakeConsignment"
	front.add_child(_string_display)
	for i in range(2):
		var model:Node3D=(Breaker if i==0 else Dredge).instantiate() as Node3D
		model.name="BreakerG6" if i==0 else "DredgeB4"
		model.position=Vector3(3.05+float(i)*0.64,0.88,1.91)
		model.rotation.y=PI
		_string_display.add_child(model)

## Ambient stage dressing only; one retained visual, no crowd lease, sound
## source, collisions, progression or extra physics body.
func _refresh_blue_hour_performer()->void:
	var active := is_open("blue_hour") and venue_position("blue_hour").distance_squared_to(_focus)<24.0*24.0
	if not active and not is_instance_valid(_blue_hour_performer):
		return
	if not is_instance_valid(_blue_hour_performer):
		var front:Node3D=_nodes["blue_hour"]
		_blue_hour_performer=Node3D.new()
		_blue_hour_performer.name="AmbientSamplerPerformer"
		_blue_hour_performer.position=Vector3(.7,.34,-1.75)
		front.add_child(_blue_hour_performer)
		_blue_hour_rig=MusicVisual.new()
		_blue_hour_rig.name="PerformerRig"
		_blue_hour_rig.rotation.y=PI
		_blue_hour_rig.call("set_pedestrian_model",Cast.MODELS[Cast.CLERK])
		_blue_hour_performer.add_child(_blue_hour_rig)
		_box(_blue_hour_performer,Vector3(0,.48,-.48),Vector3(.10,.96,.10),Color("343846"),"METAL")
		_box(_blue_hour_performer,Vector3(0,.98,-.48),Vector3(.62,.06,.36),Color("343846"),"METAL")
		_box(_blue_hour_performer,Vector3(0,.035,-.48),Vector3(.50,.07,.32),Color("343846"),"METAL")
		var sampler:=PocketBeat.instantiate() as Node3D
		sampler.name="StageSampler"
		sampler.position=Vector3(0,1.015,-.48)
		sampler.rotation.y=PI
		_blue_hour_performer.add_child(sampler)
	if active and not _blue_hour_performer.visible:
		_blue_hour_rig.set_process(true)
		_blue_hour_rig.call("set_music_performance","sampler")
	elif not active:
		_blue_hour_rig.call("clear_music_performance")
		_blue_hour_rig.set_process(false)
	elif _blue_hour_rig.get("_music_role")!="sampler":
		_blue_hour_rig.call("set_music_performance","sampler")
	_blue_hour_performer.visible=active

## Read-only promotion projection from the authoritative player ledger.
func set_band_promotion(name:String,debuted:bool,showcase:bool,headlined:bool,released:bool)->void:
	var text:=""
	if debuted:
		var act:=name.to_upper() if not name.is_empty() else "UNSIGNED TRIO"
		text=act+"\nBLUE HOUR / RESIDENT ACT"
		if showcase or headlined:
			text=act+"\nSTATIC ROOM / "+("HEADLINER" if headlined else "NEXT SHOWCASE")
		if released:
			text+="\nAFTER THE LAST SHIFT / OUT NOW"
	if text==_band_promotion_text:
		return
	_band_promotion_text=text
	for flyer:Label3D in _band_flyers.values():
		flyer.text=text
		flyer.visible=not text.is_empty()

## Use the former outer patron position, never the central entrance.
func _refresh_lantern_guitar()->void:
	var active:=is_open("lantern_cup") and _hour>=9.0 and _hour<21.0 and venue_position("lantern_cup").distance_squared_to(_focus)<24.0*24.0
	if not is_instance_valid(_lantern_guitar):
		if not active:
			return
		_lantern_guitar=AmbientGuitar.new()
		_lantern_guitar.name="AmbientAcousticPerformer"
		_lantern_guitar.position=Vector3(-3.2,.3,-2.1)
		var front:Node3D=_nodes["lantern_cup"]
		front.add_child(_lantern_guitar)
	_lantern_guitar.call("set_active",active)

## One retained, fixed-address guest artist. Not part of the random crowd pool.
func _refresh_daddy_stanky() -> void:
	var active := is_open("static_room") and venue_position("static_room").distance_squared_to(_focus)<24.0*24.0
	if not is_instance_valid(_daddy_stanky):
		if not active:
			return
		var front:Node3D = _nodes["static_room"]
		_daddy_stanky = MusicVisual.new()
		_daddy_stanky.name = "DaddyStanky"
		_daddy_stanky.position = Vector3(2.15,.24,-1.3)
		_daddy_stanky.rotation.y = PI
		_daddy_stanky.call("set_pedestrian_model",Cast.MODELS[Cast.DISPATCH])
		front.add_child(_daddy_stanky)
		_daddy_stanky.call("set_pedestrian_style",4)
	_daddy_stanky.visible = active
	_daddy_stanky.set_process(active)
	if not active:
		set_stanky_show_active(false)
		_daddy_stanky.call("set_attention_target",Vector3.ZERO,false)

func daddy_stanky_near(at:Vector3) -> Node3D:
	if not is_instance_valid(_daddy_stanky) or not _daddy_stanky.is_visible_in_tree() or not is_open("static_room") or not at.is_finite():
		return null
	var feet := at-Vector3.UP*1.15
	if feet.distance_squared_to(_daddy_stanky.global_position)>2.25*2.25:
		return null
	# Frontage-only interaction, never through the club wall.
	if _daddy_stanky.to_local(feet).z<-.25:
		return null
	return _daddy_stanky

# Actual textured print on the solid club front panel, not a floating Label3D.
func _build_stanky_flyer(front:Node3D) -> void:
	var frame:=MeshInstance3D.new()
	frame.name="HumanityFlyer"
	var backing:=BoxMesh.new()
	backing.size=Vector3(.58,.78,.025)
	frame.mesh=backing
	frame.position=Vector3(-1.38,2.99,.826)
	var dark:=StandardMaterial3D.new()
	dark.albedo_color=Color("292827")
	dark.roughness=.92
	frame.material_override=dark
	front.add_child(frame)
	var print_mesh:=MeshInstance3D.new()
	print_mesh.name="PrintedArtwork"
	var quad:=QuadMesh.new()
	quad.size=Vector2(.55,.75)
	print_mesh.mesh=quad
	print_mesh.rotation.y=PI
	print_mesh.position.z=-.014
	var ink:=StandardMaterial3D.new()
	ink.albedo_texture=preload("res://assets/art/daddy_stanky_humanity.svg")
	ink.roughness=.9
	print_mesh.material_override=ink
	frame.add_child(print_mesh)

func stanky_fan_near(at:Vector3) -> Dictionary:
	if not at.is_finite() or not is_open("static_room"):
		return {}
	var patrons:Array=_patrons.get("static_room",[])
	var best:=1.65*1.65
	var result:Dictionary={}
	for i in range(patrons.size()):
		var fan:Node3D=patrons[i]
		var feet:=at-Vector3.UP*1.15
		var distance:=feet.distance_squared_to(fan.global_position)
		if fan.is_visible_in_tree() and feet.z<=fan.global_position.z+.35 and distance<best:
			best=distance
			result=Satire.stanky_rumor(i)
			result["speaker"]=fan
	return result

# Performance uses one existing artist and resident audience; no spawned crowd.
func stanky_show_speaker(character:String,beat:int) -> Node3D:
	if not is_instance_valid(_daddy_stanky) or not _daddy_stanky.is_visible_in_tree() or not is_open("static_room"):
		return null
	if character==Satire.STANKY_ID:
		return _daddy_stanky
	var fans:Array=_patrons.get("static_room",[])
	if character in Satire.STANKY_FRIENDS:
		for friend:Node3D in fans:
			if friend.get_meta("stanky_friend","")==character and friend.is_visible_in_tree():
				return friend
		return null
	if character!="night_regular":
		return null
	if fans.is_empty():
		return null
	var fan:Node3D=fans[posmod(beat,fans.size())]
	return fan if fan.is_visible_in_tree() else null

func stanky_show_reachable(at:Vector3) -> bool:
	var performer:=stanky_show_speaker(Satire.STANKY_ID,0)
	return is_instance_valid(performer) and at.is_finite() and at.distance_squared_to(performer.global_position+Vector3.UP*1.15)<=8.0*8.0 and performer.to_local(at).z>=-.25

func set_stanky_show_active(active:bool) -> void:
	if active==_stanky_show_active:
		return
	_stanky_show_active=active
	if is_instance_valid(_daddy_stanky):
		if active:
			_daddy_stanky.call("set_music_performance","rap")
		else:
			_daddy_stanky.call("clear_music_performance")
	# Turn the existing fans toward the performer; restore original orientation.
	if is_instance_valid(_daddy_stanky):
		for fan:Node3D in _patrons.get("static_room",[]):
			if active:
				fan.set_meta("stanky_previous_yaw",fan.rotation.y)
				var target:=_daddy_stanky.global_position
				target.y=fan.global_position.y
				if target.distance_squared_to(fan.global_position)>.01:
					fan.look_at(target,Vector3.UP,true)
			elif fan.has_meta("stanky_previous_yaw"):
				fan.rotation.y=float(fan.get_meta("stanky_previous_yaw"))
				fan.remove_meta("stanky_previous_yaw")

func _build_stanky_friend(parent:Node3D,at:Vector3,index:int) -> Node3D:
	var friend:=Node3D.new()
	var identity:String=Satire.STANKY_FRIENDS[index]
	friend.name="RC" if identity=="rc" else "Boon"
	friend.set_meta("stanky_friend",identity)
	friend.position=at
	parent.add_child(friend)
	var visual:=MusicVisual.new()
	visual.name="CharacterRig"
	visual.rotation.y=PI
	visual.call("set_pedestrian_model",Cast.MODELS[Cast.TECH if identity=="rc" else Cast.RIGGER])
	friend.add_child(visual)
	visual.position.y = FRONTAGE_TOP - at.y
	visual.reset_pedestrian_visual()
	visual.set_resident_finish(identity.hash())
	if identity=="boon":
		# Interim silhouette only, not a replacement for an authored mesh.
		visual.scale=Vector3(.89,1.03,.89)
	return friend
