extends RefCounted
## Two optional chapters of Mara's referral. A marked waybill is the lead.
## Only the current step and pin ownership persist here. The original ledger
## owns the alliance, reputation credit and payments, including after a retry.
const ID = "contact:payroll"
const FIRST_PAY = 70
const FINAL_PAY = 120
const ALLIES = {
	"community": {
		"name":"Switchyard Mutual", "site":"union_supply", "contact":"Edda",
		"offer":"Recover the wages without publishing the workers’ names.",
		"letter":"We can claim unpaid hours from the bond. Get the original timecards from Dock Watch. Keep the names between us.",
		"reply":"Edda wrote back. “One of the crew bought breakfast for the next shift. They left a seat for you.”",
		"ending":"Thirty-one deposits cleared at dawn. Edda sent a photograph of the last pay envelope. Someone had drawn a tiny sun on it."
	},
	"music": {
		"name":"The Sounding Board", "site":"south_bus_yard", "contact":"Yuri",
		"offer":"Put the missing hours on air during the last bus run.",
		"letter":"The late shift listens on the depot frequency. Bring the signed times from Dock Watch. I’ll read the hours out, one by one.",
		"reply":"Yuri left a note. “The drivers want you on the next broadcast. Pick the first record.”",
		"ending":"Yuri read every stolen hour over the depot radio. By the last one, every bus on the loop was sounding its horn."
	},
	"underground": {
		"name":"Low Ledger", "site":"cold_storage", "contact":"Rook",
		"offer":"Trade the records for the name of the shell contractor.",
		"letter":"Someone collects a fee for every shift they erase. Fetch the original packet from Dock Watch and I’ll trace the account.",
		"reply":"Rook wrote in pencil. “There’s a second account. I’m keeping your name off both.”",
		"ending":"Rook slid a receipt under the freezer door. The missing wages funded a company with one customer. Synaxis."
	}
}
const STEPS = {
	"offer":{"kind":"start","title":"Wrong Package","site":"","text":"A second label is stuck to your delivery slip. Cato at Freight Control wants you to check it against a parcel that came back empty."},
	"waybill":{"kind":"acquire","title":"Collect the returned waybill","site":"freight_control","text":"Cato has kept the parcel at the freight counter. The number on the seal matches your delivery slip."},
	"ledger":{"kind":"search","title":"Compare the public timesheet","site":"harbor_library","text":"The parcel was marked ‘scrap paper’. Inside are thirty-one night-shift punches. Penny keeps a copy of the public hours at the reading room."},
	"choose":{"kind":"choice","title":"Entrust the only carbon copy","site":"","text":"The public roster says nobody worked that night. Pick one partner to take the claim. This choice is permanent and pays $70."},
	"commission":{"kind":"interact","title":"Meet your partner","site":"partner"},
	"release":{"kind":"optional","title":"Decide how to obtain the originals","site":"dock_watch","text":"Bo checks the seal against the bonded archive. Get a release from Lin at Grid Annex Four, or take the packet in front of Bo and face a theft report."},
	"verify":{"kind":"travel","title":"Get Lin’s release stamp","site":"power_annex","text":"The grid log records thirty-one staff badges entering after midnight. Ask Lin to certify the matching punches."},
	"signed":{"kind":"acquire","title":"Collect the authorized packet","site":"dock_watch","text":"Lin’s signature is on the release. Bo can now hand you the original timecards without filing a report."},
	"escape":{"kind":"escape","title":"Lose the search and deliver the packet","site":"partner","text":"Bo reported the theft. Your partner cannot take the packet while police are searching for you."},
	"handoff":{"kind":"deliver","title":"Deliver the certified timecards","site":"partner","text":"The original hours and the certified copy agree. Return them to the partner you chose."},
	"complete":{"kind":"complete","title":"Loose Ends • complete","site":""},
	"failed":{"kind":"fail","title":"Interrupted during recovery","site":""},
	"abandoned":{"kind":"abandon","title":"Case set aside","site":""}
}
const NEXT = {
	"offer":{"start":["Accept Wrong Package","waybill"]},
	"waybill":{"collect":["Take Cato’s waybill","ledger"]},
	"ledger":{"read":["Check Penny’s copy","choose"]},
	"commission":{"accept":["Accept the retrieval","release"]},
	"release":{"verify":["Request a lawful release","verify"],"take":["Take without permission • theft report","escape"]},
	"verify":{"stamp":["Certify the hours","signed"]},
	"signed":{"pickup":["Show the release and collect","handoff"]},
	"handoff":{"deliver":["Hand over the timecards • $120","complete"]},
	"escape":{"deliver":["Hand over the timecards • $120","complete"]}
}
const PAID_STEPS = ["commission","release","verify","signed","handoff","escape","complete"]
var step := "offer"
var partner := ""
var guided := false

static func receipt(id: String, final: bool) -> String:
	return ("payroll:paid:" if final else "payroll:ally:") + id

static func valid(value: Variant, receipts: Array, unlocked: bool) -> bool:
	if not value is Dictionary or value.get("version") != 1 or not value.get("guided") is bool:
		return false
	var stage: Variant = value.get("step")
	var ally: Variant = value.get("partner")
	if not stage is String or not STEPS.has(stage) or not ally is String or (ally != "" and not ALLIES.has(ally)):
		return false
	if not unlocked and (stage != "offer" or not ally.is_empty()):
		return false
	if value.guided and STEPS[stage].site == "":
		return false
	if stage not in ["failed","abandoned"] and (stage in PAID_STEPS) != (ally != ""):
		return false
	for entry in receipts:
		if str(entry).begins_with("payroll:") and (ally.is_empty() or entry not in [receipt(ally,false),receipt(ally,true)]):
			return false
	for id in ALLIES:
		if receipts.has(receipt(id,false)) != (ally == id):
			return false
		if receipts.has(receipt(id,true)) != (ally == id and stage == "complete"):
			return false
	return true

func snapshot() -> Dictionary:
	return {"version":1,"step":step,"partner":partner,"guided":guided}

func restore(data: Dictionary) -> void:
	step = data.get("step","offer")
	partner = data.get("partner","")
	guided = data.get("guided",false)

func active() -> bool:
	return step not in ["offer","complete","failed","abandoned"]

func interrupt(reason: String) -> bool:
	if not active() or reason not in ["failed","abandoned"]:
		return false
	step = reason
	guided = false
	return true

func site() -> String:
	var location: String = STEPS[step].site
	return ALLIES[partner].site if location == "partner" else location

func chapter() -> String:
	return "WRONG PACKAGE" if partner.is_empty() else "LOOSE ENDS"

func note() -> String:
	if step in ["failed","abandoned"]:
		return "Retry from your partner. The first payment and alliance are safe." if partner != "" else "Retry at Freight Control. No payment was made."
	if step == "complete":
		return ALLIES[partner].ending
	if step == "commission":
		return ALLIES[partner].letter
	return STEPS[step].text

func actions(reachable: bool, wanted: bool) -> Dictionary:
	var options := {}
	if step == "complete":
		return options
	if step in ["failed","abandoned"]:
		return {"retry":"Retry this chapter"}
	if step == "choose":
		for id in ALLIES:
			options[id] = "Sign with "+ALLIES[id].name
	elif site().is_empty() or (reachable and not wanted):
		for id in NEXT[step]:
			options[id] = NEXT[step][id][0]
	if not site().is_empty():
		options["route"] = "Follow this case on the map"
	if active():
		options["abandon"] = "Set case aside • restart this chapter"
	return options

func advance(action: String, reached_site: String, wanted: bool, wallet: RefCounted) -> String:
	# No stale, remote or duplicate handoffs, even if a menu remains open.
	if not wallet.has_receipt("story:night_shift_contact") or not actions(reached_site == site(),wanted).has(action):
		return "invalid"
	if action == "route":
		return "route"
	if action == "abandon":
		interrupt("abandoned")
		return "abandoned"
	if action == "retry":
		step = "commission" if partner != "" else "waybill"
		return "retry"
	if step == "choose":
		if not wallet.credit_once(receipt(action,false),FIRST_PAY):
			return "blocked"
		partner = action
		step = "commission"
		return "allied"
	if action == "deliver" and not wallet.credit_once(receipt(partner,true),FINAL_PAY):
		return "blocked"
	step = NEXT[step][action][1]
	return action
