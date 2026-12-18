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
	var out := FileAccess.open("res://qa-output/cascadia/survey.json",FileAccess.WRITE)
	out.store_string(JSON.stringify(snapshot))
	out.close()
	quit()
