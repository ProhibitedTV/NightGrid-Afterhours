extends SceneTree
## The saved revision still belongs to Graph. Its LF and CRLF versions may
## share the same relief only if both hashes come from the current file.
const Habitat = preload("res://scripts/cascadia_habitat.gd")
const Graph = preload("res://scripts/cascadia_graph.gd")

func _initialize() -> void:
	var plain := FileAccess.get_file_as_string(Graph.source_path()).replace("\r\n", "\n")
	var expected := Graph.layout_key()
	var edited := "cs1-" + (plain + " ").sha256_text().left(12)
	var ok := not plain.is_empty()
	for source: String in [plain, plain.replace("\n", "\r\n")]:
		var baked := "cs1-" + source.sha256_text().left(12)
		ok = ok and Habitat._survey_matches(baked, expected)
		ok = ok and not Habitat._survey_matches(baked, edited)
	ok = ok and not Habitat._survey_matches(edited, expected)
	if ok:
		print("LAND REVISION PASS")
	else:
		push_error("Cascadia revision guard failed")
	quit(0 if ok else 1)
