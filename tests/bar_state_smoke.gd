extends SceneTree

const Bar = preload("res://scripts/bar_state.gd")
const Ledger = preload("res://scripts/progression_ledger.gd")

func _initialize() -> void:
	# An assertion must leave a failing exit code even under a frame cap.
	quit(1)
	var state := Bar.new()
	var wallet := Ledger.new()
	assert(not state.order(0, wallet))
	assert(wallet.balance == 0 and state.stage == Bar.Stage.SOBER)
	wallet.credit(100)
	assert(not state.order(-1, wallet) and not state.order(2, wallet))
	for i in 4:
		assert(state.order(0, wallet))
		assert(state.stage == i + 1)
		assert(state.walking_input(Vector3.ZERO) == Vector3.ZERO)
		for axis in [-1.0, -.2, 0.0, .2, 1.0]:
			var response := state.steering(axis)
			assert(signf(axis) == signf(response) and absf(response) <= absf(axis))
		state.tick(.5)
	assert(not state.order(1, wallet) and wallet.balance == 68)
	var copy := Bar.new()
	copy.restore(state.snapshot())
	assert(copy.stage == Bar.Stage.SOBER)
	for invalid in [null, "bad", {"points": INF}, {"points": -1}, {"points": 9}, {"points": "1"}]:
		copy.restore(invalid)
		assert(copy.stage == Bar.Stage.SOBER)
	state.rng.seed = 101
	copy.rng.seed = 101
	for cycle in 5:
		var visited := {}
		for i in Bar.SPOTS.size():
			var choices := state.candidates()
			assert(choices == copy.candidates())
			assert(not visited.has(choices[0]) and choices[0] != state.last)
			visited[choices[0]] = true
			state.wake(choices[0])
			copy.restore(state.snapshot())
	state.restore({"points": 3})
	for stage in [Bar.Stage.DRUNK, Bar.Stage.BUZZED, Bar.Stage.SOBER]:
		state.tick(1 / Bar.RECOVERY)
		assert(state.stage == stage)
	assert(state.steering(-.75) == -.75)
	print("BAR STATE PASS")
	quit(0)
