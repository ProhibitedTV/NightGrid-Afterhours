# Night Shift Repairs • Phase 2 lighting review

**Location** — the existing Brickwater service alley between Night Shift Repairs and Jade Laundry, block (−2, 1), centred at (−87, 0, 87). The separate COIL passage at (−3, 1) remains intact.

[Matched player walk](walk.mp4) • [Central Exchange release drive](drive.mp4) • [Full-width wet comparison](full.jpg) • [Material and fixture provenance](../../../assets/models/nightgrid/brickwater_alley/SERVICE_SPINE.json)

![Same player route before and after, reference on the left](move.jpg)

## Composition

A rain shade with folding arms, scalloped edge and enclosed task light now shelters the workshop display. A ledge and three repurposed herb tins sit below the glazed opening. The canopy opposite the entrance protects the meter bank, isolators and data feed. A separate folded metal gutter serves the repair entrance. Paired conduits, stand-offs, cable rungs and suspended runs connect the two elevations. A cooler service light and warm window return give the two sides different roles. All new fittings are a single static, opaque glTF surface. The original moving leaf, handle, sign, rooms, benches, racks, entrance and collision owners stay live.

The first iteration obstructed the trailing camera around frame 100. The revised tray moved 1.59 m along the lane and 1 m up, under the sills and clear of the escape and condenser. A tighter service loop keeps the centre above 4.72 m. One bevel segment with weighted normals reduced the glTF from 4,682,304 to 2,331,656 bytes. Rechecked 115 fixed-step frames with actual movement input, the same start and end and 19.66 m travelled. Two atlas panels initially read upside down. Correcting the UV orientation restored lettering on both sides.

### Matched native frames

Left is the unchanged integrated game. Right is the revised slice. Six conditions use the same 65° vertical lens at 1.72 m. Rows are clear 12.50, overcast 12.50, late sun 17.65, early twilight 19.15, night 22.10 and rain 22.10. Those time values are decimal hours. The engine uses the same evening sky preset at both transition times and selects storm_day for rain. The rain film measured 0.74. No exposure or sky overrides were applied.

![Six clock and weather conditions](clock.jpg)

![Shop, door, overhead view, close detail, drain and reverse view](frontage.jpg)

## Reference transport

Left to right below are the original Godot view, the local Cycles study and the revised Godot view. The reference uses exported indexed positions, UVs, live fixture locations, albedo and normal textures where available and the actual view transforms. Godot +Y maps to Blender +Z. Blender 5.3, OptiX on the RTX 3060, 12 samples with denoising, five bounces, AgX and a manually chosen +2.15 stops. The lower exposure trial buried the threshold.

The modeled sign falls off quickly around the corner. A shielded task light faces the moving door instead of increasing emissive energy across the facade. Indirect response on the display sill, under-canopy paving and opposing wall follows measured clearances. The warmer pavement stops at the cooler service equipment. Visual review still shows repeated upper windows, an unusually milky door and an abrupt transition to the distant street.

![Game before, Cycles transport study, game after](cycles.jpg)

The survey exports a limited set of receivers. It omits the distant skyline, sky panorama, dynamic actors, some decal and particle layers, procedural glass, and engine-specific shader behavior. Light power conversion and environment fill are approximations. Empty backgrounds in these studies are outside the exported parcel. The following pairs are **Godot left, Cycles right** for the repair workshop, Vesper Market, Afterhours, North Quay, Horizon Commons and Glassline. The courtyard study includes the retained RenderingServer paving transforms. These are reference sites, not claims of additional district upgrades. In particular, the Vesper display glass obscures shelving in the offline version, the garden frame lacks surrounding vegetation and the North Quay pair covers the sheltered passage, not the full harbor.

![Other local reference studies](references.jpg)

[Full Cycles frames and secondary camera records](studies/) • [Regression results](regressions.json)

## Feature decisions

| Priority | Controlled observation | Decision |
|---|---|---|
| 1 • geometry | Night view median viewport GPU 4.67 ms originally and 4.79 ms for the first fitted assembly alone. Clearer silhouette and comprehensible utilities. | Keep the lighter revision. One shared surface, imported LOD and shadow generation, no extra collider. |
| 2 • receiver atlas | Initial geometry plus receivers 4.91 ms. Large improvement to unlit wall edges, shaded steps and the meter panel. | Keep one 336×384 linear mipmapped RGBA texture. Decode task energy separately from dynamic night intensity. |
| 3 • practical lighting | Original two-spot trial 4.98 ms. Little additional benefit from the second spot at the workroom. | Use baked task response at the workroom. Retain one shadowless doorway spot for moving actors and the leaf, range 3.65 m, faded out by 19 m. |
| 4 • optical experiments | Same-night control 4.67 ms, ACES 4.68, AgX 4.87 and SSIL 5.57. AgX subdued highlights but lost separation in the dark foreground. SSIL lifted the walls at a higher cost. | Retain Filmic and the existing global settings. |
| Deferred | No measured need for SDFGI, VoxelGI, a whole-block LightmapGI bake, another reflection pass or fog volumes. | No unmeasured default changes. No broad TAA, grading, depth-of-field, wind or vegetation changes. |

[Optical comparison, from top down Filmic, ACES, AgX and SSIL](optics.jpg). Single 120-frame stationary windows, separate launches for geometry and receivers. The differences include run variance. The optical modes are sequenced in one session. No additive cost model is implied. In the following plate the columns are geometry, fitted receiver lighting, the two-spot trial and the camera-safe revision.

![Stationary feature isolation](ab.jpg)

### Surface details

The wall reuses the CC0 brick scan at 2.5 m. The planar inward returns avoid three-way triplanar fetches. Matching roughness and tangent-space normal maps retain fine mortar variation. Lower masonry gains a damp band. Rust residue follows the fasteners and condenser, and a downspout marks the adjacent pavement. The imported assembly has metre UVs, a second channel for substrate and short-range cavity shading, vertex tints and a shared four-panel enamel atlas. The metal finish reuses the existing photographic blue plate set. The service kit deliberately uses a single substrate family. Canvas, herbs and wood are tinted low-cost treatments and need dedicated close-up scans for a final art pass.

Blender casts short hemisphere rays at service faces and across floor and wall receiver grids. It estimates diffuse task illumination from samples on the actual linear fixtures and tests rain exposure using five overhead rays. These are local visibility and direct irradiance approximations, not a full GI solution. They modulate the weather clock and night signal. Drip-edge retention, dry shelter, normal detail, roughness, the existing two reflected signs and a ray-plane highlight for the canopy diffuser remain on the opaque pavement. The approximation cannot see moving occluders. The existing steam, SSR, SSAO, shadows, fog and bloom remain active. No extra reflection camera, per-fixture processing, general texture bombing, parallax, extra particles or persistent nighttime light in the albedo.


## Native performance

Anubis • Godot 4.8 stable • Vulkan Forward+ on NVIDIA RTX 3060 12 GB • 1920 × 1080 • scale 1.0 • fixed physics 60 Hz • seed 834726 • exposure 1.0 • VSync off • Dummy audio • isolated user profiles. These are wall intervals between draw callbacks, not display presents. The fixed 30 fps readback sequences are exclusively for visual inspection. Timing windows use uncapped simulation and no image readback. Raw arrays are stored as p50, p95, p99 and max. Timings and counters can lag one another.

### Brickwater source-project campaign

Ordinary graphical Godot process, actual streamed scene and fixed inspection lens. Each row uses the original and final calibrated camera, weather and hour. Median GPU cost increased at the approach. The worst direction remains the exit looking toward the street. Daytime and reverse p95 increased, so this is not a blanket performance win.

| Station | p50 ms | p95 ms | GPU p50 ms | Draws p50 |
|---|---:|---:|---:|---:|
| Clear midday |6.01 → 10.07|9.63 → 13.18|4.19 → 4.22|1644 → 1644|
| Night |6.39 → 7.12|10.24 → 10.18|4.67 → 4.97|2164 → 2164|
| Rain |9.68 → 7.14|11.58 → 10.64|4.77 → 4.76|2212 → 2215|
| Storefront |10.04 → 10.19|11.87 → 11.15|4.30 → 4.29|2342 → 2343|
| Doorway |11.58 → 11.25|13.89 → 12.95|4.23 → 4.25|2880 → 2885|
| Reverse |18.84 → 18.82|23.28 → 23.75|5.92 → 5.97|6211 → 6213|

[Station summaries](stations.json) • [Original station samples and camera manifests](stations.json.gz). Use shbefore and shraised for endpoints. The initial trial with two spots is shall1. The intermediate shfinal used the first tray position and was rejected following the walk. The shoptics, shkit and shbake sets are isolated experiments. The median draw count can move with dynamic subjects even for one static surface.

### Central Exchange • Windows Desktop release

Main at 83acb780 has the same Git tree 7703ca27 as the fresh reference checkout 056f04b3. Earlier work #852–#857 was already in history. Integration #861 brought in #858–#860. Local 80940ac5 is the rejected low tray, and 145f5f9e the camera-safe candidate. These identifiers refer to the integration workspace prior to the scoped review. The three launches of each candidate used one PCK per variant. [Exact package hashes, timing and memory](metrics.json) • [Raw telemetry](frames.json.gz) • [Pixel results](driving-pixels.json).

| Repeat lap | FPS | p50 | p95 | p99 | max | CPU p95 | GPU p95 | draws p50 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Reference |49.63|19.17|25.45|31.03|34.20|12.77|7.43|7289|
| Raised 1 |49.38|18.86|27.01|30.11|37.37|12.75|7.69|7323|
| Raised 2 |50.00|18.96|25.34|29.85|31.14|12.36|7.52|7361|
| Raised 3 |49.50|19.18|25.68|29.28|35.35|12.20|7.45|7328|

Median across final launches is 49.50 FPS with p95 of 25.68 ms. Against the fresh single reference this is −0.13 FPS and +0.23 ms p95. It is close to the previous Phase 1 run of 49.48 FPS and 26.59 ms p95. No statistically established improvement or stable 60 FPS. Repeat draw count rose by 39, Godot video allocation by 5.0 MiB and median peak process working set by 64 MiB. First-approach peak construction fell from 5.96 ms to 3.35–4.61 ms. The worst first-approach interval rose from 36.98 to 49.80 ms near z=12.11. No draw compilation was counted there. This is unresolved. The earlier low-tray trial also includes two >50 ms frames. Retain the raw distribution. 259 of 261 release driving frames matched byte for byte. Two small JPEG blocks changed with maximum channel deltas of nine and two. Central is a performance control and does not show the alley at walking distance.

## Reproduction

* Start from the imported release project and use a new absolute output directory containing /qa-output/urban/pipe-<run>. Set URBAN_OUTPUT to that directory, APPDATA to its roaming child and LOCALAPPDATA to its local child. The guard rejects a normal save profile. Keep the project root as working directory.
* Use Godot 4.8 with `--path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1920x1080 --borderless --disable-vsync --audio-driver Dummy --script res://tools/qa/shift_review.gd -- --skip-studio-intro --verify-urban --urban-timing`. Append `--shift-reference` for the unchanged parcel, `--shift-kit` for geometry or `--shift-bake` to omit the direct door light and glass adjustment. Use `--optics-shift --quick-shift` for the lens comparisons. For motion use `--fixed-fps 30` before the separator and substitute `--urban-film` for the timing flag. Use `tools/qa/shift_metrics.py --out <folder> <run> ...` for the stationary samples.
* For a fresh receiver survey use `--shift-reference --survey-shift` on the unmodified parcel. Export other sites with `res://tools/qa/shift_references.gd` using the same profile guard. The courtyard uses `--court-only` for a separate focused export. Use that script with NAS output for larger surveys. Never include an already installed spine in its own visibility bake.
* Run Blender 5.3 in background with `--factory-startup --python-exit-code 1 --python tools/art/shift_cycles.py -- <survey-folder> <external-source-folder>`. For fabrication substitute `shift_fabrication.py`. Run `py -3.11 tools/art/shift_enamel.py` with Pillow and the system font installed. Reimport with `--headless --path . --import`. The generated resources are included so no Blender or Python installation is required for gameplay.
* Follow [the release protocol](../pipeline/README.md) for the packaged drive. Run the brickwater_alley and brickwater_storefront smoke scripts with isolated profiles. The former checks the served mesh streams, safe clearance and night gating. The latter exercises a blocked door sweep, counter, v1 reload and exit. The 60 Hz physics, navigation, collision, weather, interaction and save owners were not changed. This does not certify every campaign mission or every camera pitch.

Keep this calibration local. Other parcels require their own aperture, clearance, lighting and weather surveys. A wider rollout also needs repeated daylight and reverse-view profiling, stronger street-end composition and a full regional budget check.
