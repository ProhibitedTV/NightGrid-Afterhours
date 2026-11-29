extends Node3D
## Bounded imported static fixtures, one MultiMesh per candidate per workfloor.
const Fit = preload("res://scripts/anubis_fitted_dressing.gd")
const SOURCES = {
	"tray-a": preload("res://assets/art/anubis/synaxis_workfloor/tray-a.glb"),
	"tray-b": preload("res://assets/art/anubis/synaxis_workfloor/tray-b.glb"),
	"power-a": preload("res://assets/art/anubis/synaxis_workfloor/power-a.glb"),
	"power-b": preload("res://assets/art/anubis/synaxis_workfloor/power-b.glb"),
}
var _poses: Dictionary = {}
var _meshes: Dictionary = {}

func add_fixture(id: String, envelope: Vector3, bottom: Vector3) -> bool:
	# The fitted helper caches the mesh and source transform. Temporary
	# nodes are never retained in the finished workfloor.
	var minimum := Vector3(.60,0,0) if id.begins_with("tray") else Vector3.ZERO
	var view := Fit.place(self,"FitProbe",SOURCES[id],id,envelope,bottom,false,minimum)
	if view == null:
		return false
	if not _poses.has(id):
		_poses[id] = []
		_meshes[id] = view.mesh
	_poses[id].append(view.transform)
	remove_child(view)
	view.free()
	return true

func finish() -> void:
	for id in _poses:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = _meshes[id]
		var poses: Array = _poses[id]
		batch.instance_count = poses.size()
		for i in poses.size():
			batch.set_instance_transform(i,poses[i])
		var node := MultiMeshInstance3D.new()
		node.name = str(id)
		node.multimesh = batch
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_poses.clear()
	_meshes.clear()
