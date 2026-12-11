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

### Native result: do not ship the plain corridor

On Anubis, official Godot 4.8 and RTX 3060 Forward+/Vulkan, diagnostic
revision `0c4a9af858483c959b747096a69d29fc2a2b7f99` completed both
227 m routes at 130 km/h. Two matched night orders showed warm p95
33.44→30.08 ms and 32.75→30.70 ms, about 11% fewer warm draws,
and no occupied or forward readiness misses or collision fallback in the
candidate. This does **not** constitute an overall improvement: warm
tail stalls rose from 41/43 ms to 137/141 ms.
Camera parity was not independently closed on those runs.

Both candidate stalls were at z≈143–145 and overlap with a repeated
phase-zero `chunk_stage` for block `(1,-1)`: 87.991 and 90.343 ms.
Its nested `shell_creation_and_registration` took 87.797 and 90.046 ms.
The empty landmark label does not mean this is a generic block; it hosts
authored Synaxis HQ and its forecourt. The controls built that block
before the timed route. The candidate both built it before the route and
rebuilt it on the repeat. A single outer span cannot separate script
construction from RenderingServer/PhysicsServer registration; the new
nested timing tags identify the precise children and build groups.

### Follow-up: single-block retained-HQ diagnostic

Before changing any policy, compare the earlier matched runs against
`--prefetch-corridor-retain-hq`, using the same guarded camera and sample
settings. This retains only an already-resident HQ block while focus is
within four blocks of it. Ordinary hysteresis is unchanged; there is no
forced preload, indefinite world pin, altered collision shape, save
change, or player setting. This experiment can hold **one more complete
authored block** near the turnaround. Account for its memory even if
the GPU's resident draw set is unchanged. Capture OS/process and 4.8
video/texture bytes at the same accepted poses in separate review runs.

Inspect `stream_state.hq_instance` for repeated activation (same ID across
the turnaround is expected only in the retention treatment).
Inspect `spans` for `synaxis_hq_scene_attach`, `synaxis_forecourt_scene_attach`,
`parcel_shell_build_and_attach` and the nested HQ build phases. To link
them to a hitch, overlap their `start_us .. start_us + duration_us` with
the preceding and current `frames[].end_us` in the same run; never
double-count overlapping parent and child durations. Match actual
`frames[].camera` position, aim and field of view at comparable z
before drawing a causal conclusion. Reject the treatment if it moves
the long stall to another measured part of the route, creates visual or
collision gaps, or cannot justify its bounded memory cost. No defaults
are promoted by this diagnostic.
