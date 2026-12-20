# Synaxis breakroom cold versus repeat setup

The breakroom's first construction is distinct from the repeat HQ
reconstruction hitch. Native RTX 3060 replay on diagnostic #821 saw
cold `synaxis_hq_breakroom` spans of 154–162 ms, but one
~87 ms repeated HQ attachment spent only 0.729 ms in the breakroom.
Don't expect a breakroom tune-up to cure that repeat hitch.

## Reproduce (Godot 4.8 stable, new process)

```sh
godot --headless --path . --import --quit
godot --headless --path . --script res://tools/qa/profile_synaxis_breakroom.gd
godot --headless --path . --script res://tests/synaxis_breakroom_smoke.gd
```

The first command imports source in an isolated checkout. The profiling
script creates the same authored GLB, exact material overrides, chairs
and lights twice, then reports per-resource import-load spans and the
other constructor spans. A new process resets the in-process material
cache, not OS file/driver caches. Do not sum nested leaf and parent
spans. Compare total wall time and sum only `synaxis_breakroom_map_load`
when quantifying texture work.

Official 4.8 Linux headless sample: 381.57 ms cold (379.17 ms / 99.4%
in 15 synchronous 1K PBR map loads), 0.187 ms repeat with zero map
loads. Kit instantiation plus attachment was 0.130 ms cold; both chair
colliders together were 0.237 ms. The existing authored kit, map,
doorway, mission anchor, furniture and wall mounting smoke passed.
These are resource-loading observations, not GPU or target PC timings.

This change does not move or reorder work, add preloading, change any
geometry, or alter saves. A future candidate must measure total cold
startup as well as the HQ span and verify native close-up, collision,
doorway and entry parity; moving the wait to startup is not a gain.
