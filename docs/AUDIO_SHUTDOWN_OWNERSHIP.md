# Arcade and FM shutdown ownership

Completed preflight job 142135565444 emitted shutdown warnings after ARCADE_SMOKE (18 objects, 2 resources), ARCADE_WORLD_SMOKE (7 objects, 2 resources) and NIGHTGRID_FM_SMOKE (10 objects, 4 resources). These are actual log observations, not evidence that all leaks occur in the shipped runtime. Arcade smoke queued deletion then quit immediately; FM smoke quit with two live directors. Explicit fixture cleanup and waiting for scene deletion precede success. Runtime audio nodes stop and release streams when exiting; FM consumes its at-most-three acquired threaded loads only on teardown, not in the gameplay frame loop. A teardown can block until those requests complete (Godot ResourceLoader API); no normal-frame synchronous load added. The stricter verbose CI gate rejects residual shutdown warnings, retains diagnostic tails on failure, and may expose further owners requiring investigation. No HQ geometry, lighting, character pins, or frozen campaign changes.

Follow-up: job 142173784805 passed cabinet behavior but still leaked 18 objects and two WAV resources (`start.wav`, `record.wav`), including playback instances. Explicitly stop the old cue before replacing it; allow bounded wall-clock mixer retirement in the headless fixtures, including rapid synthetic catalog transitions and after node deletion. No sleeps/timers added to live gameplay. This is a hypothesis under the unchanged strict leak gate, not a confirmed leak fix. FM and world gates were not reached by the failed preflight.

## Dialogue and scene shutdown in Preview 5

The Linux [preflight run](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/runs/52196007392) logged two surviving objects in the dialogue director test. A verbose Windows run reproduced one AudioStreamPlaybackWAV and its AudioStreamWAV. The scene fixture quit as it stopped a synthetic clip. Stopped dialogue players also kept their last stream assigned after a bank clear.

Finishing a line now detaches the clip from both players. The prewarm bank keeps its own entries until explicitly cleared. The test exercises a completed screen line and an interrupted spatial line. It advances the spatial mixer through physics frames, clears the bank and checks that the clip ID retires while the director is still alive. Only the test waits for asynchronous retirement. The menu and scene fixtures allow queued deletions and the mixer to complete before exit, including under accelerated physics. CI checks the two dialogue tests and world audio for leaked instances and retained resources.

### Reproduce

Run Godot 4.8 with a disposable profile. Start with `godot --headless --verbose --audio-driver Dummy --path . --script res://tests/dialogue_director_smoke.gd`. Repeat for dialogue_wheel and world_audio. Inspect the end of each process log as well as the pass marker.

For the native probe, set APPDATA for the child process to a fresh directory with `nightgrid-reload` in the path. Run `godot --path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1920x1080 --windowed --audio-driver Dummy --fixed-fps 60 --script res://tools/qa/world_reload_probe.gd`. The test writes its own slot, reloads five times and samples the active world and the state after freeing it. Compare CYCLE rows between like phases.

Windows on an RTX 3060 returned to two nodes, zero orphans, 3,709 resources and 1,453,872,880 renderer-reported video bytes after every exit. Godot static memory grew from 276,034,521 to 276,104,929 bytes. The first Windows working-set sample after each freed marker rose from 1,972,527,104 to 2,102,751,232 bytes across the six visits. No ObjectDB or retained-resource warning appeared on exit. These are short measurements with the shared resource cache warm. Longer-term process memory, real audio output and other scenes still need observation.

## Follow-up to the Preview 5 export

[Main preflight 52206256720](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/runs/52206256720) still logged survivors in the creator cast, Cinder R9 and mix actions fixtures. The earlier [integration run](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/runs/52202638822) showed a different set, including the taxi checkpoint and crash tests. A green process status alone missed these diagnostics.

The affected scene tests now use the same fixture release check. The Cinder suspension pads and independent rig, and the crash wall, are siblings of the scene, so each has its own cleanup. The cast, Cinder, mix actions and vehicle job steps additionally require their pass marker and inspect verbose output for leaked instances, retained resources and script errors. Normal gameplay has no extra timer or memory scan.

Use verbose output for individual reproductions as above. A clean short run cannot rule out longer-lived retention. Keep the repeated world probe and the full session soak separate from this test shutdown diagnosis.

### Dealer and Dock Watch fixtures

Linux preflight [52211657659](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/runs/52211657659) passed the seven originally reported tests without an exit warning. The dealer visit and Dock Watch frontage tests still reported 16 and 8 live ObjectDB instances respectively. Those runs did not log instance types. Both tests quit with their entire game scene attached. They now use the same explicit scene release and mixer retirement interval, and CI requires their success markers and clean verbose exits. Keep the dealer test at fixed 60 Hz. Timing in short-lived test processes cannot establish the cause of long-session memory growth.

### World fixtures

Repeated Linux preflights [52213006856](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/runs/52213006856), [52214156632](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/runs/52214156632) and [52214540001](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/runs/52214540001) showed that the warning moves between otherwise successful tests. Examples include courier hand contact, street geometry, bus bodywork, interior reload and Mara’s character. The Mara run also reported a retained resource. Nonverbose counts alone do not identify the owner.

Use the shared scene retirement helper for a short-lived SceneTree test that owns a complete game world. Call release when there are further assertions after teardown, or finish at the original successful exit, passing through any accumulated error status. The helper queues deletion, verifies the world has retired and allows the mixer 250 ms of wall time. Short sleeps between frames bound how many fixed-rate ticks the now empty test can run. An accelerated test used to consume its entire tick limit during that interval and exit without the expected success marker. This wait is confined to the test process after gameplay ends. Leave early failures and engine diagnostics visible.

### Shipping-scene handoff

The [Preview 6 main preflight](https://github.com/ProhibitedTV/NightGrid-Afterhours/actions/runs/52221480369) passed the seven original cases and the scene checks. The studio intro smoke reported eight live objects when quitting immediately after the headless intro changed to the game world. The test now retires that replacement scene after verifying the menu, before reporting success. CI checks its verbose log. The title sequence and the game’s own quit behavior are unchanged.

A separate Windows connected-campaign run on revision 65b96964 saved once and restored five times under Godot 4.8 Forward+ Vulkan on an RTX 3060. Each exit returned to two nodes, zero orphans and 3,732 resources. The renderer reported 1,465,472,080 video bytes after the first exit and 1,465,490,608 after each subsequent exit. The renderer process working set went from 2,255,532,032 bytes to 2,362,200,064 bytes. The six short cycles did not report an ObjectDB or retained-resource warning. They do not establish long-session memory stability.
