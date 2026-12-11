extends RefCounted
## QA scene trees must release mixer playback before quitting the engine.
## Use wall time: a --fixed-fps scene can simulate many frames in one mix.

static func stop_and_free(tree: SceneTree, nodes: Array[Node]) -> bool:
	var playback: Array[WeakRef] = []
	for node in nodes:
		node.process_mode = Node.PROCESS_MODE_DISABLED
		_stop_audio(node, playback)
		node.queue_free()
	await tree.process_frame
	var deadline := Time.get_ticks_msec() + 1000
	while _has_live_playback(playback):
		if Time.get_ticks_msec() >= deadline:
			return false
		await tree.process_frame
	for node in nodes:
		if is_instance_valid(node):
			return false
	return true

static func _stop_audio(node: Node, playback: Array[WeakRef]) -> void:
	if node is AudioStreamPlayer or node is AudioStreamPlayer2D or node is AudioStreamPlayer3D:
		if node.has_stream_playback():
			playback.append(weakref(node.get_stream_playback()))
		node.stop()
		node.stream = null
	for child in node.get_children():
		_stop_audio(child, playback)

static func _has_live_playback(playback: Array[WeakRef]) -> bool:
	for guard in playback:
		if guard.get_ref() != null:
			return true
	return false
