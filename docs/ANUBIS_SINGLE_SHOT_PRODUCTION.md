# Anubis one-shot production — candidate-only
Coordinates #590, #585–#589 and existing architecture/lighting #571/#574/#575. No new clone, model installation, Ollama changes or automatic publication.

Use the existing Windows checkout `%USERPROFILE%\Desktop\NightGrid-Factory`, Ubuntu WSL, existing mapped `Z:` drive mounted at `/mnt/z`. Run from the Factory checkout only, not the active Codex game worktree. Preserve existing local branches/commits. Do not switch or update the checkout while production runs.

From Windows CMD after the PR revision is checked out:
```cmd
cd /d "%USERPROFILE%\Desktop\NightGrid-Factory"
wsl -d Ubuntu -u root -- bash -lc "set -e; mkdir -p /mnt/z; mountpoint -q /mnt/z || mount -t drvfs Z: /mnt/z -o uid=$(id -u anubis),gid=$(id -g anubis); cd /mnt/c/Users/RhythmicCarnage/Desktop/NightGrid-Factory; python3 tools/asset_refinement/run_production.py --execute"
```
If the mount is already present, leave it alone. The default Godot path is the previously used native 4.7.2 console binary under the Windows Temp/nightgrid-godot-472 directory; override with --godot if moved. The command requires the mapped drive and installed local tools; no downloads. For plan only omit --execute; for refinement without neural generation pass --visual-mode existing (choose a new --batch if changing the plan).

The dispatcher runs these lanes serially: verify/resume 48-take studio music, existing full visual factory (projected normals, baked AO, material estimates, LODs, previews, Linux import), original botanical candidates (seven species/two detail levels, exact generator from #583; no game integration), building families, character candidates (reuse verified prior exact profiles), isolated native reception and ground lighting bakes, report-only tracked texture/mesh inventory, dashboard. Existing source generators retain their own leases. An independent dispatch lock prevents competing dispatchers. External standalone jobs should not be started concurrently. The native bake runs in an isolated directory, uses an attempt-specific path, and requires existing validation evidence. A failed lane pauses the queue; rerun the same command without changing the checkout to resume. New source or settings require a new --batch; partial outputs are preserved. The ledger records process completion, not artifact approval or comprehensive native verification. Logs live under Z:\NightGrid-Afterhours\Visual\ProductionRuns\render-001; source assets remain private.

This is the first dispatcher, not a finished rendering optimization suite. It does not yet implement runtime impostor shaders, native validation of architectural UV2, native reflection integration, shader export experiments, native whole-game performance tests, actual PCK closure audits, or auto-promotion. Existing visual maps derived from images are estimates, not physical measurements. Inventory reports estimated BC1/BC7 full-mip memory for readable standalone textures; it does not report actual imported formats, embedded texture sizes or GPU residency. Existing SFX/voice production remains separate; do not silently regenerate it. Check PR CI and native logs; human visual/rights review and RTX3060 matched performance gates precede promotion.

The dispatcher now also exports the existing hash-verified visual contact-sheet review packet (attempt-specific ZIP, not a source bundle) and builds `candidate-index.json` for botanical, building, character, and native lighting manifests. Both are review-only; a corrupted or missing artifact stops the queue. The index does not confer native gameplay or rights approval.

## Offline foliage rendering (issue #586)

The single-shot run now renders seven botanical pilot LOD0 meshes at eight azimuths and two elevations, twice: unlit base color and encoded camera-space normals. The default is 512 px per view, 32 CPU Cycles samples, two threads, 224 total renders; one 2048x2048 RGBA atlas per species per channel (14 atlases). Private per-view PNGs and camera metadata remain on Z: under `Visual/Impostors/render-001`. Complete species are verified by source/settings/output hashes and skipped on retry. The existing resource guard supervises the CPU process. This uses the current botanical geometry as source, not a new high-poly photoreal master. No shader or asset is added to the live game yet. Review alpha edges, mip bleeding, normals, view transitions, wind/shadow behavior and native GPU overdraw before promotion. The two atlases together are about 10.7 MiB per species with full BC7 mip chains, hypothetical only; compression, sharing and residency require actual import testing.

The building lane emits TEXCOORD_1 with global non-overlapping, world-size-proportional rectangular charts and four reference-pixel gutters at 2048²; density and occupancy are recorded. Actual Godot import, atlas allocation, shared seams and native bake quality remain acceptance gates. `--check` runs preflight only (existing Node 24, both Godot executables, Blender, mesh dependencies, NAS and safety telemetry). Override Linux Godot with `--linux-godot`. No visual setup auto-install if the existing setup marker is missing. Review packet and inventory hashes are captured at completion and rechecked before indexing.

Architecture now includes a texture-free, under-256 KiB LOD2 visual proxy per family and four-triangle conservative occlusion candidate (two inset opaque side-wall planes). LOD2 preserves the major silhouette, not the close-up façade. No collision, gameplay placement, live occluder, or window culling is changed. The evidence index requires all four derivatives. Runtime validation must bind exact geometry and compare silhouette/visibility and frame times; whole-block HLOD is still pending.

The offline environment lane adds ten original 1024x512 linear RGBE sky candidates (eight daytime/night presets aligned by name with the current sky library, plus overcast-night and storm-night), each with a fixed-exposure review JPEG, radiance statistics and hashes. These are analytic procedural skies, not scanned HDRIs or precomputed local reflection probes. No sharp sun disc is baked; live directional light remains separate. No changes to the game's existing scenic LDR artwork. Native HDR import, radiance orientation, energy and performance A/B remain mandatory.

The street-weathering lane produces eight original 512² decal tiles packed into two 2048×1024 RGBA atlases (sRGB albedo/coverage and linear ORM/coverage), plus a review JPEG and nominal metre-scale/receiver metadata. Covers asphalt cracks, tire marks, oil, puddle edges, salt, rust, spalls and indoor boot scuffs. This is a procedural pilot, not a photo scan; no normal or emissive maps, automatic placement or wet reflection integration. Native atlas slicing, mip safety, receiver masks and overdraw acceptance still required.

## Coastal detail expansion — immutable second visual catalog

The default run also invokes the existing visual factory on `visual-coastal-detail-001` (separate from 001), with 56 original asset subjects, two variants each: 112 image jobs and 96 prop mesh jobs. Includes coastal street hardware, North Quay marina and market equipment, corporate building systems, service infrastructure, apartment utilities, hospitality detail and automotive service equipment plus 8 new explicitly profiled materials. The second batch shares the installed models but retains its own catalog lock, raw/refined/material/preview directories and review ZIP. `--visual-mode existing` expects completed candidates in both catalogs; it does not launch new generation. Generated geometry is candidate-only: no interactive door, transparent glass, moving mechanism, collision or exact placement is assumed from inference. Existing installed assets take priority over duplicate new candidates.

## Urban planning candidate lane
Four original dimensioned parcel compositions (Brickwater service court, Glassline recessed podium/plaza, North Quay market yard, Horizon courtyard) and three interior programs (mixed-use shop, cafe and office floor). JSON coordinates and SVG previews are generated under `Visual/UrbanLayouts/<batch>/urban-layouts`, validated for bounds, overlap, room coverage, shared-wall door positions and abstract connectivity. These are unassigned planning candidates, not runtime geometry or building code compliance. Keep streaming keys, current roads, fixed story entrances and existing saves stable; survey specific lot and parking/access constraints before any authored migration. Street graph changes need a separate versioned design and traffic/minimap/nav audit.

The Bay Area-inspired street-network study emits a separate centerline graph and SVG: inherited diagonal trade route, irregular junction spacing, selected removed local links for larger parcels, waterfront collectors and deflected east-side streets. The offline graph checks segment connectivity, crossings and duplicate/overlapping segments. It is deliberately not consumed by live systems and has no surveyed anchor or traffic geometry certification. See #592 for migration work.

## District architecture production
The four authored parcel compositions now drive actual dimensioned shell generation: nine named structures, 27 individual LOD GLBs and four combined parcel LOD2 proxies. Brick shops, workshops, service annex, recessed corporate podium/tower, market hall, dock office and three unequal residential wings have distinct dimensions, façade spacing, entry openings and roof details. Near models use hash-verified existing PBR; lower tiers use flat color, no embedded textures. UV2 generation is reused. Output in `Visual/DistrictArchitecture/<batch>` with per-parcel placement/metrics/hash manifest. This is shell/blockout-to-PBR production, not photoreal finished buildings or working interiors; no live city changes. Native import, exact parcel binding, doors, interior assemblies, collision, visibility and LOD switching remain pending.

Regional atlas lane: seven provisional settlements, three major cities, eight multimodal links; JSON, schematic SVG and architecture demand. Morrow Bay remains primary and only existing playable city. No new regional assets are generated automatically by this lane; future cities remain planning-only. See `docs/CASCADIA_REGIONAL_VISION.md`.

The governing scope, acceptance gates and sequencing for city redevelopment and regional expansion are in [CASCADIA_MASTER_PLAN.md](CASCADIA_MASTER_PLAN.md). The regional atlas now uses the approved state name Cascadia. Future settlements are not automatic asset generation jobs.

For future authored world integration, #200 waives historical pre-alpha save migration; the existing dispatcher does not modify live saves. See the master plan reconciliation.

The final evidence index now independently hashes reviewed refined meshes and material derivatives in both visual catalogs, as well as the 48 music WAVs, not just their metadata ZIPs. A resumed completed run revalidates the evidence index and compares it to the persisted index. This is byte integrity, not technical/visual/rights certification. Existing-only mode can still omit incomplete candidates; partial production is not full catalog coverage. Local execution remains required.


## Review the original Night 1 interruption

Use the archived, independently recorded ledger hash with the original
run directory. Run the offline reader from this revision. Keep the report
outside the old directory.

    python tools/asset_refinement/night1_review.py PATH/TO/cascadia-night1 --ledger-sha256 HASH

The reader requires the exact source and stage order, twelve completed
stages and an unsuccessful ground bake. Compare its log hashes against
the operator archive and inspect the failed log before classifying the
failure. A missing log or a changed ledger stops the review. A report
alone never authorizes a job or establishes a lighting rejection.

For a separately authorized recovery use the **original** clean
`075b4ee59d87efa6edfb6b28ef4b06462975c31e` checkout. Inspect the
non-executing dispatcher plan with the recorded Linux Godot path and
visual mode. Verify the mount, free space, environment, absence of
competing work and all original preflight and resource guards. Resolve
global failures first. Preserve the dispatch lock and factory GPU lease.
Review only the independent visual and visual_detail jobs, in that order.
Use their original factory launcher, existing candidate reuse, projection,
AO and preview settings, with audio skipped. The first uses visual-001 and
the default catalog. The second uses visual-coastal-detail-001 and
`tools/visual_studio/catalog_coastal_detail.json`. A failed visual step
halts dependent review. Record source, settings, original ledger and log
hashes, per-job results and output hashes in separate recovery evidence.
Keep the original run partial. Never retarget its signature or promote
a candidate from these receipts.

## Operator handoff — unattended gaps, no Codex dispatch

A native witness rejection is deferred so the independent visual, inventory and review stages can finish. The terminal status is partial, with exit code 42 and an explicit incomplete lighting stage in the integrity index. Capture setup errors, safety violations and failed visual jobs still stop the queue. Resuming the same source and settings retries deferred lighting and rebuilds the evidence and dashboard while reusing completed prop work. Older ledgers remain bound to their original sources. For Night 1, use the existing standalone visual factory lanes and their catalog-specific settings from revision `075b4ee` with separate recovery evidence.
Keep this exact revision checked out in the existing Factory directory for the full run. Do not pull, switch branches, close WSL, sleep or restart the PC while a job is active. Use a separate terminal for status. No background ChatGPT/Codex agent is required. Native Windows baking needs the existing desktop/session; avoid playing the game while GPU/lighting work runs.

- Plan: python3 tools/asset_refinement/run_production.py
- Preflight: python3 tools/asset_refinement/run_production.py --check
- Run/resume: python3 tools/asset_refinement/run_production.py --execute
- Read-only status: python3 tools/asset_refinement/run_production.py --status
- Optional bounded session: python3 tools/asset_refinement/run_production.py --execute --until district_buildings (stop after that lane; not a wall-clock limit).
- Request a cooperative stop by creating Z:\NightGrid-Afterhours\Visual\ProductionRuns\render-001\PAUSE (only after the run directory exists). Current stage finishes or fails naturally. Remove only that empty marker to resume. Do not interrupt a native editor bake just to meet a time window. Long stages can exceed an hour; no completion-time guarantee.
- CPU layouts/street/regional plans, architecture, vegetation, skies, decals and other candidate production precede the long visual catalogs. Music verified first; if missing, the normal music job runs. Both visual catalogs must complete for full evidence.
- Preflight guards free space and temperature; direct child processes inherit the dispatch lock so a surviving immediate child prevents a competing dispatcher. This is not a full process-tree supervisor after forced termination; inspect Windows/WSL processes and existing leases after a crash before restarting. No automatic deletion of partial outputs or stale lock files.
- Full run refuses an implicit visual setup install even if the marker disappears after preflight. Existing HF/npm/pip offline settings do not guarantee all third-party dependencies can run offline (e.g. a missing rembg cache); if a dependency fails, stop and report, do not bypass guards.
- Leave local Codex for actual native import, collision/gameplay, screenshot, profiling and export verification. Send the production ledger, candidate-index.json if complete, relevant failed-stage log and review ZIPs; no private source assets or model weights need to leave NAS. Candidate integrity != native quality or rights approval.


## Two-command Windows operator interface (preferred)
From the existing NightGrid-Factory checkout, after checking out the validated production revision:
    tools\asset_refinement\setup_art_department.cmd
    tools\asset_refinement\run_art_department.cmd

Setup mounts the existing Z: NAS if needed, takes nonblocking existing Factory/dispatch locks, checks native and Linux Godot, hardware reserves, local toolchain and selected offline visual caches. It never installs, clones, loads models, accepts license terms or launches inference. A missing dependency is a blocker, not permission to silently repair or download. Existing markers and selected cached files are probes, not proof every model component loads. Run repeats production preflight; the exact same command resumes the batch. Optional args such as --batch render-002 and --until district_buildings are forwarded; setup is intended for the full existing production environment even in existing-only mode. Status: tools\asset_refinement\status_art_department.cmd. All three use Ubuntu WSL root and the script's own repository directory. Keep the Windows desktop awake for native baking. New neural workers (#595/#596) require separate approved setup and qualification, and are not installed or activated by these commands. Do not run this concurrently with other GPU jobs or change the checkout.
