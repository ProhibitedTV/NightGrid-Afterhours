extends RefCounted
## Scene reputation is a read-only projection of successful gameplay, not cash,
## purchases, elapsed time or a second mutable XP ledger.
const Payroll = preload("res://scripts/payroll_case.gd")
const MAX_CRED = 100
const RESPECTED = 50
const RECOGNIZED = 20
const SCENES = ["music","community","underground"]
const LABELS = {"music":"Music scene","community":"Community","underground":"Underground"}
const COMMUNITY_RECEIPTS = ["civic:cold_chain","civic:lifeline","civic:after_sparks","civic:grid_audit","technical:crane_interlock","technical:grid_telemetry","venue:midnight_thermos","venue:last_shift_recipe","street:compatibility_patch"]
const UNDERGROUND_RECEIPTS = ["venue:dead_frequency","venue:glass_invoice","investigation:paper_city"]

static func scores(wallet: RefCounted) -> Dictionary:
	var music := 3*mini(int(wallet.call("street_activity_runs","busking")),MAX_CRED)+4*mini(int(wallet.call("street_activity_runs","band_encore")),MAX_CRED)+4*mini(int(wallet.call("street_activity_runs","live_gig")),MAX_CRED)
	if wallet.call("has_receipt","venue:soundcheck_pass"):
		music += 16
	if wallet.call("has_receipt","music:blue_hour_debut"):
		music += 30
	if wallet.call("has_receipt","music:static_room_showcase"):
		music += 20
	var community := 0
	for id in COMMUNITY_RECEIPTS:
		if wallet.call("has_receipt",id):
			community += 12
	# Local work builds neighborhood trust, with a bounded contribution
	# from repeatable jobs so they cannot alone max out the scene.
	if wallet.call("has_receipt","civic:horizon_garden_trail"):
		community += 10
	community += 2*clampi(int(wallet.get("taxi_runs")),0,10)
	community += 3*clampi(int(wallet.get("freight_runs")),0,10)
	var underground := 0
	for id in UNDERGROUND_RECEIPTS:
		if wallet.call("has_receipt",id):
			underground += 40 if id=="investigation:paper_city" else 20
	var totals := {"music":music,"community":community,"underground":underground}
	for scene in SCENES:
		var earned := RECOGNIZED if wallet.call("has_receipt",Payroll.receipt(scene,false)) else 0
		if wallet.call("has_receipt",Payroll.receipt(scene,true)):
			earned += RESPECTED - RECOGNIZED
		totals[scene] = mini(MAX_CRED, int(totals[scene])+earned)
	return totals

static func rank(score: int) -> String:
	if score>=85:
		return "Scene icon"
	if score>=RESPECTED:
		return "Respected"
	if score>=RECOGNIZED:
		return "Recognized"
	if score>0:
		return "New face"
	return "Unknown"

static func summary(scores_now: Dictionary) -> String:
	var parts := PackedStringArray()
	for id in SCENES:
		parts.append("%s %d / %s" % [LABELS[id],scores_now.get(id,0),rank(int(scores_now.get(id,0)))])
	return "  •  ".join(parts)

