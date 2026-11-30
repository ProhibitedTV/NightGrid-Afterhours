# Recover the approved retained-core campus

Historical #462, exact head 467c34ace01cfac0020f968dbd3753d7c872eb87, was closed as superseded by #464; #464 ultimately integrated only the four skinned employees, not the campus. Its creator-approved 970 m² plan preserves the 340 m² tower and adds a connected 630 m² east podium, preserving parking and the original elevator/core. The later 900 m² rectangle in #757/#758 is a competing study, not the authoritative replacement. Reuse its tests and stair design where appropriate, not its coordinates.

Recovered the 16 wall spans, five lintels, annex slab/ceiling and 2.30 m × 2.55 m east connection into the existing offline DCC authoring pipeline. The production default wall and receiver order remain intact. This scratch export has no baked lighting or runtime colliders yet. The east portal must be cut in the actual lightmapped mesh, not just its collider. Current survey leaves 1.56 m east and .94 m rear clearance; redesign these exterior access bands before placement and preserve the actual parking/entry. Do not simply promote the historical annex's primitive furniture or twelve extra lights.

From the existing checkout on Anubis, using the existing Blender executable:
```powershell
$out = "Z:\NightGrid-Afterhours\Models\SynaxisRetainedCampus-$(git rev-parse --short HEAD)"
& $blender -b -t 2 --python-exit-code 1 --python tools/asset_refinement/gen2_synaxis_ground.py -- --campus-candidate-out $out
```
Use a new output directory. This emits the candidate GLB and hash-pinned geometry manifest. No new clone, neural generation or production bake overwrite. Review real GLB, correct wall/portal alignment and exterior setbacks, transfer accepted room furnishings, then create a matched lightmap candidate and actual route/collision regression before runtime activation. Preserve Chapter One's original tower, mission anchors, imported cast, dialogue and parking. The existing chapter stays intact.
