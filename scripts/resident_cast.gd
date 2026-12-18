extends RefCounted
## Public Blender exports. Indices match the six existing logical styles.
enum { RIGGER, TECH, CLERK, SURVEYOR, AGENT, DISPATCH }
const MODELS: Array[PackedScene] = [
	preload("res://assets/models/nightgrid/residents/rigger.glb"),
	preload("res://assets/models/nightgrid/residents/technician.glb"),
	preload("res://assets/models/nightgrid/residents/clerk.glb"),
	preload("res://assets/models/nightgrid/residents/surveyor.glb"),
	preload("res://assets/models/nightgrid/residents/agent.glb"),
	preload("res://assets/models/nightgrid/residents/dispatcher.glb"),
]

# First two positions are the surveyed frontage walks. Morrow Bay uses
# all six seed outcomes, weighting repeat occupations in each district.
const MIX = {
	"ironhaven": [RIGGER, DISPATCH],
	"redwood-heights": [SURVEYOR, TECH],
	"saltmere": [CLERK, RIGGER],
	"ashford": [TECH, CLERK],
	"delta-junction": [DISPATCH, AGENT],
	"silica-valley": [AGENT, SURVEYOR],
	"WEST DOCKS": [RIGGER, TECH, CLERK, RIGGER, TECH, DISPATCH],
	"BRICKWATER": [RIGGER, TECH, CLERK, SURVEYOR, TECH, DISPATCH],
	"GLASSLINE": [SURVEYOR, TECH, CLERK, SURVEYOR, AGENT, DISPATCH],
	"VESPER MARKET": [RIGGER, TECH, CLERK, SURVEYOR, AGENT, CLERK],
	"AFTERHOURS": [RIGGER, TECH, CLERK, DISPATCH, AGENT, TECH],
	"NORTH QUAY": [RIGGER, TECH, AGENT, SURVEYOR, AGENT, DISPATCH],
	"SOUTHWORKS": [RIGGER, TECH, CLERK, RIGGER, AGENT, DISPATCH],
	"HORIZON GARDENS": [TECH, CLERK, AGENT, SURVEYOR, AGENT, DISPATCH],
}

const STAFF = {
	"WAREHOUSE": [RIGGER, TECH], "UTILITY": [TECH, RIGGER],
	"GARAGE": [TECH, RIGGER], "FIRE": [RIGGER, TECH],
	"DISPATCH": [DISPATCH, AGENT], "ARCADE": [TECH, SURVEYOR, CLERK, AGENT, RIGGER],
	"CLUB": [TECH, AGENT, CLERK], "BAR": [SURVEYOR, CLERK, DISPATCH],
	"STALL": [TECH, CLERK], "CAFE": [AGENT, CLERK],
}

# Entries follow the permanent desk order in SynaxisWorkfloorStaff.NAMES.
const DEPARTMENTS = [
	[CLERK, DISPATCH, AGENT, SURVEYOR, CLERK, TECH, AGENT, DISPATCH],
	[AGENT, TECH, CLERK, SURVEYOR, AGENT, DISPATCH, CLERK, TECH],
	[TECH, AGENT, CLERK, SURVEYOR, DISPATCH, AGENT, CLERK, TECH],
	[DISPATCH, CLERK, TECH, AGENT, SURVEYOR, CLERK, TECH, AGENT],
]
const SUPPORT = {
	"vesper_threadline_clerk": CLERK, "quay_standard_clerk": TECH,
	"vesper_line_clerk": AGENT, "nocturne_clerk": DISPATCH,
	"obscura_clerk": SURVEYOR, "second_signal_clerk": RIGGER,
	"cfo": SURVEYOR, "cto": CLERK, "coo": DISPATCH, "legal": AGENT,
	"chro": CLERK, "culture": AGENT, "talent": TECH,
	"arthur": SURVEYOR, "imani": CLERK, "marcus_vale": DISPATCH,
}

static func staff(id: String) -> int:
	if id.begins_with("worker_"):
		var parts := id.split("_")
		if parts.size()==3 and parts[1].is_valid_int() and parts[2].is_valid_int():
			var floor_index := int(parts[1])-1
			var seat := int(parts[2])
			if floor_index>=0 and floor_index<DEPARTMENTS.size() and seat>=0 and seat<DEPARTMENTS[floor_index].size():
				return DEPARTMENTS[floor_index][seat]
	return SUPPORT.get(id,-1)

static func style(district: String, roll: int) -> int:
	var choices: Array = MIX.get(district, [])
	return roll if choices.is_empty() else choices[posmod(roll, choices.size())]

static func host(kind: String, variant: int) -> PackedScene:
	var choices: Array = STAFF.get(kind, [AGENT, CLERK, DISPATCH, SURVEYOR])
	return MODELS[choices[posmod(variant, choices.size())]]
