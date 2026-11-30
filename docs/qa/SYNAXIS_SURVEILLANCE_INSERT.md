# Synaxis surveillance insert scope

Reconciled #534 to current main as a single fixed ingress camera insert with a 76-degree lens and camera identifier. Ordinary arrival lens, gate timing, route, finish/skip behavior and updated HQ geometry remain unchanged. The prior badge reader, sliding gate, and optional audio prototype stays in original head b184a6663bd9f227a8bda37528d978e3021bb43b; it is not promoted over newer architectural work. Parent #532 retains badge animation, physical CCTV fitting, authored door behavior, audio and native visual acceptance. This is cinematic presentation only; no surveillance simulation.

### Gate-state staging

The two lobby badge readers share a dedicated emissive material (red locked, green granted), driven by the existing physical gate state, including the later offboarding exit. The imported Owen Pike guard tracks the scripted badge holder during the CCTV insert with the existing bounded skeletal attention controller. A preallocated positional player uses committed `event_door.wav` at the gate on arrival-insert entry; no synthesized audio, new model, light or runtime load. The insert ending, skip, and prologue teardown clear guard attention and stop the cue. Native review should confirm readable status and natural head turn from the fixed camera; the generic door sample is temporary until a dedicated reader/turnstile recording is curated.
