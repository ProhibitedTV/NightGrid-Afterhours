extends RefCounted
## Only mutable campaign facts go in the slot. Names, prices, borders and
## positions always come from this catalog and the existing sidewalk grid.
const Pack = preload("res://scripts/consumables.gd")
const Sidewalk = preload("res://scripts/sidewalk_population.gd")
const Cast = preload("res://scripts/resident_cast.gd")
const CREWS = {
	"union": {"name":"Breakwater Union", "mark":"≋", "color":Color("ff914e"), "trim":Color("42312a"),
		"cue":"crew.union.nessa.shift.01", "rest":{"coil":60.0,"veil":60.0}, "perk":"Dispatch restocks both shipments in 60s.",
		"speaker":"Nessa Venn", "line":"We ran dispatch until the port cut our shift. I move ghost coils for the strike fund. Our old foreman wants his cut back.",
		"cast":[Cast.DISPATCH, Cast.RIGGER, Cast.SURVEYOR, Cast.TECH]},
	"choir": {"name":"Glassline Choir", "mark":"◇", "color":Color("ca8aff"), "trim":Color("241d40"),
		"cue":"crew.choir.ivo.shows.01", "rest":{"veil":40.0}, "perk":"Club contacts restock Veil in 40s.",
		"speaker":"Ivo Quill", "line":"Market singers built our first club. Veil sales keep the doors open. The founders want free shows. The new bookers want a velvet rope.",
		"cast":[Cast.CLERK, Cast.AGENT, Cast.TECH, Cast.DISPATCH]},
	"relay": {"name":"Switchyard Saints", "mark":"ϟ", "color":Color("bcec58"), "trim":Color("fff1cf"),
		"cue":"crew.relay.dara.scrap.01", "rest":{"coil":35.0}, "perk":"Yard fixers restock coils in 35s.",
		"speaker":"Dara Kett", "line":"The rail yard shut down. We bought its scrap by the kilo. Half of us want a repair co-op. The rest keep bidding on hot salvage.",
		"cast":[Cast.SURVEYOR, Cast.TECH, Cast.RIGGER, Cast.AGENT]}
}
# Cell and side index match Sidewalk.block_candidates. The atlas uses
# WorldPlan's eight permanent districts, including the four outer strips.
const SITES = {
	"WEST DOCKS":{"name":"Whistle Steps", "home":"union", "cell":Vector2i(-4,-3), "side":1, "business":"freight_control"},
	"VESPER MARKET":{"name":"Velvet Cut", "home":"choir", "cell":Vector2i(-1,-1), "side":1, "business":"ink_tonic"},
	"BRICKWATER":{"name":"Cinder Row", "home":"relay", "cell":Vector2i(-2,1), "side":3, "business":"furnace_skewers"}
}
# Schematic survey IDs. A pair means disputed influence, never a spawn.
const REGIONS = {
	"morrow-bay":["Morrow Bay"], "ironhaven":["Ironhaven","union"],
	"redwood-heights":["Redwood Heights"], "ashford":["Ashford","choir"],
	"delta-junction":["Delta Junction","union","relay"],
	"saltmere":["Saltmere","relay"], "silica-valley":["Silica Valley","choir","union"]
}
const DISTRICTS = {
	"WEST DOCKS":Rect2(-232,-174,58,348), "VESPER MARKET":Rect2(-174,-174,174,174),
	"BRICKWATER":Rect2(-174,0,174,174), "NORTH QUAY":Rect2(-232,-232,464,58),
	"SOUTHWORKS":Rect2(-232,174,464,58), "GLASSLINE":Rect2(0,-174,174,174),
	"AFTERHOURS":Rect2(0,0,174,174), "HORIZON GARDENS":Rect2(174,-174,58,348)
}
const COST = {"coil":0, "veil":20}
const PAY = {"coil":45, "veil":100}
const REST = 75.0
const REARM = 15.0
var alliance := ""
var standing := {"union":0, "choir":0, "relay":0}
var taken: Array[String] = []
var cargo := ""
var origin := ""
var cooldown := 0.0
var truce := 0.0
var contest := ""
static var _pins := {}

static func strip(district: String) -> Dictionary:
	var site: Dictionary = SITES[district]
	var cell: Vector2i = site.cell
	var link: Dictionary = Sidewalk.block_candidates(cell.x,cell.y)[site.side]
	# End furnishings obstruct the last two metres of the full candidate.
	var axis: Vector3 = link.start.direction_to(link.end)
	link.start += axis*2.0
	link.end -= axis*2.0
	return link

static func pin(district: String) -> Vector2:
	if not _pins.has(district):
		var link := strip(district)
		var at: Vector3 = link.start.lerp(link.end,.5)
		_pins[district] = Vector2(at.x,at.z)
	return _pins[district]

func owner(district: String) -> String:
	if not SITES.has(district):
		return ""
	return alliance if district in taken else SITES[district].home

func relation(id: String) -> String:
	if alliance.is_empty():
		return "open"
	return "allied" if id == alliance else "rival"

func state(district: String) -> String:
	if not contest.is_empty() and contest == district:
		return "contested"
	return "neutral" if owner(district).is_empty() else "controlled"

func region(id: String) -> Dictionary:
	var claims: Array = REGIONS[id].slice(1)
	if id == "morrow-bay":
		for district in SITES:
			if owner(district) not in claims:
				claims.append(owner(district))
	return {"name":REGIONS[id][0], "state":["neutral","controlled","contested"][mini(2,claims.size())],
		"claims":claims, "staged":id == "morrow-bay"}

func tick(delta: float) -> void:
	cooldown = maxf(0.0,cooldown-delta)
	truce = maxf(0.0,truce-delta)

func pledge(district: String) -> bool:
	var id := owner(district)
	if id.is_empty() or not alliance.is_empty() or standing[id] < 2:
		return false
	alliance = id
	return true

func can_supply(district: String) -> bool:
	return SITES.has(district) and contest.is_empty() and cooldown <= 0.0 and cargo.is_empty() and relation(owner(district)) != "rival"

func accept(district: String, item: String, wallet, pack: Dictionary) -> bool:
	if not can_supply(district) or not COST.has(item) or Pack.count(pack) >= Pack.MAX_ITEMS:
		return false
	if COST[item] > 0 and not wallet.spend(COST[item]):
		return false
	pack[item] = 1
	cargo = item
	origin = district
	return true

func deliver(district: String, wallet, pack: Dictionary) -> int:
	if not SITES.has(district) or district == origin or cargo.is_empty() or not contest.is_empty() or pack.get(cargo,0) != 1:
		return 0
	var reward: int = PAY[cargo]
	if not wallet.credit(reward):
		return 0
	var sponsor := owner(origin)
	standing[sponsor] = mini(100,standing[sponsor] + (3 if cargo == "veil" else 2))
	cooldown = CREWS[sponsor].rest.get(cargo,REST) if alliance == sponsor else REST
	pack.erase(cargo)
	cargo = ""
	origin = ""
	return reward

func challenge(district: String) -> bool:
	if not SITES.has(district) or not contest.is_empty() or truce > 0 or relation(owner(district)) != "rival":
		return false
	contest = district
	return true

func resolve(won: bool) -> void:
	if contest.is_empty():
		return
	var rival := owner(contest)
	if won:
		taken.append(contest)
		standing[alliance] = mini(100,standing[alliance]+5)
	standing[rival] = maxi(-100,standing[rival]-2)
	truce = REARM
	contest = ""

func snapshot() -> Dictionary:
	return {"version":1, "alliance":alliance, "standing":standing.duplicate(), "taken":taken.duplicate(),
		"cargo":cargo, "origin":origin, "cooldown":cooldown, "truce":truce}

static func _bounded(n: Variant, low: float, high: float) -> bool:
	return (n is int or n is float) and n >= low and n <= high

static func valid(data: Dictionary) -> bool:
	var pack: Variant = data.get("consumables",{})
	var saved: Variant = data.get("turf")
	if not data.has("turf"):
		return not pack is Dictionary or (not pack.has("coil") and not pack.has("veil"))
	if not saved is Dictionary or saved.get("version") != 1 or not pack is Dictionary:
		return false
	if not saved.get("standing") is Dictionary or saved.standing.size() != CREWS.size() or not saved.get("taken") is Array:
		return false
	for id in CREWS:
		var value: Variant = saved.standing.get(id)
		if not _bounded(value,-100,100) or value != int(value):
			return false
	if saved.get("alliance") != "" and (not CREWS.has(saved.get("alliance")) or saved.standing[saved.alliance] < 2):
		return false
	var seen := {}
	for district in saved.taken:
		if saved.alliance == "" or not SITES.has(district) or SITES[district].home == saved.alliance or seen.has(district):
			return false
		seen[district] = true
	if not _bounded(saved.get("cooldown"),0,REST) or not _bounded(saved.get("truce"),0,REARM):
		return false
	if saved.get("cargo") == "":
		return saved.get("origin") == "" and not pack.has("coil") and not pack.has("veil")
	if not COST.has(saved.get("cargo")) or not SITES.has(saved.get("origin")) or saved.cooldown > 0:
		return false
	for item in COST:
		if pack.get(item,0) != int(item == saved.cargo):
			return false
	return Pack.restore(pack).has(saved.cargo)

func restore(data: Dictionary) -> void:
	var saved: Dictionary = data.get("turf",{})
	alliance = saved.get("alliance","")
	taken.assign(saved.get("taken",[]))
	for id in CREWS:
		standing[id] = int(saved.get("standing",{}).get(id,0))
	cargo = saved.get("cargo","")
	origin = saved.get("origin","")
	cooldown = saved.get("cooldown",0.0)
	truce = saved.get("truce",0.0)
	contest = ""
