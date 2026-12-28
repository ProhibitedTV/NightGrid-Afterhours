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
		# Under --fixed-fps an empty tree can otherwise consume thousands
		# of ticks and trip a test watchdog before the mixer drains.
		OS.delay_msec(10)
		await tree.process_frame
	return true

## Finish a scene-backed script after its checks and reporting are complete.
## Keep the caller's exit status, including failures accumulated by the test.
static func finish(tree: SceneTree, fixture: Node, result: int = 0) -> void:
	if not await release(tree, fixture):
		tree.quit(1)
		return
	tree.quit(result)
