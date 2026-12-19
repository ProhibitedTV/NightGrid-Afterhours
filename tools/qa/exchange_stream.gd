extends "res://tools/qa/urban_review.gd"
## Separate instrumented run. Keep the reference drive and timing loop intact.
const Profile = preload("res://scripts/streaming_profile.gd")
var _mark := 0

func _drive(film: bool) -> bool:
	if film or regional:
		return false
	Profile.events.clear()
	Profile.enabled = true
	var result := await super._drive(false)
	Profile.enabled = false
	return result

func _census(lap: int) -> void:
	super._census(lap)
	var stages := []
	for span in Profile.events.slice(_mark):
		if span.category == "chunk_stage":
			stages.append(span)
	_mark = Profile.events.size()
	# set_focus() completes any boot/teleport work synchronously before
	# recorder.begin_capture. Use the active lap's counted stages only.
	var csv := FileAccess.open(out.path_join("stream%d.csv"%lap),FileAccess.READ)
	var count := 0
	csv.get_csv_line()
	while not csv.eof_reached():
		var fields := csv.get_csv_line()
		if fields.size() == 9:
			count += int(fields[8])
	assert(count > 0 and stages.size() >= count)
	info["stages%d"%lap] = stages.slice(stages.size()-count)
