extends SceneTree
## Development-only snapshot of the runtime alignment for the relief baker.
const Graph = preload("res://scripts/cascadia_graph.gd")

func _initialize() -> void:
	var graph := Graph.new()
	var snapshot := {"revision":graph.revision,"sites":{},"roads":[],"shores":[],"hills":[]}
	for id: String in graph.sites:
		var p: Vector3 = graph.sites[id]
		snapshot.sites[id] = [p.x,p.z]
	for road in graph.roads:
		var path := []
		for p: Vector3 in road.line:
			path.append([p.x,p.y,p.z])
		snapshot.roads.append({"from":road.a,"to":road.b,"points":path})
	for outline in graph.shores:
		var polygon := []
		for p in outline:
			polygon.append([p.x,p.y])
		snapshot.shores.append(polygon)
	for p in graph.hills:
		snapshot.hills.append([p.x,p.y,p.z])
	var output_directory := ProjectSettings.globalize_path("res://").path_join("qa-output/cascadia")
	if not DirAccess.dir_exists_absolute(output_directory):
		push_error("Create the isolated Cascadia QA output directory before recording a survey.")
		quit(1)
		return
	var out := FileAccess.open(output_directory.path_join("survey.json"), FileAccess.WRITE)
	if out == null:
		push_error("Unable to write Cascadia survey: %s" % error_string(FileAccess.get_open_error()))
		quit(1)
		return
	out.store_string(JSON.stringify(snapshot))
	out.close()
	quit()
