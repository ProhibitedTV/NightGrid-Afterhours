# Godot 4.8 multi-bounce AO review

This is an **opt-in diagnostic**, not a new player default, a replacement for SSAO, or an approved citywide grade. Keep the ordinary High profile and shipping configuration unchanged. Godot's [4.8 project setting](https://docs.godotengine.org/en/latest/classes/class_projectsettings.html#class-projectsettings-property-rendering-lights-and-shadows-multi-bounce-occlusion-enabled) approximates local color bounce in ambient occlusion and requires Forward+. Use a fresh engine process for each mode so the renderer initializes with the chosen shader configuration; do not treat a late `ProjectSettings.set_setting()` call as evidence.

## Run on the GPU workstation

Use an isolated Git worktree with the official Godot 4.8 standard editor, no existing `override.cfg`, and no other editor or runtime operating in that worktree. Import the game first with `godot --headless --path . --editor --import --quit`. Then run, using your installed console binary and new output paths:

```text
python tools/review_multibounce_ao.py --godot <godot-4.8-console> --out <new-absolute-output> --site brickwater
python tools/review_multibounce_ao.py --godot <godot-4.8-console> --out <new-absolute-output> --site hq --campus <retained-campus-candidate>
```

The HQ fixture uses the actual streamed East Staff Core on level 1, not a standalone geometry reconstruction. It needs the existing retained-campus preview candidate. Reuse a known candidate or generate it with the existing build:

```text
blender -b -t 2 --python-exit-code 1 --python tools/asset_refinement/gen2_synaxis_ground.py -- --campus-candidate-out <new-absolute-directory>
```

Each mode uses a separate user-data name and environment. The harness refuses to replace an existing override, writes only the temporary startup override in the worktree, removes it after each run, and refuses to overwrite existing output. No game assets, settings, or saves are changed. If the harness itself was forcibly terminated and its temporary override remains, verify it contains the `afterhours-ao-` user-data name and AO setting before removing it from the test worktree.

The exact same world seed, camera transform, clock, SSAO, renderer, tonemapper and fixed camera exposure are recorded and matched before reporting. The real Forward+/Vulkan framebuffer pair, SHA-256 records, and engine logs are under `<out>/<site>/{off,on}`. The camera is fixed, the player and HUD are hidden, and the world is paused while the shots settle. Review stair nosings and concrete/paint contact shadows inside HQ, then look for crushed detail or halos around the wet alley walls and drain. A hash difference is not artistic approval. Check the raw frames side by side; hold the global switch off unless the contact-shadow improvement is clear and the existing F8 timing checks remain within the RTX 3060's 16.67 ms frame budget in a matched native run.

Append `--fixture-check` for a **headless** smoke that exercises the real site setup, clock, camera, exposure, SSAO request and both startup override modes. It emits matching metadata and logs, not rendered pixels or GPU performance evidence.
