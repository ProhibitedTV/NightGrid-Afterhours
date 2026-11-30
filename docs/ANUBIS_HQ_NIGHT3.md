# Anubis Night 3 — Chapter One production campaign

Planning register, not an execution order. Start with the already accepted fitout-13172 candidate (#767) and runtime bridge (#768). Do not regenerate the validated shell or the 124-receiver atlas merely to fill an overnight queue. Work during the day to convert the pending work orders into individually validated recipes. Pin the final integrated revision before dispatch; the initial baseline in the register is historical, not a launch SHA.

## Large bakeable target

One production campaign, several independently recoverable atlases, not a single enormous lightmap. Ground: expanded 970 m² HQ, existing security/lobby/office and annex, actual desks and chairs, meeting tables, breakroom and services. B1: actual IT and rack aisle. Workfloors: four currently authored levels, each separately surveyed. Executive: actual floor 13. Do not invent finished floors 5–12. Stair and exterior egress require separate collision and architectural acceptance; changes to slab apertures invalidate the affected bake. Preserve lift, badge access, optional encounters, Executive Privilege and QuotaDrop.

Use current runtime placement sources, not a second approximate room layout. Include only fixed opaque shell and fixed furniture/materials, static UV2 and intended emitters. Exclude NPCs, moving doors/lift/gates, screens with changing emission, far LOD duplicates, mobile props and camera-only assets; dynamic actors receive probes. Choose static vs dynamic by actual runtime behavior. Preserve the exact receiver hierarchy and record per-zone source geometry/material/transform hash. Separate atlases per occupied floor for residency and fault isolation; an identical atlas may be reused only if complete matching receiver and emitter signatures plus local-space binding are proven. 5 cm baseline, use coarser/alternate densities only after measured memory and visible quality comparison. Keep direct lights bounded; do not bake time-of-day sun, sky, or weather into an invariant exterior atlas.

## Sequence

1. Reuse the verified archive and prove runtime bundle reload on a fresh process before building more atlases. Native gameplay and frame-time checks are not equivalent to headless CI.
2. Survey exact floor and fixture datums and lock receiver ownership. Implement ground fitout staging and independent validator first; parallel daytime authoring for basement, workfloors and executive, serial native GPU execution at night.
3. Preserve fixed-shell and fitout controls: 14 original lower gains strictly above 1/255 with visibility control; add zone-specific camera witnesses after surveying furniture so probes are not obstructed. No moving witnesses solely to pass. Check imported UV2 and unique assigned paths, directional atlas, original and baked scene hashes and exact settings. Failed jobs quarantine, never overwrite earlier accepted files.
4. Architecture/landscape lane: use existing stair module and actual traffic/collision/forecourt datums. Keep exterior light dynamic; consider geometric LODs/occlusion, PBR and AO where appropriate. No unapproved city-grid displacement. Review reused NAS stock before authoring missing assets. Optional reviewed Night 2 queue only after reuse audit and separate launch approval; no competing GPU jobs.
5. Native matched opening and gameplay route, F8 frame traces, actual CPU/GPU and VRAM residency evidence, save isolation and complete Chapter One mission/exit. Use baseline and candidate with matched settings. Target 1080p/60 FPS, p95 16.67 ms, not an asserted result. Inspect Training/EastServices separately; previously positive probes alone are not visual approval.
6. Return per-job state, exact revision, dependency/output hashes, actual logs, PNGs, UV2 inventory, atlas bytes and measured runtime budgets, and accepted derivative allowlist. Select runtime assets after visual/rights/native review; commit only accepted paths in separate PRs, not generated cache/import churn or private raw archives. No automatic release.

## Guarded execution contract

Existing Anubis checkout and NAS, no clone, setup or download. Use the existing resource guards and global dispatch lease; check Windows and WSL GPU jobs are quiescent and temperature/storage limits before launch and periodically. Pin source and input hashes; never edit a sealed job plan. Independent attempt folders on Z:; serial GPU jobs, checkpoint each verified output, retain rejected evidence, resume only unfinished work from an unchanged manifest. Stop on infrastructure or resource failure; record quality rejection explicitly, do not label it successful. Only independent, reviewed jobs may continue after a quality rejection. No unattended git push of unreviewed outputs. The register itself cannot launch anything.

## Daytime planning audit

From the existing checkout:
```cmd
python tools/asset_refinement/audit_hq_night3.py
```

The audit validates dependency order and real tracked source paths and reports planned work, not an executable production queue. Before tonight, replace pending jobs with reviewed executable recipes, test them under CI/import checks, and approve the exact final dispatch manifest. No assumed overnight completion time.

## Ground-floor architectural finish trial

Two additional isolated experiments extend fitout-13172 without changing its shell or original witness positions. architectural-fitout adds dimensioned wall-face door surrounds, thresholds, skirting and service rails derived from the exact accepted opening/wall datum. architectural-lit adds only two more authored recessed luminaires in Training and East Services, previously the weakest areas. Each uses the unchanged authored breakroom. These are static opaque finish candidates; no new collision, glass, door leaves or production ownership change. The primitive BoxMesh UV2 option is documented at https://docs.godotengine.org/en/4.6/tutorials/3d/global_illumination/using_lightmap_gi.html ; actual imported UV2 and atlas assignments remain gates. The additional six eye-height context screenshots are indirect-only visual evidence, not proof of complete gameplay lighting. Compare with the accepted fitout and each other before integrating. This advances the ground-static-fitout lane, but does not include all desks, meeting furniture, doors, or upper floors yet.

## Employee-floor architecture and exact source survey

Four authored employee floors (public 2–5) share a metric 600 × 1200 mm suspended-ceiling schedule: 432 module bays including twenty recessed panels, cross tees, main rails and symmetric perimeter infill. Existing static material batches and three occupied-floor direct lamps are retained; no new per-frame scripts or collision. The visible ceiling geometry is an authored design candidate, not certified building compliance. Native visual/performance review required. The source survey tool captures the actual primitive transforms, chair poses and fitted fixture poses before MultiMesh upload, not dummy-renderer readback. It excludes dynamic display groups and does not claim all static assets; architecture attached outside batches, services, actors, robotics and the structural shell still need explicit receiver classification. Run in an existing imported checkout only when Anubis is available:

    Godot_v4.7.2-stable_win64_console.exe --headless --path . --script res://tools/lighting/export_synaxis_workfloor_survey.gd -- Z:/NightGrid-Afterhours/Models/workfloor-survey-unique.json

Use a new external JSON path. The output is a measured source-layout survey, not a baked scene. Build the isolated static receiver recipe from that exact source before dispatching upper-floor bakes.

## Collaboration suite fitout

Employee floors internal 2–4 (public levels 3–5) use a new east-side glazed collaboration enclosure around the existing table and chairs. The engineering robotics room, western staff route, lift and all desk anchors remain unchanged. The open doorway is 1.50 m clear × 2.35 m high; glass carries collision and manifestation bands, with opaque metal frames using the existing floor batch. It is a physically open portal, not an animated door. Existing rear and exterior walls close the suite. The static survey includes opaque frame/threshold transforms but excludes transparent pane and band batches. Do not bake transparent surfaces as opaque receivers. Native visual/collision review and real-floor static bake staging are still required.

## Workfloor static bake pilot

The workfloor candidate stages the exact pre-batch primitive, chair and fitted fixture transforms for one internal floor (1–4) into bounded opaque ArrayMesh chunks, runs Godot's UV2 unwrap at 5 cm, and includes an isolated structural bay at the retained dimensions. Runtime MultiMesh stays untouched. Real existing material recipes and imported chair/fixture surfaces are used; a separate bake-only diffuser energy of 6 is experimental, not a runtime brightness change. This is **not** a full floor: separate lift, services, attached architectural artwork, robotics and animated assets remain outside the recipe; transparent glass and changing screens are intentionally excluded. Shell floor substrate is a stone proxy under the actual carpet. Four fixed witnesses require native visibility and gain >1/255. Headless fresh-process stage/import/UV2 validation is a prerequisite, not native acceptance. Do not bind its atlas to the original batches.

From existing imported checkout, when approved tonight: 

    python tools/lighting/automation/prepare_workfloor.py --godot "%GODOT%" --level 2 --out "Z:/NightGrid-Afterhours/Models/workfloor-2-unique"
    powershell -NoProfile -File tools/lighting/automation/run_pilot.ps1 -Godot "%GODOT%" -Project "Z:/NightGrid-Afterhours/Models/workfloor-2-unique"

Use new attempt paths; retain validated-bake.json and native evidence or quality rejection. No production promotion. Run serially; the existing pilot thermal/storage/timeout guards apply to native stages. Stage from a fully imported checkout, do not run today. Godot APIs: https://docs.godotengine.org/en/stable/classes/class_arraymesh.html and https://docs.godotengine.org/en/4.7/classes/class_surfacetool.html .

## B1 and executive candidates

Extend the isolated floor stage to internal -1 and 13. B1 uses twenty actual server-rack transforms, technical floor, cable trays, workbench and IT desk. Executive uses the existing furniture and layout, photo-sourced walnut and stone surface recipes, and preserves the eastern utility wall/header/mullion datums without filling crown glazing or terrace doorway. Four new fixed witnesses per floor; transparent art, animated staff, changing displays and separate attached architecture remain excluded. Six-floor campaign ledger schema 2 deliberately does not resume earlier four-floor ledgers. Native evidence and fresh process import remain mandatory. Partial fitout only, not full HQ acceptance or runtime atlas binding.

## Engineering lab opaque integration and visual context

The authored lab's StaticLabArchitecture allowlist is instantiated with survey_static_only, in the actual workfloor coordinate space. Each real opaque mesh and material is converted to a matching UV2 receiver; a source name, transform and receiver prefix are recorded. The glass, telemetry, engineer and animated humanoids remain outside the bake. The isolated lab context view intentionally contains no dynamic robots; evaluate robot appearance only in the native playable game. The two context cameras per authored floor supplement the original numerical witnesses and are indirect-only. Employee partitions and work surfaces reuse the existing photo-sourced textile and wood veneer maps; crown window rails and terrace threshold follow the runtime datum. No runtime atlas promotion. Current candidate does not yet include all separate architectural assemblies, service equipment, stairs or final direct lighting.

## Unified native campaign candidate

New entry point tools/lighting/automation/run_hq_campaign.py stages two ground architectural variants, B1, employee floors 1–4, and executive 13 serially. Explicit --approved and full revision pin, unchanged tracked inputs, exact accepted campus model/layout hashes, engine digest, host-local lease, temperature and disk guards before staging. Native pilot applies its own periodic resource checks. All other Windows/WSL GPU jobs must be quiescent; lease does not cover unrelated launchers. Each terminal candidate gets a checksum-verified review archive with diagnostic arithmetic, witness images and atlas; no independent pixel remeasurement or runtime asset promotion. Resume checks archive and original evidence; infrastructure failures retain attempts and stop. Quality rejections remain terminal pending review. Do not run until integrated staging CI and Windows review are complete. No stair/slab alterations in this frozen shell campaign.

## Staff stair siting and structural provenance

The existing tower has continuous structural slabs and uses explicit elevator transfers to select occupied floors. Rear centre is blocked by the lift frontage. The new site survey instantiates all four real department floors and checks candidate rear, west/east cross-aisle and north-centre approaches against their actual static BoxShape3D bounds, recording all unclassified shapes and blockers. Candidate origins are expressed in the office datum, not approved placements. The connected core remains a separate two-level model; do not cut walls or slabs until the city exterior, façade openings, support, fire-door behavior and active-floor/recovery policy are independently surveyed. Workfloor inventories now carry exact structural office/stair/core source hashes. Any installed stair revision must generate a new receiver scene and atlas, never bind old full-slab inputs. Native campaign pins a full Git revision, so resumed work cannot silently cross that revision. Fire resistance not certified.

## Ground-floor furnished receiver follow-up

The retained annex conference and training rooms now have north-wall storage credenzas, recessed plinths, separate cabinet doors, handles, mounted display housings and acoustic panels using existing photographic walnut, metal and fabric maps. Existing tables, chairs, power fittings and copier remain at their authored locations. The survey exporter uses the actual pre-batch mesh/transform data, excludes display faces, transparent surfaces and far copier LOD, and produces an external candidate TSCN with UV2 and an inventory. This is an isolated furniture receiver scene, not yet attached to either eight-job ground experiment. Do not promote or overwrite the accepted 124-receiver fitout; validate the new receiver scene and stage it with a new atlas before adoption. No core desk export yet. Native visual and collision review remain required.

The separate opt-in `architectural-furnished` experiment stages the actual furniture export into the retained ground shell using the same lighting arrangement as `architectural-lit`, validates the additional opaque receivers in a fresh process, and preserves all fourteen fixed probes. It requires `--godot` pointing to the already imported checkout engine. It is not yet in the eight-job default queue. Do not dispatch until CI and native review are complete.

Core desk follow-up: the ground-floor finish now records its exact opaque furniture batches and chair poses before GPU upload. The furnished experiment converts them in bounded 32-instance UV2 chunks, excluding changing desktops and signal faces, and preserves desk interaction and collision datums. Desktop laminates use existing photo-sourced walnut maps, monitors gain rear housings and vents, and seated desks gain under-top cable trays and risers. Public security counter equipment is refined separately but not yet exported. The core furniture source hash is recorded; all candidate lightmaps must be regenerated for the changed geometry. Native visual acceptance remains pending.

Public reception follow-up: collect the existing guard counter, worktop, monitor housing, wired badge dock, keyboard, mouse and waiting bench directly from the actual production public-arrival builder, with counter panel seams and a recessed access panel. The changing security screen and active badge readers remain excluded. The exact office source hash and reception receiver source count are recorded. Furnished staging requires an imported checkout; the asset-refinement workflow now imports before the exporter and reports its diagnostics on failure. This remains a new candidate; no existing atlas is reused or automatically installed.

## Ninth job (explicit opt-in)

The furnished trial is an extra serial candidate only after the original eight jobs. The reviewed inventory is 115 existing furniture receivers plus 19 individually named public reception sources, 348 total UV2 receivers and 14 probes. The dispatcher verifies the exact public source names, inventory and scene hashes, imports the pinned checkout before export, rejects parse/import errors, and retains the import log. Resume the same ledger with the same scope and revision; do not add a ninth job to an eight-job ledger. Use `--include-furnished` only after the furnished staging and integrated CI are green. The ninth job is not a runtime atlas promotion. The selective delivery command consumes the original validated attempt and archive, not detached atlas files.
