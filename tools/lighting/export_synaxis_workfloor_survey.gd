extends SceneTree
## Survey actual four employee workfloor recipes without a GPU readback or
## running the city. This is input evidence only, not an atlas or bake.
const Workfloor=preload("res://scripts/synaxis_workfloor.gd")
const Ceiling=preload("res://scripts/synaxis_workfloor_ceiling.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("WORKFLOOR_SURVEY FAIL: "+reason)
	quit(1)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not args[0].is_absolute_path() or FileAccess.file_exists(args[0]):
		_fail("Supply a new absolute JSON path")
		return
	var out := args[0].simplify_path()
	var checkout := ProjectSettings.globalize_path("res://").simplify_path()
	if out.begins_with(checkout) or not out.ends_with(".json"):
		_fail("Survey output must be outside checkout")
		return
	var floors: Array = []
	for level in range(1,Workfloor.FLOOR_COUNT+1):
		var deck := Workfloor.new()
		deck.level=level
		deck.survey_static_datums=true
		root.add_child(deck)
		var survey: Dictionary=deck.static_survey
		if survey.get("desks",0)!=28 or survey.get("raceways",0)!=28 or survey.get("chair_poses",[]).size()<28:
			_fail("Incomplete actual floor "+str(level))
			return
		floors.append(survey)
		deck.free()
	var report := {"status":"survey-only","godot":Engine.get_version_info().string,"floor_height_m":Workfloor.FLOOR_HEIGHT,
		"source_hashes":{"workfloor":FileAccess.get_sha256("res://scripts/synaxis_workfloor.gd"),"ceiling":FileAccess.get_sha256("res://scripts/synaxis_workfloor_ceiling.gd")},
		"floors":floors,"ceiling_modules_m":[Ceiling.MODULE_X,Ceiling.MODULE_Z],"ceiling_luminaires":Ceiling.LIGHT_COLUMNS.size()*Ceiling.LIGHT_ROWS.size()}
	var file := FileAccess.open(out,FileAccess.WRITE)
	if file==null:
		_fail("Cannot open new survey output")
		return
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("WORKFLOOR_SURVEY PASS: ",floors.size()," floor recipes; no atlas generated")
	quit(0)
