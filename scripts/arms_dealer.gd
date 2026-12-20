extends RefCounted
## Two permanent campaign addresses, both in the east bay of their block.
const Plan = preload("res://scripts/world_plan.gd")
const Arsenal = preload("res://scripts/arsenal.gd")
const STORES = {
	"breakline": {"block": Vector2i(-2, 2), "district": "Brickwater", "name": "Breakline Arms",
		"feature": "breaker", "price": 295, "clerk": "Ida Dell", "coat": "75422e"},
	"southline": {"block": Vector2i(1, 3), "district": "Southworks", "name": "Southline Arms",
		"feature": "rook", "price": 385, "clerk": "Ren Moss", "coat": "424e43"},
}
const DESCRIPTIONS = {
	"pulse": "Service pistol  /  Graphite slide, stippled grip",
	"arc": "Heavy revolver  /  Satin steel, walnut grips",
	"rook": "Box-magazine pistol  /  Ochre receiver, hooded sight",
	"breaker": "Twin-barrel hand cannon  /  Blued steel, brass and walnut",
}
const REFILL_COST = {"pulse": 1, "arc": 2, "rook": 1, "breaker": 3}

static func for_lot(block: Vector2i, lot: int) -> String:
	if lot == 1:
		for id in STORES:
			if STORES[id].block == block:
				return id
	return ""

static func entry(id: String) -> Vector3:
	var block: Vector2i = STORES[id].block
	return Vector3((block.x + .5) * 58.0 + 10.5, 1.15, (block.y + .5) * 58.0 - Plan.PUBLIC_FACADE_SETBACK - 1.5)

static func stock(shop: String, kit: Arsenal) -> Array:
	var ids := [STORES[shop].feature]
	for id in Arsenal.slots_from(kit.owned):
		if id != "holstered" and not ids.has(id):
			ids.append(id)
	return ids

static func quote(shop: String, id: String, kit: Arsenal) -> Dictionary:
	if not STORES.has(shop) or id not in stock(shop, kit):
		return {}
	if not kit.ammo.has(id):
		return {"price": STORES[shop].price, "rounds": 0, "new": true}
	var spec: Dictionary = Arsenal.SPECS[id]
	var rounds := mini(spec.capacity, int(spec.reserve_max) - int(kit.reserve[id]))
	return {"price": rounds * int(REFILL_COST[id]), "rounds": rounds, "new": false}
