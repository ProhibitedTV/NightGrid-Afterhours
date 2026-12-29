extends RefCounted
## Fixed models at the existing twelve parking addresses and v1 save indices.

const R9 = "cinder_r9"
const V2 = "vesper_v2"
const S6 = "kestrel_s6"
const KITE = "kite_rs"
const LX = "regent_lx"
const TOR = "tor_t4"
const RELAY = "relay_c8"
# Rated campaign miles. Empty model_id is the original parked S6.
const RANGE_MILES = {S6:275, R9:250, V2:265, KITE:285, LX:300, TOR:260, RELAY:270}
const METRES_PER_MILE = 1609.344

static func valid_charges(value: Variant) -> bool:
	if not value is Dictionary or value.size()>PARKED_IDS.size()+CITY_BAYS.size():
		return false
	for key in value:
		if not key is String or (key not in PARKED_IDS and not (key.begins_with("city:") and CITY_BAYS.has(key.trim_prefix("city:")))):
			return false
		var n: Variant=value[key]
		if not (n is int or n is float) or not is_finite(n) or n<0. or n>1.:
			return false
	return true

# Separate physical cars. The twelve legacy indexes, including the earlier
# Kestrel and Cinder variants, keep their title and garage meaning.
# X/Z road shoulder, heading in radians. A vehicle faces down its own lane.
# Inside the clockwise loops, the 3.25 m traffic line passes a curb at
# 7.96 m. Park 6.4 m from the road centre so both bodies clear each other
# even as traffic straightens after the turn. Saved poses take precedence.
const CITY_BAYS = {
	KITE: Vector3(5,34,0), V2: Vector3(5,-18,0), R9: Vector3(-5,18,PI),
	LX: Vector3(-51.6,-35,0), S6: Vector3(-5,-27,PI), TOR: Vector3(63,-27,0),
	RELAY: Vector3(-63,26,PI),
}
# Old saves can already have a parked car or player in a new space.
const SPARES = [Vector3(51.6,18,PI),Vector3(-51.6,34,0),Vector3(5,-43,0),
	Vector3(-5,42,PI),Vector3(-63,-43,PI),Vector3(63,76,0),Vector3(-5,76,PI),
	Vector3(5,-76,0),Vector3(121,26,0),Vector3(-121,18,PI),Vector3(109.6,-43,PI),
	Vector3(121,-35,0),Vector3(-109.6,-27,0),Vector3(-109.6,34,0)]
# Shared vehicle definitions. Order is showroom order, never save identity.
const POOL = {
	KITE: ["City hatch", "f98617", 9.0, 1.14, "Short wheelbase and a tight turning circle"],
	V2: ["Open roadster", "0b6574", 13.0, 1.07, "Quick steering and an open cockpit"],
	R9: ["Supercar", "af0e25", 17.0, 1.0, "Wide track and the strongest launch"],
	LX: ["Executive saloon", "433452", 21.0, .84, "Long wheelbase for sweeping bends"],
	S6: ["Service wagon", "16483f", -9.0, .87, "Stable and predictable in the rain"],
	TOR: ["Trail pickup", "b64b1f", -13.0, .69, "Raised sills and a heavy chassis"],
	RELAY: ["Panel van", "b8c4cc", -17.0, .74, "Long braking distances and high body roll"],
}
const Economy = preload("res://scripts/economy.gd")
# Stable individual IDs, aligned with permanent parking roster. Never renumber.
const PARKED_IDS = [
	"street:kestrel_01", "street:kestrel_02", "street:cinder_01",
	"street:kestrel_03", "street:kestrel_04", "street:kestrel_05",
	"street:cinder_02", "street:kestrel_06", "street:cinder_03",
	"street:kestrel_07", "street:kestrel_08", "street:kestrel_09"
]
# Two pilot titles only; more stock and garage access follow #278/#280.
const TITLES = {
	"street:kestrel_01": {"name":"Kestrel S6","price":4500},
	"street:cinder_01": {"name":"Cinder R9","price":22000}
}
const R9_PAID_PARKING_SLOTS = {2: Color("9c2338"), 6: Color("27374d"), 8: Color("aca251")}
const DATA = {
	KITE: {"name":"Kite RS","top":47.0,"accel":5.75,"brake":9.5,"turn":.57,"grip":9.25,"mass":1035.0,
		"body":Vector3(1.79,1.445,3.86),"tire":.308,"axles":Vector2(-1.24,1.235),"seat":Vector3(-.426,-.985,.198)},
	LX: {"name":"Regent LX","top":64.0,"accel":6.75,"brake":10.25,"turn":.48,"grip":9.65,"mass":1890.0,
		"body":Vector3(1.954,1.477,5.08),"tire":.354,"axles":Vector2(-1.55,1.46),"seat":Vector3(-.465,-.967,-.147)},
	TOR: {"name":"Tor T4","top":51.0,"accel":5.02,"brake":8.75,"turn":.53,"grip":8.25,"mass":2240.0,
		"body":Vector3(2.118,1.873,5.382),"tire":.408,"axles":Vector2(-1.682,1.568),"seat":Vector3(-.504,-.606,-.07)},
	RELAY: {"name":"Relay C8","top":39.0,"accel":3.7,"brake":7.82,"turn":.51,"grip":7.35,"mass":2450.0,
		"body":Vector3(2.054,2.358,5.512),"tire":.361,"axles":Vector2(-1.756,1.661),"seat":Vector3(-.489,-.365,-.492)},
	V2: {"name":"Vesper V2","top":60.0,"accel":8.25,"brake":11.25,"turn":.54,"grip":11.2,"mass":1320.0,
		"body":Vector3(2.01,1.35,4.52),"tire":.365,"axles":Vector2(-1.38,1.33),"seat":Vector3(-.40,-1.06,.15)},
	S6: {"name":"Kestrel S6","top":48.0,"accel":5.3,"brake":9.7,"turn":.52,"grip":9.45,"mass":1740.0,
		"body":Vector3(2.20,1.77,4.70),"tire":.365,"axles":Vector2(-1.4,1.43),"seat":Vector3(-.52,-.846,-.18)},
	R9: {"name": "Cinder R9", "top": 79.0, "accel": 13.7, "brake": 17.5, "turn": 1.73,
		"grip": 14.5, "mass": 1460.0, "body": Vector3(2.03, 1.31, 4.66), "tire": 0.358,
		"axles": Vector2(-1.43, 1.44), "track": 0.858, "seat": Vector3(-0.41, -1.07, -0.26)},
}

# Title catalog prices are estimated 2026 used-car anchors.
static func title_price(id: String) -> int:
	return Economy.price_2036(int(TITLES[id]["price"])) if TITLES.has(id) else 0

# Provisional buyback rate: at most 60% of retail, scaled by current
# condition. The free/reclaimable starter is never a resale asset.
static func resale_price(id: String, condition: float) -> int:
	if id != "street:cinder_01" or not is_finite(condition) or condition < 18.0 or condition > 100.0:
		return 0
	return floori(float(title_price(id)) * .60 * condition / 100.0)
