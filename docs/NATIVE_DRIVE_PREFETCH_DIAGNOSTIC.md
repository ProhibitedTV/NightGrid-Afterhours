# Native predictive streaming diagnostic (Godot 4.8)

This probe changes one thing in memory: the existing Brickwater replay can use
the car's real velocity for a 1.25-second lookahead, or keep the forecast equal
to the occupied cell. It does not change the focus radius, static geometry,
shadows, collision priming, staging, normal builds, settings, or saves. The
route is the existing 227 m Southworks → Afterhours → Glassline drive, using
25 cars and four buses when the standard fleet is restored.

## Native procedure

Use an isolated checkout/save location and verified official Godot 4.8. Run this
from a disposable PowerShell session. No public stream or recording is needed.

```powershell
$g = "$env:LOCALAPPDATA\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe"
$output = Join-Path $env:TEMP ("afterhours-prefetch-" + [guid]::NewGuid())
New-Item -ItemType Directory $output | Out-Null
$env:APPDATA = Join-Path $output "user"
$env:NIGHTGRID_SOURCE_REVISION = git rev-parse HEAD
$project = (Get-Location).Path
& $g --headless --path $project --import --quit
if ($LASTEXITCODE) { throw "Import failed" }
$common = @("--measure","--profile","--live-traffic","--trace-only")
foreach ($item in @("night:velocity:a","night:zero:a","night:zero:b","night:velocity:b",
                   "noon:velocity:a","noon:zero:a","noon:zero:b","noon:velocity:b")) {
    $time,$mode,$order = $item -split ":"
    $env:NIGHTGRID_ALLEY_CAPTURE_DIR = Join-Path $output "$time-$mode-$order"
    & $g --path $project --rendering-method forward_plus --rendering-driver vulkan --resolution 1920x1080 --script res://tools/capture_brickwater_alley.gd -- @common "--drive-$time" "--prefetch-$mode"
    if ($LASTEXITCODE) { throw "Rejected drive: $item" }
}
# Separate run only for inspection: captures interrupt frame timing.
foreach ($mode in @("velocity","zero")) {
    $env:NIGHTGRID_ALLEY_CAPTURE_DIR = Join-Path $output "noon-$mode-visual"
    & $g --path $project --rendering-method forward_plus --rendering-driver vulkan --resolution 1920x1080 --script res://tools/capture_brickwater_alley.gd -- @common --drive-noon "--prefetch-$mode" --prefetch-view-review
    if ($LASTEXITCODE) { throw "Rejected visual replay: $mode" }
}
```

Use each `stream-profile.json` and the corresponding F8 CSVs. Reject timing
samples with `settings.timing_eligible=false`, incomplete route, a focus loss,
missing/nonfinite frame data, wrong adapter/renderer, different resolution,
seed, graphics settings, or traffic counts. Compare first vs first and repeat
vs repeat in both run orders. Reports have start/end batch inventories,
per-frame loaded/pending/staging, occupied/forecast cells, one/two-ahead
completion, route coordinates, render CPU/GPU, visible/shadow/canvas
submissions and F8 render intervals. Compare per-position bins, p95/p99, and
>16.67/>33.3 ms counts, not just peak FPS. Do not conclude a render benefit
unless timings improve consistently and the same route has comparable speed.

Review matching PNGs at z=176, 116, 58, and 0 on both passes, verifying actual
coordinates and camera first. The capture rejects empty, small and near-uniform
buffers; also inspect for facades suddenly absent, temporary gaps, and
silhouette changes at parcel borders. A late or missing occupied or forward
cell is a signal to chase, not itself proof the cell was in view. For transient
pop-in between checkpoints, repeat the same run with a separate local visual
recording (do not include its timing). Reject zero lead as a shipping change if
faster timings buy visible pop-in, route misses, or sustained collision fallback.

## Corridor candidate

Run `--prefetch-corridor` in place of `--prefetch-zero` in the same matched
ABBA loop, and in a separate visual review. Keep the exact 1.25-second
forecast and normal occupied 5×5 ring. Candidate forecast-only full-detail
blocks are selected within one cell of the focus-to-forecast direction
(three cells wide on the cardinal route). Collision priming, existing
staging, unload hysteresis, and previously loaded geometry stay unchanged.
The diagonals use distance from the center line, not a widened cardinal
swath. This is a new experiment, not a new game default.

Check comparable two-ahead **per-frame** misses as well as basic occupancy
and p95; reject any new sustained misses or visible approach pop-in.
Settled headless inventories do not establish readiness during a real
drive. Run the pure logic/staging smoke after importing:

```text
godot --headless --path . --script res://tests/predictive_lead_probe_smoke.gd
```
