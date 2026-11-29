# Combined native title review — not an accepted build

This review-only branch combines main `a99ab68de24aaca192d4afa6e821611abdea26fe` with #708 (R9 optics), #709 (prop grounding), #712 (shared mist), #720 (motion refresh), #721 (UI resource reuse), #722 (animation cleanup) and #719 (native capture/publication tooling). The shared mist now follows the motion toggle. Existing PRs retain independent acceptance criteria. No individual PR is approved by this combined branch.

Capture at 1920x1080 using the instructions in [Native title publication](NATIVE_TITLE_PUBLICATION.md), on a clean checkout of this branch. Compare the nighttime, dawn, daylight and neon-dip frames against the current main baseline. Inspect menu readability, reflection clipping, grounding, mist visibility and motion; exercise reduced motion and resume gameplay. For #712, also test live cinematic gameplay near the alley, indoor and distance exit, High profile and fog disabled; record native frame times. A static screenshot cannot prove moving fog or performance. Do not publish these images until the accepted source matches the publication checkout. Do not merge this review branch solely on visual screenshots.

## Matched live mist comparison (native v2)

On the same candidate and imported checkout, use a new absolute `NIGHTGRID_ALLEY_CAPTURE_DIR` and set `NIGHTGRID_SOURCE_REVISION` to HEAD. Run:

```powershell
godot --path . --fullscreen --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan --script res://tools/capture_brickwater_alley.gd -- --measure --profile --trace-only --mist-ab
```

Four actual player-input walks use off/on/on/off order, 90 rendered frames of warmup per walk, identical cinematic renderer options, the same start and end, and VSync off. Only the mist admission profile field is overridden for the off controls; no production switch is added. Raw F8 CSVs and `stream-profile.json` retain per-frame wall, CPU and GPU timing, focus, mist active state and phase. Gate probes cover near/29 m/35 m hysteresis, fog disabled and High profile; they do not substitute for an actual indoor transition. Reject incomplete walks, focus loss, missing expected mist state or nonadvancing on-phase; inspect both repeats and p95/p99 rather than averages alone. Proposed target: report incremental p95 GPU and wall time; no acceptance on script success alone. Keep this evidence separate from publication screenshots.
