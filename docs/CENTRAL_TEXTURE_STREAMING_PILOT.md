# Central Exchange texture streaming pilot (Godot 4.8)

The pilot is off in regular editor, playtest, and packaged builds. It stages two
fresh, detached worktrees with byte-identical copies of one authored 2K facade's
brick albedo, normal, and roughness sources. Only Central Exchange's brick
facade moves to those copies. Both worktrees request the same normal-map
interpretation, VRAM compression, and mipmaps; only the importer and streaming
switch differ. The permanent shared asphalt and original masonry resources are
untouched. No new texture source binary is committed. Both modes keep the original shared
material resident, so this measures a treatment delta, not net production savings.
No budget or max-quality
cap is changed. [Official documentation](https://docs.godotengine.org/en/4.8/tutorials/rendering/texture_streaming.html).

## Anubis (PowerShell, from a clean checkout of this revision)

Use local SSD paths. Each worktree needs a full checkout and its own import
cache. Do not use production saves for the trial. This scripted capture uses the
same actual-game camera sequence and fixed times from
`tools/capture_central_frontages.gd`, including asphalt as the control.

```powershell
$g = "$env:LOCALAPPDATA\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe"
$run = Join-Path $env:TEMP ("afterhours-texture-" + [guid]::NewGuid())
New-Item -ItemType Directory $run | Out-Null
$env:NIGHTGRID_SOURCE_REVISION = git rev-parse HEAD
foreach ($mode in @("baseline", "streamed")) {
    $tree = Join-Path $run $mode
    python tools/stage_central_texture_pilot.py --mode $mode --out $tree
    if ($LASTEXITCODE) { throw "Staging failed" }
    & $g --headless --path $tree --import --quit
    if ($LASTEXITCODE) { throw "Import failed" }
    & $g --headless --path $tree --script res://tools/check_central_texture_pilot.gd -- $mode
    if ($LASTEXITCODE) { throw "Incorrect texture class, dimensions, or control" }
}
foreach ($mode in @("baseline", "streamed")) {
    $tree = Join-Path $run $mode
    $env:APPDATA = Join-Path $run "$mode-user"
    $env:NIGHTGRID_TEXTURE_PILOT_MODE = $mode
    & $g --path $tree --rendering-method forward_plus --rendering-driver vulkan --resolution 1920x1080 --disable-vsync --script res://tools/capture_central_frontages.gd
    if ($LASTEXITCODE) { throw "Capture failed" }
}
```

Run the capture loop in a disposable PowerShell window (it changes APPDATA for
save/config isolation). Keep each `exports/central_exchange_review` folder,
the staging manifest, and the GPU/driver identity. Repeat in reverse order in
fresh processes, preserving both outputs. Keep clocks, effects, frame limiter,
resolution, drive and background load the same. For each pose compare
peak reported video/texture memory, streamed residency (baseline must be zero;
candidate must be nonzero on the treated view), p95/p99/max draw interval,
and counts over 16.67 and 33.3 ms. Inspect the same brick closeups at 100%
and confirm asphalt control, then use the same walking route with the game's
F8 frame trace for first approach and repeat; specifically check texture
arrival/popping on the first approach. Static draws don't prove traversal
performance. If the headroom is negligible, a hitch repeats, or the brick
doesn't sharpen to parity, keep regular imports. No native gains are claimed
until these checks run.
