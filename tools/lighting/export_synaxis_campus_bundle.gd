extends SceneTree
## Run only inside the original validated isolated fitout project.
## Bundle all imported resources together; fail closed on external references.
const Review = preload("res://scripts/synaxis_baked_preview.gd")

func _initialize() -> void:
	call_deferred("_run")

func _fail(reason: String) -> void:
	push_error("CAMPUS_BUNDLE FAIL: "+reason)
	quit(1)

func _run() -> void:
	var base := ProjectSettings.globalize_path("res://")
	var scene := base.path_join("scenes/synaxis/ground_envelope.tscn")
	if not FileAccess.file_exists(base.path_join("nightgrid_bake_pilot.marker")) or not FileAccess.file_exists(base.path_join("validated-bake.json")):
		_fail("Require original isolated validated bake")
		return
	if FileAccess.get_sha256(scene)!=Review.SCENE_SHA or FileAccess.get_sha256(scene.get_basename()+".exr")!=Review.EXR_SHA or FileAccess.get_sha256(scene.get_basename()+".lmbake")!=Review.DATA_SHA or FileAccess.get_sha256(base.path_join("assets/models/nightgrid/synaxis_architecture/ground_envelope_campus_candidate.glb"))!=Review.SHELL_SHA:
		_fail("Source atlas/scene/shell hash mismatch")
		return
	var packed := load("res://scenes/synaxis/ground_envelope.tscn") as PackedScene
	if not Review.valid(packed):
		_fail("Original receiver hierarchy invalid")
		return
	packed.set_meta("native_baked_scene_sha256",Review.SCENE_SHA)
	packed.set_meta("native_shell_sha256",Review.SHELL_SHA)
	var output := base.path_join("campus_fitout_review.res")
	if FileAccess.file_exists(output):
		_fail("Preserve existing bundle; use a fresh output")
		return
	if ResourceSaver.save(packed,output,ResourceSaver.FLAG_BUNDLE_RESOURCES)!=OK:
		_fail("Resource bundling failed")
		return
	var local_path := "res://"+output.get_file()
	var hash := FileAccess.get_sha256(output)
	if Review.load_review(local_path,hash)==null:
		_fail("Bundle is not independently loadable or has external dependencies; preserve for diagnosis")
		return
	print("CAMPUS_BUNDLE PASS: ",output," SHA256 ",hash)
	quit(0)
