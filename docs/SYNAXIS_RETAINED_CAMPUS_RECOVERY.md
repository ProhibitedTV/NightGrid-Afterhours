# Recover the approved retained-core campus

Historical #462, exact head 467c34ace01cfac0020f968dbd3753d7c872eb87, was closed as superseded by #464; #464 ultimately integrated only the four skinned employees, not the campus. Its creator-approved 970 m² plan preserves the 340 m² tower and adds a connected 630 m² east podium, preserving parking and the original elevator/core. The later 900 m² rectangle in #757/#758 is a competing study, not the authoritative replacement. Reuse its tests and stair design where appropriate, not its coordinates.

Recovered the 16 wall spans, five lintels, annex slab/ceiling and 2.30 m × 2.55 m east connection into the existing offline DCC authoring pipeline. The production default wall and receiver order remain intact. This scratch export has no baked lighting or runtime colliders yet. The east portal must be cut in the actual lightmapped mesh, not just its collider. The historical plan left 1.56 m east and .94 m rear nominal clearance. The revised 20 × 31.5 m annex retains the 630 m² gross addition by extending north; clearance including the 80 mm exterior wall projection is 2.48 m east and 2.36 m rear. These are pedestrian bands, not vehicle lanes. A 1.50 × 2.50 m rear exit leads directly from the 3 m corridor; exterior stairs/ramps, door hardware, access controls, drainage and actual vehicle service access remain unresolved. The breakroom is 63.25 m² gross; its party table is shifted 0.8 m north and the banner/cast must be refitted to the new datums. Do not simply promote the historical annex's primitive furniture or twelve extra lights.

From the existing checkout on Anubis, using the existing Blender executable:
```powershell
$out = "Z:\NightGrid-Afterhours\Models\SynaxisRetainedCampus-$(git rev-parse --short HEAD)"
& $blender -b -t 2 --python-exit-code 1 --python tools/asset_refinement/gen2_synaxis_ground.py -- --campus-candidate-out $out
```
Use a new output directory. This emits the candidate GLB and hash-pinned geometry manifest. No new clone, neural generation or production bake overwrite. Review real GLB, confirm wall/portal alignment and measured pedestrian setbacks, transfer accepted room furnishings, then create a matched lightmap candidate and actual route/collision regression before runtime activation. Preserve Chapter One's original tower, mission anchors, imported cast, dialogue and parking. The existing chapter stays intact.

## Streamed-site review gate

The standalone reviewer takes an external, hash-matched generated GLB/manifest. It uses actual `CityDetails` streaming and substitutes the east wall mesh/collider only in the isolated review city, retains the original core floor/ceiling, mission furniture, forecourt and parking, and suppresses the conflicting east G1 lot and generic service alley/dumpster. It also removes the mismatched indirect atlas. The neighboring generic Vector Systems storefront is **displaced in review only**, not relocated or removed from gameplay. Normal game generation never configures this review. No saved-game entry point or production bake change.

From the current checkout in Windows CMD, after generating the scratch candidate:
```cmd
set "NIGHTGRID_CAMPUS_REVIEW_DIR=Z:\NightGrid-Afterhours\Models\SynaxisRetainedCampus-REPLACE_WITH_EXACT_FOLDER"
"%GODOT%" --headless --path . --script res://tools/qa/review_synaxis_streamed_campus.gd
```
The CI candidate artifact contains the same manifest and GLB. The standalone witness checks the actual streamed HQ's old wall and neighbor removal, parking and forecourt ownership, capsule clearance and reload behavior. It does not test full gameplay, external sidewalk collision, native lighting, flora, mission relocation or finished art. Those remain activation gates.

## Authored breakroom migration

The streamed review now rigidly rotates the original `breakroom.glb` 180 degrees and translates by (20.015,0,27.45) metres. No rescaling or regenerated art. This aligns the original rear wall finish with the north partition and the original casework/backslash with the east wall. The dining table, chairs, sink, coffee machine, microwave, terrazzo floor, ceiling fixtures, talent appreciation plaque, Dev and Rina positions/facing, optional encounter and dialogue camera all follow the same transform. The prior historical party_offset in the DCC manifest is provenance for the earlier furniture proposal, not the current authored room transform. The new interior bounds admit the encounter, but exiting the rear aperture remains disallowed by the existing chapter recovery contract until a real controlled egress policy is implemented.

CI tests actual imported bounds, table/counter contact, relocated trigger, cast and camera, plus chapter containment. Native visual fit and a full mission/radar review remain required. The old room is labeled records storage but still needs furnishings. No live chapter or save change.

## Opt-in playable campus

Use the exact generated candidate directory and launch the normal game with `-- --synaxis-campus-preview`. The actual Chapter One entry point loads the same digest-verified shell before streaming any parcels. Normal launches retain the original HQ. The preview disables normal save/load (including the creator QA slot), ignores pending restore, and preserves mission interactions; it is not a release or a substitute for a matched light bake. A malformed or missing candidate exits rather than silently playing the old building. Flora retains the existing deterministic count and RNG sequence but moves the east sidewalk tree out of the annex route. The migrated breakroom and annex are recognized by the existing office audio zones.

Windows CMD (from existing checkout, after generating the scratch GLB and importing the project):
```cmd
set "NIGHTGRID_CAMPUS_REVIEW_DIR=Z:\NightGrid-Afterhours\Models\SynaxisRetainedCampus-REPLACE_WITH_EXACT_FOLDER"
"%GODOT%" --path . --fullscreen --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan -- --synaxis-campus-preview
```
Select New Game. Native lighting, exact frame-time evidence, permanent Vector Systems relocation, controlled egress and production bake remain required before default activation. The new headless witness exercises the actual world arrival, encounter reachability, audio zone, save guard and exterior collision with flora present; it does not claim full mission completion.

### Preview lighting ownership

The preview reuses the existing 3.29 m recessed reception luminaire at fifteen authored ceiling centres, with each original mesh part submitted as one MultiMesh. Seventeen local direct spotlights (including two under the existing breakroom fixtures) add zero shadow passes, 4.4 m range, 40 degree cone, .85 energy and .30 specular. They are active only on the occupied ground floor. These are temporary direct illumination for native review, not baked indirect illumination. The fixed fixture datum can seed a matched DCC/lightmap scene; the old lightmap is still retired. Native spill, contrast, visual contact, bake probes and frame times remain acceptance gates.
