extends RefCounted
## For short-lived SceneTree tests only. Let _exit_tree and queued children
## run before process shutdown. The audio driver uses wall time even when
## the physics and render clocks are accelerated by --fixed-fps.
static func release(tree:SceneTree, fixture:Node)->bool:
	fixture.queue_free()
	await tree.process_frame
	await tree.process_frame
	if is_instance_valid(fixture):
		push_error("Test scene survived queue_free")
		return false
	var until:=Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<until:
		await tree.create_timer(.05,true,false,true).timeout
	return true
