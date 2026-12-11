# Native driving: isolate directional shadow submission

These are optional diagnostic flags for the existing Brickwater gameplay
route, not player settings. Godot 4.8 stable defaults remain unchanged.
Do not benchmark an active editor, OBS session, or background render.

## Anubis evidence

Source: `9bdcb85424295a5528ea3f8856bd91e5bcaca76f` (merged #815).
Godot `4.8.stable.official.6b1d9928d`, Windows, RTX 3060,
Forward+/Vulkan 1.4.357, VSync off, Dummy audio, seed 834726.
The route reached its endpoint twice in each mode, about 227 m through
Southworks, Afterhours and Glassline. Profiling viewport was 1920x1061
and the after-timing chase PNGs were 1886x1061. Live traffic was on except
the explicit traffic-hold control, which leaves the visible vehicles in place
but holds the ambient traffic process. The ordinary native route completed the
walk and drive. Separate headless menu and save checks passed. This is a scripted gameplay route,
not manual play or a whole-city performance claim.

Figures below are p95 milliseconds of wall time between completed draws
from `stream-profile.json`, not physics delta or a summed CPU/GPU time.
CPU/GPU timings are overlapping measurements. All sampled drive frames
remained focused.

| Diagnostic | First pass | Repeat pass |
| --- | ---: | ---: |
| Night, stock, live traffic | 28.77 | 31.84 |
| Night, SSR off, live traffic | 28.83 | 30.97 |
| Night, traffic processing held, stock graphics | 26.08 | 28.94 |
| Night, matched shadow control | 29.83 | 31.25 |
| Night, sun shadows off only | 22.39 | 26.11 |
| Night, four sun splits | 29.46 | 31.58 |
| Night, two sun splits | 26.39 | 29.86 |
| Noon, four sun splits | 27.24 | 29.24 |
| Noon, two sun splits | 26.68 | 29.30 |

Turning off only the directional sun shadow brought shadow draws to zero
and reduced total draw p95 from 9,582/10,098 to 4,343/5,607. Render CPU p95
fell from 15.55/16.97 to 10.11/13.00 ms, and GPU p95 from 8.95/9.00 to
5.33/6.87 ms. This identifies the largest tested contributor; it does not
eliminate the remaining p95 budget miss. SSR was not the main cause.

Two splits kept all shadow casters and the 170 m directional distance.
Night shadow-draw p95 fell from 6,193/6,237 to 3,613/3,845; noon fell from
3,820/3,824 to 3,118/3,121 without a reliable wall-clock gain. In the
matched chase views, nearby vehicle contact and road shadows remained.
Sparse image comparison (55,755 sample locations per pair) found mean
absolute RGB channel differences of 0.007/255 at night and 0.067/255 at
noon, with minor local differences. A single view does not establish
acceptable split transitions, distant silhouettes or interior quality.
Do not enable two splits globally or ship the no-shadow treatment from
these results. Historical Godot 4.7.2 data already recorded ~31–33 ms
optimized fixed-fleet p95 on similar (not fully matched) routes, so this
does not establish a 4.8 regression.

## Reproduce

In a clean isolated Windows checkout, first import with the official
Godot 4.8 console binary. Use separate profile and output directories;
the output directory must not exist. Launch fresh processes and retain
the trace JSON plus original screenshots. Cross-check scene seed,
resolution, focus, exact source revision and completed-route distances.

```powershell
$g = "$env:LOCALAPPDATA\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe"
$env:NIGHTGRID_SOURCE_REVISION = git rev-parse HEAD
$run = Join-Path $env:TEMP ("afterhours-shadow-qa-" + [guid]::NewGuid())
New-Item -ItemType Directory $run | Out-Null
$env:APPDATA = Join-Path $run 'user'
New-Item -ItemType Directory $env:APPDATA | Out-Null
& $g --headless --path . --import --quit
$common = @('--path','.', '--rendering-method','forward_plus',
  '--rendering-driver','vulkan', '--resolution','1920x1080',
  '--audio-driver','Dummy', '--script','res://tools/capture_brickwater_alley.gd',
  '--','--measure','--road-speed','--profile','--trace-only','--drive-evidence')
foreach ($mode in @('night-stock','night-two','night-off','noon-two','noon-stock')) {
    $env:NIGHTGRID_ALLEY_CAPTURE_DIR = Join-Path $run $mode
    $time = if ($mode.StartsWith('noon')) { '--drive-noon' } else { '--drive-night' }
    $treatment = if ($mode.EndsWith('two')) { '--sun-two-splits' } elseif ($mode.EndsWith('off')) { '--sun-shadows-off' }
    & $g @common $time --live-traffic @treatment
    if ($LASTEXITCODE) { throw "Capture failed: $mode" }
}
```

For the alternate controls, add `--ssr-off` or omit `--live-traffic`
individually on the stock night run. `stream-profile.json` now records
visible, shadow and canvas draws separately, plus exact sun mode and
configured distance. A next caster-specific experiment should preserve
nearby and hero casters and the existing lighting policy, then verify
matched close and far day/night views as well as the live route.
